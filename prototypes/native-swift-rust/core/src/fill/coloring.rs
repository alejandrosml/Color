// SPDX-License-Identifier: MIT
//! A drawing made into a colouring page (Color 1.5): what its picture shows,
//! as the lines that a colouring book would print, on a clean sheet. The
//! picture is what counts, not the objects: what the eraser took away, what
//! another shape hides, a stamp or a letter all come out as they are seen.
//!
//! How it works, step by step:
//! 1. the picture is cut into regions of one colour: pixels hardly different
//!    from their neighbours join, then every pixel of a soft edge goes to the
//!    neighbouring region whose colour is nearest; a crumb, or a region hardly
//!    different from the one beside it, joins it;
//! 2. what is thin in a region — a disc of LINE_RADIUS does not fit — is a
//!    line of the child's when it is not the colour of the paper: it stays,
//!    dark. A corner or a point of a larger shape is not one: it is short;
//!    nor is a band between two colours, unless it is dark: a shade joins the
//!    shape it shades, the stripes of a rainbow are one shape together;
//! 3. where two regions meet, neither being such a line, a line is drawn, as
//!    wide as those of a colouring book;
//! 4. the lines are traced as the paint pot traces a zone (see fill.rs), their
//!    steps smoothed first: one closed contour, holes included, for each
//!    group of lines that touch.
//!
//! The document made: a white sheet, an empty layer where the child draws,
//! active, and above it, locked, the lines. Nothing is in the history.
use super::super::layers::Layer;
use super::*;

/// « Mes tampons » : the same picture, made into a stamp.
mod own_stamp;

/// The lines of the page: the ink of the pages of Color.
const LINE_RGB: u32 = 0x002f_3d4a;
/// Half the width of a line of the child's, in units of the sheet: what is
/// wider is a shape, drawn as its outline.
const LINE_RADIUS: f32 = 11.0;
/// A wide part smaller than this, in square units, is the place where two
/// lines cross, not a shape, unless it is most of its region; smaller than
/// DOT, it is a dot, dark.
const SHAPE: f32 = 1300.0;
const DOT: f32 = 320.0;
/// A thin part of a larger shape is a line from this length on.
const LINE_LENGTH: f32 = 60.0;
/// Regions smaller than this, in square units, are crumbs.
const CRUMB: f32 = 9.0;
/// Squared distances of colours (see `apart`): between neighbouring pixels of
/// one region; between two regions that are one; between a line and the paper.
const SMOOTH: u32 = 36 * 36;
const SAME: u32 = 52 * 52;
const SEEN_ON_PAPER: u32 = 70 * 70;
/// From black: as dark as the outlines of the stamps, or a pencil.
const DARK: u32 = 215 * 215;
/// A picture cut into more regions than this is no drawing to colour.
const MAX_REGIONS: usize = 400_000;
/// Between two pixels side by side, and by a corner: the chamfer distance.
const STEP: u16 = 3;
const CORNER: u16 = 4;
const NONE: u32 = u32::MAX;
const WHITE: Rgb = [255; 3];

type Rgb = [u8; 3];

/// How far apart two colours look, squared: 0 to 585 225 (black and white).
fn apart(a: Rgb, b: Rgb) -> u32 {
    let d = |i: usize| u32::from(a[i].abs_diff(b[i])).pow(2);
    2 * d(0) + 4 * d(1) + 3 * d(2)
}

/// What a thin part of the picture is.
#[derive(Clone, Copy, PartialEq)]
enum Thin {
    /// Drawn with a pen: it stays, dark.
    Line,
    /// A shape, or a point of one: outlined.
    Shape,
    /// Between two colours: a shade of a shape, a stripe of a rainbow.
    Band,
}

struct Picture<'a> {
    /// Four bytes a pixel, red, green, blue and one that is not read.
    pixels: &'a [u8],
    width: usize,
    height: usize,
}

