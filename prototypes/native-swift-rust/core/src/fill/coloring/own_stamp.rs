// SPDX-License-Identifier: MIT
//! « Mes tampons » (Color 1.5): what a child drew becomes a stamp of its own.
//! As for « Mon coloriage », the picture is what counts, not the objects: a
//! trait of chalk, a letter, another stamp, what the eraser took away.
//!
//! How it works, step by step:
//! 1. the picture is cut into regions of one colour, as for a colouring page;
//!    where nothing is drawn, the picture is transparent: a region apart;
//! 2. the regions of one colour, wherever they are, make one layer of the
//!    stamp; the largest layers first, the small ones over them;
//! 3. the outlines are traced, their steps smoothed, then written as curves
//!    through the middles of their sides, but for the corners, which stay;
//! 4. each layer has a thin outline of its own colour, which covers the
//!    thread of paper that two neighbours would leave between them;
//! 5. a drawing too long for a stamp is traced again, more simply, and at
//!    last without its smallest pieces.
use super::*;

/// A pixel at least this opaque is drawn.
const DRAWN: u8 = 110;
/// Two regions of one colour, for the eye.
const ONE_COLOUR: u32 = 26 * 26;
/// Half of it covers the seam between two layers, on the grid of 100 units.
const SEAM: f32 = 0.5;
/// A turn sharper than this, by its cosine, is a corner.
const CORNER_COS: f32 = 0.55;
/// The bounds of what is left beside the drawing on the grid.
const MARGIN: f32 = 2.0;

/// A colour that no drawing of the picture comes near.
fn nowhere(pixels: &[u8]) -> Rgb {
    let candidates: [Rgb; 6] = [
        [255, 0, 255],
        [0, 255, 0],
        [0, 255, 255],
        [255, 255, 0],
        [128, 0, 255],
        [255, 128, 0],
    ];
    let mut nearest = [u32::MAX; 6];
    let mut last: Rgb = [0; 3];
    for (index, pixel) in pixels.as_chunks::<4>().0.iter().enumerate() {
        let colour = [pixel[0], pixel[1], pixel[2]];
        if pixel[3] < DRAWN || (index > 0 && colour == last) {
            continue;
        }
        last = colour;
        for (nearest, candidate) in nearest.iter_mut().zip(candidates) {
            *nearest = (*nearest).min(apart(colour, candidate));
        }
    }
    let best = (0..6).max_by_key(|&i| (nearest[i], 6 - i)).unwrap_or(0);
    candidates[best]
}

/// One layer: the pixels of its colour, and that colour.
struct Shade {
    colour: Rgb,
    area: u32,
    rings: Vec<Vec<EpPoint>>,
}

/// The layers of the picture, the largest first; None when nothing is drawn.
fn shades(pixels: &[u8], w: usize, h: usize) -> Result<Option<Vec<Shade>>, i32> {
    let nowhere = nowhere(pixels);
    let mut solid = reserve(pixels.len(), 0u8)?;
    let mut drawn = 0usize;
    for (out, pixel) in solid
        .as_chunks_mut::<4>()
        .0
        .iter_mut()
        .zip(pixels.as_chunks::<4>().0)
    {
        *out = if pixel[3] < DRAWN {
            [nowhere[0], nowhere[1], nowhere[2], 0]
        } else {
            drawn += 1;
            [pixel[0], pixel[1], pixel[2], 255]
        };
    }
    if drawn < 24 {
        return Ok(None);
    }
    let picture = Picture {
        pixels: &solid,
        width: w,
        height: h,
    };
    let (region, colours) = regions(&picture, ((w * h) as u32 / 24_000).max(4))?;
    // How many pixels of each region are drawn: the edge of what is drawn is
    // that of the picture itself, whatever the regions made of it.
    let mut areas = reserve(colours.len(), 0u32)?;
    let mut counted = |index: usize| {
        if solid[4 * index + 3] != 0 {
            areas[region[index] as usize] += 1;
        }
    };
    (0..w * h).for_each(&mut counted);
    let mut order: Vec<usize> = (0..colours.len()).filter(|&i| areas[i] > 0).collect();
    order.sort_by_key(|&i| (std::cmp::Reverse(areas[i]), i));
    // Regions of one colour join; the largest one gives it.
    let mut shades: Vec<Shade> = Vec::new();
    let mut shade_of = reserve(colours.len(), NONE)?;
    for of in order {
        let same = shades
            .iter()
            .position(|shade| apart(shade.colour, colours[of]) <= ONE_COLOUR);
        let at = match same {
            Some(at) => at,
            // The colours of a photo have no end: what is left joins the
            // nearest one.
            None if shades.len() >= 64 => (0..shades.len())
                .min_by_key(|&i| apart(shades[i].colour, colours[of]))
                .unwrap_or(0),
            None => {
                push(
                    &mut shades,
                    Shade {
                        colour: colours[of],
                        area: 0,
                        rings: Vec::new(),
                    },
                )?;
                shades.len() - 1
            }
        };
        shades[at].area += areas[of];
        shade_of[of] = at as u32;
    }
    for (at, shade) in shades.iter_mut().enumerate() {
        let mut cells = reserve(w * h, 0u8)?;
        for (index, cell) in cells.iter_mut().enumerate() {
            if solid[4 * index + 3] != 0 && shade_of[region[index] as usize] == at as u32 {
                *cell = ZONE;
            }
        }
        shade.rings = outline(&Grid {
            width: w,
            height: h,
            cells,
        })?;
        for ring in &mut shade.rings {
            smoothed(ring);
        }
    }
    shades.sort_by_key(|shade| std::cmp::Reverse(shade.area));
    Ok(Some(shades))
}

/// A number of the grid, to a tenth, as short as it can be.
fn number(out: &mut String, value: f32) {
    let tenths = (value * 10.0).round() as i32;
    let sign = if tenths < 0 { "-" } else { "" };
    let (whole, tenth) = (tenths.abs() / 10, tenths.abs() % 10);
    let _ = if tenth == 0 {
        write!(out, " {sign}{whole}")
    } else {
        write!(out, " {sign}{whole}.{tenth}")
    };
}

/// A ring as curves: each corner is reached by a straight line, every other
/// point draws the curve towards the middle of the next side. A turn that the
/// curve would leave by more than its ring left the picture, `tolerance`,
/// is a corner too: that of a trait broken twice, between two long sides.
fn curved(out: &mut String, ring: &[EpPoint], tolerance: f32) {
    let n = ring.len();
    let middle = |a: EpPoint, b: EpPoint| EpPoint {
        x: (a.x + b.x) / 2.0,
        y: (a.y + b.y) / 2.0,
    };
    let corner: Vec<bool> = (0..n)
        .map(|i| {
            let (a, b, c) = (ring[(i + n - 1) % n], ring[i], ring[(i + 1) % n]);
            let (ux, uy, vx, vy) = (b.x - a.x, b.y - a.y, c.x - b.x, c.y - b.y);
            let lengths = ux.hypot(uy) * vx.hypot(vy);
            let away = (ux - vx).hypot(uy - vy) / 8.0;
            lengths == 0.0
                || (ux * vx + uy * vy) / lengths < CORNER_COS
                || away > 0.3 + 2.5 * tolerance
        })
        .collect();
    let mut put = |command: &str, points: &[EpPoint]| {
        if !out.is_empty() {
            out.push(' ');
        }
        out.push_str(command);
        for point in points {
            number(out, point.x);
            number(out, point.y);
        }
    };
    // Begins at a corner, or between two points.
    let first = corner.iter().position(|&c| c);
    let start = first.unwrap_or(0);
    let begin = match first {
        Some(at) => ring[at],
        None => middle(ring[n - 1], ring[0]),
    };
    put("M", &[begin]);
    for step in 0..n {
        let i = (start + step + usize::from(first.is_some())) % n;
        let (here, next) = (ring[i], ring[(i + 1) % n]);
        if corner[i] {
            put("L", &[here]);
        } else if corner[(i + 1) % n] {
            put("Q", &[here, next]);
        } else {
            put("Q", &[here, middle(here, next)]);
        }
    }
    put("Z", &[]);
}