impl Picture<'_> {
    fn at(&self, index: usize) -> Rgb {
        let p = &self.pixels[4 * index..4 * index + 3];
        [p[0], p[1], p[2]]
    }

    /// Every pair of pixels side by side.
    fn pairs(&self) -> impl Iterator<Item = (usize, usize)> + use<> {
        let (w, h) = (self.width, self.height);
        (0..w * h).flat_map(move |i| {
            let right = (i % w + 1 < w).then_some((i, i + 1));
            let below = (i / w + 1 < h).then_some((i, i + w));
            right.into_iter().chain(below)
        })
    }

    fn beside(&self, index: usize) -> impl Iterator<Item = usize> + use<> {
        let (x, y, w, h) = (
            index % self.width,
            index / self.width,
            self.width,
            self.height,
        );
        [
            (x > 0).then(|| index - 1),
            (x + 1 < w).then(|| index + 1),
            (y > 0).then(|| index - w),
            (y + 1 < h).then(|| index + w),
        ]
        .into_iter()
        .flatten()
    }
}

/// Regions that join: the one that stands for `of`.
fn root(joined: &mut [u32], mut of: u32) -> u32 {
    while joined[of as usize] != of {
        let next = joined[joined[of as usize] as usize];
        joined[of as usize] = next;
        of = next;
    }
    of
}

/// The parts of `of` that touch by a side: the number of each pixel's, or
/// NONE, and how many pixels each has.
fn parts(
    picture: &Picture<'_>,
    of: impl Fn(usize) -> bool,
    together: impl Fn(usize, usize) -> bool,
) -> Result<(Vec<u32>, Vec<u32>), i32> {
    let mut part = reserve(picture.width * picture.height, NONE)?;
    let mut sizes = Vec::new();
    let mut stack = Vec::new();
    for start in 0..part.len() {
        if part[start] != NONE || !of(start) {
            continue;
        }
        let number = sizes.len() as u32;
        let mut size = 0u32;
        part[start] = number;
        push(&mut stack, start as u32)?;
        while let Some(at) = stack.pop() {
            size += 1;
            for next in picture.beside(at as usize) {
                if part[next] == NONE && of(next) && together(at as usize, next) {
                    part[next] = number;
                    push(&mut stack, next as u32)?;
                }
            }
        }
        push(&mut sizes, size)?;
    }
    Ok((part, sizes))
}

/// The chamfer distance of every pixel from those where `from`, going only
/// where `through` lets it from one pixel to the next.
fn distance(
    picture: &Picture<'_>,
    from: impl Fn(usize) -> bool,
    through: impl Fn(usize, usize) -> bool,
) -> Result<Vec<u16>, i32> {
    let (w, h) = (picture.width, picture.height);
    let mut far = reserve(w * h, u16::MAX / 2)?;
    for (index, far) in far.iter_mut().enumerate() {
        if from(index) {
            *far = 0;
        }
    }
    let ahead = [(-1isize, 0isize), (-1, -1), (0, -1), (1, -1)];
    // Twice: a way that turns is seen the second time.
    for pass in 0..4 {
        let back = pass % 2 == 1;
        for step in 0..w * h {
            let index = if back { w * h - 1 - step } else { step };
            let (x, y) = ((index % w) as isize, (index / w) as isize);
            let mut best = far[index];
            if best == 0 {
                continue;
            }
            for (dx, dy) in ahead {
                let (dx, dy) = if back { (-dx, -dy) } else { (dx, dy) };
                let (nx, ny) = (x + dx, y + dy);
                if nx < 0 || ny < 0 || nx >= w as isize || ny >= h as isize {
                    continue;
                }
                let next = ny as usize * w + nx as usize;
                let cost = if dx != 0 && dy != 0 { CORNER } else { STEP };
                if far[next] + cost < best && through(next, index) {
                    best = far[next] + cost;
                }
            }
            far[index] = best;
        }
    }
    Ok(far)
}

/// Step 1: the region of every pixel, and the colour of each.
fn regions(picture: &Picture<'_>, crumb: u32) -> Result<(Vec<u32>, Vec<Rgb>), i32> {
    let count = picture.width * picture.height;
    // Dark pixels hold together, however thin the line they make.
    let dark = |index: usize| apart(picture.at(index), [0; 3]) <= DARK;
    let mut soft = reserve(count, false)?;
    for (a, b) in picture.pairs() {
        if apart(picture.at(a), picture.at(b)) > SMOOTH {
            soft[a] |= !dark(a);
            soft[b] |= !dark(b);
        }
    }
    let (mut region, sizes) = parts(
        picture,
        |index| !soft[index],
        |a, b| {
            (dark(a) && dark(b))
                || (dark(a) == dark(b) && apart(picture.at(a), picture.at(b)) <= SMOOTH)
        },
    )?;
    if sizes.is_empty() || sizes.len() > MAX_REGIONS {
        return Err(INVALID);
    }
    let mut sums = reserve(sizes.len(), [0u64; 4])?;
    let add = |sum: &mut [u64; 4], colour: Rgb| {
        for (sum, channel) in sum.iter_mut().zip(colour) {
            *sum += u64::from(channel);
        }
        sum[3] += 1;
    };
    let mean = |sum: &[u64; 4]| {
        let n = sum[3].max(1);
        [0, 1, 2].map(|i| ((sum[i] + n / 2) / n) as u8)
    };
    for index in 0..count {
        if region[index] != NONE {
            add(&mut sums[region[index] as usize], picture.at(index));
        }
    }
    // The soft pixels, from the regions inwards: each to the neighbour whose
    // colour is nearest to its own.
    let mut colours = Vec::new();
    colours
        .try_reserve_exact(sums.len())
        .map_err(|_| ALLOCATION_FAILURE)?;
    colours.extend(sums.iter().map(mean));
    let mut wave = Vec::new();
    for index in 0..count {
        if region[index] == NONE && picture.beside(index).any(|n| region[n] != NONE) {
            push(&mut wave, index as u32)?;
        }
    }
    while !wave.is_empty() {
        let mut next = Vec::new();
        let mut taken = Vec::new();
        for &index in &wave {
            let own = picture.at(index as usize);
            let nearest = picture
                .beside(index as usize)
                .filter(|&n| region[n] != NONE)
                .min_by_key(|&n| apart(own, colours[region[n] as usize]));
            if let Some(nearest) = nearest {
                push(&mut taken, (index, region[nearest]))?;
            }
        }
        for &(index, of) in &taken {
            region[index as usize] = of;
            sums[of as usize][3] += 1;
        }
        for &(index, _) in &taken {
            for beside in picture.beside(index as usize) {
                if region[beside] == NONE && !soft[beside] {
                    continue;
                }
                if region[beside] == NONE {
                    // Marked by losing its softness: in one wave only.
                    soft[beside] = false;
                    push(&mut next, beside as u32)?;
                }
            }
        }
        wave = next;
    }
    // Crumbs, and regions hardly different, join the nearest beside them.
    let mut joined: Vec<u32> = Vec::new();
    joined
        .try_reserve_exact(sums.len())
        .map_err(|_| ALLOCATION_FAILURE)?;
    joined.extend(0..sums.len() as u32);
    let mut area = reserve(sums.len(), 0u32)?;
    for &of in &region {
        if of != NONE {
            area[of as usize] += 1;
        }
    }
    for _ in 0..4 {
        // For each region, the one beside it whose colour is nearest.
        let mut nearest = reserve(sums.len(), (u32::MAX, NONE))?;
        for (a, b) in picture.pairs() {
            let (a, b) = (region[a], region[b]);
            if a == b || a == NONE || b == NONE {
                continue;
            }
            let (a, b) = (root(&mut joined, a), root(&mut joined, b));
            if a == b {
                continue;
            }
            let gap = apart(colours[a as usize], colours[b as usize]);
            for (one, other) in [(a, b), (b, a)] {
                nearest[one as usize] = nearest[one as usize].min((gap, other));
            }
        }
        let mut changed = false;
        for of in 0..sums.len() as u32 {
            let (gap, other) = nearest[of as usize];
            if other == NONE || (gap > SAME && area[of as usize] >= crumb) {
                continue;
            }
            let (a, b) = (root(&mut joined, of), root(&mut joined, other));
            if a == b {
                continue;
            }
            // The larger one keeps its colour.
            let (stays, goes) = if area[a as usize] >= area[b as usize] {
                (a, b)
            } else {
                (b, a)
            };
            joined[goes as usize] = stays;
            area[stays as usize] += area[goes as usize];
            changed = true;
        }
        if !changed {
            break;
        }
    }
    for of in &mut region {
        if *of != NONE {
            *of = root(&mut joined, *of);
        }
    }
    Ok((region, colours))
}