/// The drawing of the stamp made of a picture, in the words of the catalogue
/// (`fill,stroke,width,path;…`): Ok(None) when nothing is drawn in it.
fn drawing(pixels: &[u8], w: usize, h: usize) -> Result<Option<String>, i32> {
    let Some(shades) = shades(pixels, w, h)? else {
        return Ok(None);
    };
    // What is drawn fills the grid, but for its margin, and stays in its
    // middle; its proportions are kept.
    let (mut low, mut high) = ([f32::INFINITY; 2], [f32::NEG_INFINITY; 2]);
    for point in shades.iter().flat_map(|shade| shade.rings.iter().flatten()) {
        for (axis, value) in [point.x, point.y].into_iter().enumerate() {
            low[axis] = low[axis].min(value);
            high[axis] = high[axis].max(value);
        }
    }
    let side = (high[0] - low[0]).max(high[1] - low[1]);
    if side <= 0.0 {
        return Ok(None);
    }
    let scale = (100.0 - 2.0 * MARGIN) / side;
    let shift = [0, 1].map(|axis| 50.0 - (low[axis] + high[axis]) / 2.0 * scale);
    let area = |ring: &[EpPoint]| {
        let twice: f32 = ring
            .iter()
            .zip(ring.iter().cycle().skip(1))
            .map(|(a, b)| a.x * b.y - b.x * a.y)
            .sum();
        twice.abs() / 2.0 * scale * scale
    };
    // Every ring, the largest first: its layer, its place there, its area.
    let mut order: Vec<(usize, usize, f32)> = shades
        .iter()
        .enumerate()
        .flat_map(|(of, shade)| {
            let rings = shade.rings.iter().enumerate();
            rings.map(move |(at, ring)| (of, at, area(ring)))
        })
        .filter(|&(_, _, area)| area > 0.1)
        .collect();
    order.sort_by(|a, b| b.2.total_cmp(&a.2).then((a.0, a.1).cmp(&(b.0, b.1))));
    // As fine as the eye sees first; then more simply; then without the
    // smallest pieces, however many they are.
    let mut tolerance = 0.12f32;
    while !order.is_empty() {
        let mut paths = reserve(shades.len(), String::new())?;
        for &(of, at, _) in &order {
            let ring = simplified(&shades[of].rings[at], tolerance / scale)?;
            if ring.len() < 3 {
                continue;
            }
            let ring: Vec<EpPoint> = ring
                .iter()
                .map(|point| EpPoint {
                    x: point.x * scale + shift[0],
                    y: point.y * scale + shift[1],
                })
                .collect();
            curved(&mut paths[of], &ring, tolerance);
        }
        let mut out = String::new();
        for (shade, path) in shades.iter().zip(&paths) {
            if path.is_empty() {
                continue;
            }
            let [r, g, b] = shade.colour;
            let separator = if out.is_empty() { "" } else { ";" };
            let _ = write!(
                out,
                "{separator}#{r:02x}{g:02x}{b:02x},#{r:02x}{g:02x}{b:02x},{SEAM},{path}"
            );
        }
        if out.is_empty() {
            return Ok(None);
        }
        if out.len() <= MAX_DRAWING_BYTES {
            debug_assert!(valid_drawing(out.as_bytes()));
            return Ok(Some(out));
        }
        if tolerance < 0.5 {
            tolerance *= 1.4;
        } else {
            order.truncate(order.len() * 4 / 5);
        }
    }
    Err(INVALID)
}

/// The drawing of a stamp made of a picture (« Mes tampons », Color 1.5):
/// `width` × `height` pixels of 8 to 2048 a side, four bytes each — red,
/// green, blue, not multiplied by the fourth, the opacity: where nothing is
/// drawn it is 0. An owned text in the words of ep_stamp_catalog,
/// `fill,stroke,width,path;…`, at most 16 384 bytes, for ep_add_object with
/// the kind of a stamp and the parameter 0xffffffff; release it with
/// ep_string_free. NULL with `out_status` 1 when nothing is drawn, -1 for an
/// invalid request or a picture with too much in it, -2 when memory is
/// missing; 0 with a text.
///
/// # Safety
/// Non-null `pixels` must address width × height × 4 initialized bytes;
/// `out_status` must be NULL or writable, and disjoint from them.
#[no_mangle]
pub unsafe extern "C" fn ep_stamp_from_picture(
    pixels: *const u8,
    width: u32,
    height: u32,
    out_status: *mut i32,
) -> *mut c_char {
    let sides = 8..=2048;
    let made = if pixels.is_null() || !sides.contains(&width) || !sides.contains(&height) {
        Err(INVALID)
    } else {
        let length = width as usize * height as usize * 4;
        drawing(
            unsafe { slice::from_raw_parts(pixels, length) },
            width as usize,
            height as usize,
        )
    };
    let (text, status) = match made {
        Ok(Some(text)) => match catalogues::owned_text(&text) {
            pointer if pointer.is_null() => (pointer, ALLOCATION_FAILURE),
            pointer => (pointer, 0),
        },
        Ok(None) => (ptr::null_mut(), 1),
        Err(status) => (ptr::null_mut(), status),
    };
    if !out_status.is_null() {
        unsafe { out_status.write(status) };
    }
    text
}

#[cfg(test)]
mod tests;