/// Steps 2 and 3: where the lines of the page are. `scale` is the pixels of
/// one unit of the sheet, `half_line` half the width of a line, in units.
fn lines(picture: &Picture<'_>, paper: Rgb, scale: f32, half_line: f32) -> Result<Vec<bool>, i32> {
    let steps = |units: f32| (units * scale * f32::from(STEP)).max(f32::from(STEP)) as u16;
    let crumb = (CRUMB * scale * scale).max(4.0) as u32;
    let (region, colours) = regions(picture, crumb)?;
    let count = region.len();
    let same = |a: usize, b: usize| region[a] == region[b];
    let radius = steps(LINE_RADIUS);
    // What is thin in its region.
    let edge = distance(
        picture,
        |index| picture.beside(index).any(|n| !same(index, n)),
        same,
    )?;
    let core = distance(picture, |index| edge[index] >= radius, same)?;
    let mut whole = reserve(colours.len(), 0u32)?;
    for &of in region.iter().filter(|&&of| of != NONE) {
        whole[of as usize] += 1;
    }
    let (part, sizes) = parts(picture, |index| core[index] <= radius + STEP, same)?;
    // A pen as wide as the disc is a line all along: a part is wide when it
    // is somewhat wider than that somewhere.
    let mut deep = reserve(sizes.len(), false)?;
    for index in 0..count {
        if part[index] != NONE {
            deep[part[index] as usize] |= edge[index] >= radius + radius / 4;
        }
    }
    let squares = |units: f32| (units * scale * scale) as u32;
    let (shape, dot) = (squares(SHAPE), squares(DOT));
    let mut wide = reserve(count, false)?;
    for index in 0..count {
        wide[index] = part[index] != NONE && deep[part[index] as usize] && {
            let size = sizes[part[index] as usize];
            size >= shape
                || (size >= dot
                    && u64::from(size) * 10 >= u64::from(whole[region[index] as usize]) * 6)
        };
    }
    drop((core, edge, part, sizes));
    let coloured = |index: usize| {
        region[index] != NONE && apart(colours[region[index] as usize], paper) > SEEN_ON_PAPER
    };
    let thin = |index: usize| !wide[index] && coloured(index);
    let (part, sizes) = parts(picture, thin, same)?;
    // What each thin part is, from its length, its shape and what it touches.
    let mut boxes = reserve(sizes.len(), [u32::MAX, u32::MAX, 0, 0])?;
    let mut owner = reserve(sizes.len(), NONE)?;
    for index in 0..count {
        if part[index] != NONE {
            let (x, y) = (
                (index % picture.width) as u32,
                (index / picture.width) as u32,
            );
            let b = &mut boxes[part[index] as usize];
            *b = [b[0].min(x), b[1].min(y), b[2].max(x), b[3].max(y)];
            owner[part[index] as usize] = region[index];
        }
    }
    let colour = |index: usize| colours[region[index] as usize];
    // Under each part, the colour it touches the most, found as a majority
    // is, then how much of its edge touches that one.
    let mut under = reserve(sizes.len(), (0u32, WHITE))?;
    let mut edges = reserve(sizes.len(), (0u32, 0u32))?;
    for counting in [false, true] {
        for (a, b) in picture.pairs() {
            for (own, other) in [(a, b), (b, a)] {
                if part[own] == NONE || same(own, other) || region[other] == NONE {
                    continue;
                }
                let of = part[own] as usize;
                let alike = apart(under[of].1, colour(other)) <= SAME;
                if counting {
                    edges[of].0 += u32::from(alike);
                    edges[of].1 += 1;
                } else if alike {
                    under[of].0 += 1;
                } else if under[of].0 == 0 {
                    under[of] = (1, colour(other));
                } else {
                    under[of].0 -= 1;
                }
            }
        }
    }
    let mut kinds = reserve(sizes.len(), Thin::Shape)?;
    for (of, kind) in kinds.iter_mut().enumerate() {
        let [x0, y0, x1, y1] = boxes[of];
        let length = ((x1 - x0 + 1) as f32).hypot((y1 - y0 + 1) as f32);
        let own = owner[of] as usize;
        let size = sizes[of];
        let is_dark = |colour: Rgb| apart(colour, [0; 3]) <= DARK;
        let most = u64::from(size) * 10 >= u64::from(whole[own]) * 8;
        *kind = if !most && length < LINE_LENGTH * scale {
            // A corner, or the point of a star.
            Thin::Shape
        } else if is_dark(colours[own]) {
            Thin::Line
        } else if edges[of].0 * 2 >= edges[of].1 && is_dark(under[of].1) {
            // Inside an outline: what there is to colour.
            Thin::Shape
        } else if most && size >= dot && length * length < 3.0 * size as f32 {
            Thin::Shape
        } else if edges[of].0 * 4 >= edges[of].1 * 3 {
            Thin::Line
        } else {
            Thin::Band
        };
    }
    let is = |index: usize, kind: Thin| part[index] != NONE && kinds[part[index] as usize] == kind;
    let ink = |index: usize| is(index, Thin::Line);
    // The bands join the shape they shade, the one they touch the most that
    // is not the paper; those of a rainbow, which shade none, stay together.
    let band = |index: usize| is(index, Thin::Band);
    let mut joins = reserve(sizes.len(), NONE)?;
    let mut votes: HashMap<(u32, u32), u32> = HashMap::new();
    for (a, b) in picture.pairs() {
        for (own, other) in [(a, b), (b, a)] {
            if band(own) && !same(own, other) && !band(other) && !ink(other) && coloured(other) {
                votes.try_reserve(1).map_err(|_| ALLOCATION_FAILURE)?;
                *votes.entry((part[own], region[other])).or_default() += 1;
            }
        }
    }
    let mut best = reserve(sizes.len(), 0u32)?;
    let mut votes: Vec<_> = votes.into_iter().collect();
    votes.sort_unstable();
    for ((of, to), count) in votes {
        if count > best[of as usize] {
            best[of as usize] = count;
            joins[of as usize] = to;
        }
    }
    // What each pixel is of: the shape or the paper, or bands of no shape.
    const BANDS: u32 = NONE - 1;
    let mut of = reserve(count, NONE)?;
    for index in 0..count {
        of[index] = if band(index) {
            match joins[part[index] as usize] {
                NONE => BANDS,
                to => to,
            }
        } else {
            region[index]
        };
    }
    let mut side = reserve(count, false)?;
    for (a, b) in picture.pairs() {
        if of[a] != of[b] && !ink(a) && !ink(b) {
            side[a] = true;
            side[b] = true;
        }
    }
    let far = distance(picture, |index| side[index], |_, _| true)?;
    let reach = steps(half_line).saturating_sub(STEP / 2);
    let mut lines = reserve(count, false)?;
    for index in 0..count {
        lines[index] = far[index] <= reach || ink(index);
    }
    drop(far);
    // A crumb of line goes; a hole too small to colour is filled.
    for kept in [true, false] {
        let (part, sizes) = parts(picture, |index| lines[index] == kept, |_, _| true)?;
        for index in 0..count {
            if part[index] != NONE && sizes[part[index] as usize] < crumb {
                lines[index] = !kept;
            }
        }
    }
    Ok(lines)
}

/// The steps of the pixels, smoothed: each point goes a little towards the
/// middle of its neighbours, a few times.
fn smoothed(ring: &mut [EpPoint]) {
    let n = ring.len();
    if n < 12 {
        return;
    }
    for _ in 0..5 {
        let first = ring[0];
        let mut before = ring[n - 1];
        for i in 0..n {
            let (here, after) = (ring[i], if i + 1 < n { ring[i + 1] } else { first });
            ring[i] = EpPoint {
                x: (before.x + 2.0 * here.x + after.x) / 4.0,
                y: (before.y + 2.0 * here.y + after.y) / 4.0,
            };
            before = here;
        }
    }
}

/// The page made of a picture of a sheet of `sheet` units: Ok(None) when it
/// shows nothing to draw a line around.
pub(super) fn page(
    pixels: &[u8],
    size: (u32, u32),
    sheet: (u32, u32),
    paper: u32,
) -> Result<Option<EpDocument>, i32> {
    let picture = Picture {
        pixels,
        width: size.0 as usize,
        height: size.1 as usize,
    };
    let (scale_x, scale_y) = (
        size.0 as f32 / sheet.0 as f32,
        size.1 as f32 / sheet.1 as f32,
    );
    let [_, r, g, b] = paper.to_be_bytes();
    // As wide as the lines of the pages of Color, on a sheet of their size.
    let half_line = (sheet.0.max(sheet.1) as f32 / 620.0).clamp(1.0, 4.0);
    let lines = lines(&picture, [r, g, b], scale_x.min(scale_y), half_line)?;
    let (part, sizes) = parts(&picture, |index| lines[index], |_, _| true)?;
    if sizes.is_empty() {
        return Ok(None);
    }
    if sizes.len() > MAX_STROKES {
        return Err(INVALID);
    }
    let mut boxes = reserve(sizes.len(), [usize::MAX, usize::MAX, 0, 0])?;
    for (index, &of) in part.iter().enumerate() {
        if of != NONE {
            let (x, y) = (index % picture.width, index / picture.width);
            let b = &mut boxes[of as usize];
            *b = [b[0].min(x), b[1].min(y), b[2].max(x), b[3].max(y)];
        }
    }
    let mut document = EpDocument::blank(sheet.0, sheet.1);
    let mut points_used = 0usize;
    for (of, &[left, top, right, bottom]) in boxes.iter().enumerate() {
        let (w, h) = (right - left + 1, bottom - top + 1);
        let mut cells = reserve(w * h, 0u8)?;
        for (index, cell) in cells.iter_mut().enumerate() {
            let at = (top + index / w) * picture.width + left + index % w;
            if part[at] == of as u32 {
                *cell = ZONE;
            }
        }
        let grid = Grid {
            width: w,
            height: h,
            cells,
        };
        let mut rings = outline(&grid)?;
        for ring in &mut rings {
            smoothed(ring);
        }
        let Ok(rings) = traced(rings, 0.3) else {
            continue;
        };
        let mut points = Vec::new();
        points
            .try_reserve_exact(rings.iter().map(Vec::len).sum())
            .map_err(|_| ALLOCATION_FAILURE)?;
        points.extend(rings.iter().flatten().map(|point| EpPoint {
            x: ((point.x + left as f32) / scale_x).clamp(0.0, sheet.0 as f32),
            y: ((point.y + top as f32) / scale_y).clamp(0.0, sheet.1 as f32),
        }));
        let counts: Vec<u32> = if rings.len() > 1 {
            rings.iter().map(|ring| ring.len() as u32).collect()
        } else {
            Vec::new()
        };
        let made = new_stroke(
            &document,
            &NewObject {
                points: &points,
                rgb: LINE_RGB,
                width: 0.25,
                style: EpObjectStyle {
                    kind: KIND_CONTOUR,
                    fill_enabled: 1,
                    fill_rgb: LINE_RGB,
                },
                param: 0,
                text: &[],
                look: PLAIN_LOOK,
                pressures: &[],
                rings: &counts,
                quant: 4,
                bottom: false,
                above: None,
            },
        );
        // A line too small to have a surface once on the sheet is no loss.
        let mut stroke = match made {
            Ok(stroke) => stroke,
            Err(INVALID) => continue,
            Err(status) => return Err(status),
        };
        points_used += stroke.points.len();
        if points_used > MAX_TOTAL_POINTS {
            return Err(INVALID);
        }
        stroke.revision = document.issue_revision();
        stroke.layer = LINES_LAYER;
        push(&mut document.strokes, stroke)?;
        document.count_attached(document.strokes.len() - 1);
    }
    if document.strokes.is_empty() {
        return Ok(None);
    }
    document.retained_points = document.active_points;
    document.retained_objects = document.strokes.len();
    document.layers[1] = Layer {
        id: LINES_LAYER,
        visible: true,
        locked: true,
    };
    document.layer_count = 2;
    Ok(Some(document))
}

/// The layer of the lines: the identifier it has in the pages of Color.
const LINES_LAYER: u8 = 2;

/// A NEW document: the colouring page of a drawing, from its picture (`width`
/// × `height` pixels of 1 to 4096 a side, four bytes each: red, green, blue,
/// one that is not read), of a sheet of `sheet_width` × `sheet_height` units
/// whose colour is `paper`. Its layers, bottom to top: identifier 0, active
/// and empty, where the child draws; identifier 2, locked, the lines, dark
/// closed contours. A white sheet, nothing in the history. NULL with
/// `out_status` 1 when the picture shows nothing to draw a line around, -1
/// for an invalid request or a picture with too much in it, -2 when memory
/// is missing; 0 with a document, which ep_document_free releases.
///
/// # Safety
/// Non-null `pixels` must address width × height × 4 initialized bytes;
/// `out_status` must be NULL or writable, and disjoint from them.
#[no_mangle]
pub unsafe extern "C" fn ep_document_from_picture(
    pixels: *const u8,
    width: u32,
    height: u32,
    sheet_width: u32,
    sheet_height: u32,
    paper: u32,
    out_status: *mut i32,
) -> *mut EpDocument {
    let sides = 1..=MAX_MASK_SIDE;
    let made = if pixels.is_null()
        || !sides.contains(&width)
        || !sides.contains(&height)
        || !(1..=MAX_DIMENSION).contains(&sheet_width)
        || !(1..=MAX_DIMENSION).contains(&sheet_height)
        || paper > 0x00ff_ffff
    {
        Err(INVALID)
    } else {
        let length = width as usize * height as usize * 4;
        page(
            unsafe { slice::from_raw_parts(pixels, length) },
            (width, height),
            (sheet_width, sheet_height),
            paper,
        )
    };
    let (pointer, status) = match made {
        Ok(Some(document)) => match owned_document(document) {
            pointer if pointer.is_null() => (pointer, ALLOCATION_FAILURE),
            pointer => (pointer, 0),
        },
        Ok(None) => (ptr::null_mut(), 1),
        Err(status) => (ptr::null_mut(), status),
    };
    if !out_status.is_null() {
        unsafe { out_status.write(status) };
    }
    pointer
}

#[cfg(test)]
mod tests;
