// SPDX-License-Identifier: MIT
//! The eraser of Color 1.3, which erases where it passes: every object it
//! touches, on every unlocked and visible layer, keeps a hole there — a trait,
//! a filled shape, a text, a stamp, a zone of the paint pot alike, a thick
//! trait bitten rather than cut through. The objects keep their points: the
//! hole is a pass of the eraser, its line and its radius, kept in the
//! object's own units, so that it moves, grows, turns and mirrors with it.
//!
//! One rub is one step for Annuler: the calls of one gesture join the same
//! batch, and a hole that the next call continues grows rather than a new
//! one starting. At the end of the rub, the objects that it has erased all
//! over leave the drawing, in the same step: nothing invisible stays behind.
//!
//! What a hole covers: the points of the sheet within its radius of its
//! line (a dot for a press without a move). The screen, the film, the
//! exports and the paint pot all draw the object, then take the holes away.

use super::*;

/// What a command of this eraser is, for joining the next call to it.
const HOLES_BATCH: u8 = 3;

/// The most samples the test of an object erased all over takes; beyond, the
/// object is kept, as when a part of it is still there.
const MAX_SAMPLES: f64 = 1_000_000.0;

/// The sides of the polygon that stands for an ellipse in the tests.
const ELLIPSE_SIDES: usize = 256;

/// The rub that goes on, while its step is the last of the history: the
/// revision it gave each object it changed, to know which last hole is its
/// own and may grow.
pub(crate) struct Rub {
    revisions: Vec<u64>,
}

#[derive(Clone, Copy, Debug, PartialEq)]
struct P {
    x: f64,
    y: f64,
}

fn at(point: EpPoint) -> P {
    P {
        x: f64::from(point.x),
        y: f64::from(point.y),
    }
}

fn distance_to_segment(p: P, a: P, b: P) -> f64 {
    let (dx, dy) = (b.x - a.x, b.y - a.y);
    let length = dx * dx + dy * dy;
    let t = if length == 0.0 {
        0.0
    } else {
        (((p.x - a.x) * dx + (p.y - a.y) * dy) / length).clamp(0.0, 1.0)
    };
    (p.x - (a.x + t * dx)).hypot(p.y - (a.y + t * dy))
}

fn cross(o: P, a: P, b: P) -> f64 {
    (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x)
}

fn segments_cross(a: P, b: P, c: P, d: P) -> bool {
    let (d1, d2) = (cross(c, d, a), cross(c, d, b));
    let (d3, d4) = (cross(a, b, c), cross(a, b, d));
    ((d1 > 0.0 && d2 < 0.0) || (d1 < 0.0 && d2 > 0.0))
        && ((d3 > 0.0 && d4 < 0.0) || (d3 < 0.0 && d4 > 0.0))
}

fn segment_distance(a: P, b: P, c: P, d: P) -> f64 {
    if segments_cross(a, b, c, d) {
        return 0.0;
    }
    distance_to_segment(a, c, d)
        .min(distance_to_segment(b, c, d))
        .min(distance_to_segment(c, a, b))
        .min(distance_to_segment(d, a, b))
}

/// How far from its line, its outline or its box an object may paint: half
/// its width, and more for the tools whose marks spread or repeat a pattern
/// past it; a little more for the smoothing of the edges.
fn extent(stroke: &Stroke) -> f64 {
    let width = f64::from(stroke.width);
    match stroke.style.kind {
        0 => match stroke.extras.look.tool {
            TOOL_ROUND | TOOL_CALLIGRAPHY => width / 2.0 + 1.0,
            // Square ends: half the width times √2 at their corners.
            TOOL_FELT => width * 0.75 + 1.0,
            TOOL_CHALK | TOOL_AIRBRUSH => width * 0.8 + 1.0,
            _ => width * 3.0 + 2.0,
        },
        // The size of a text: its letters may go a little past its box.
        KIND_TEXT => width / 2.0 + 1.0,
        KIND_STAMP => 1.0,
        // Square ends and corners reach half the width times √2.
        _ => width * 0.75 + 1.0,
    }
}

/// The geometry of an object where the sheet shows it, before its mirror
/// and its rotation: what holes are measured against.
struct Shape<'a> {
    stroke: &'a Stroke,
    low: P,
    high: P,
    filled: bool,
    extent: f64,
}

impl<'a> Shape<'a> {
    fn of(stroke: &'a Stroke) -> Self {
        let (low, high) = visible_box(stroke);
        let (low, high) = (at(low), at(high));
        let mut extent = extent(stroke);
        if stroke.style.kind == 3 {
            // The polygon of an ellipse lies a little inside it.
            let radius = (high.x - low.x).max(high.y - low.y) / 2.0;
            extent += radius * (1.0 - (std::f64::consts::PI / ELLIPSE_SIDES as f64).cos());
        }
        let filled = match stroke.style.kind {
            KIND_TEXT | KIND_STAMP => true,
            2 | 3 | KIND_CONTOUR => stroke.style.fill_enabled == 1,
            _ => false,
        };
        Self {
            stroke,
            low,
            high,
            filled,
            extent,
        }
    }

    /// Its box, grown by how far it may paint.
    fn bounds(&self, grow: f64) -> (P, P) {
        let grow = grow + self.extent;
        (
            P {
                x: self.low.x - grow,
                y: self.low.y - grow,
            },
            P {
                x: self.high.x + grow,
                y: self.high.y + grow,
            },
        )
    }

    /// Calls `visit` with each side of its line, outline or box, until it
    /// returns true; says whether it did.
    fn any_edge(&self, mut visit: impl FnMut(P, P) -> bool) -> bool {
        let stroke = self.stroke;
        let point = |index: usize| at(stroke.point_at(index));
        match stroke.style.kind {
            0 | 1 => {
                let count = stroke.points.len();
                if count == 1 {
                    return visit(point(0), point(0));
                }
                (1..count).any(|index| visit(point(index - 1), point(index)))
            }
            3 => {
                let centre = P {
                    x: (self.low.x + self.high.x) / 2.0,
                    y: (self.low.y + self.high.y) / 2.0,
                };
                let (rx, ry) = (
                    (self.high.x - self.low.x) / 2.0,
                    (self.high.y - self.low.y) / 2.0,
                );
                let on = |side: usize| {
                    let angle = std::f64::consts::TAU * side as f64 / ELLIPSE_SIDES as f64;
                    P {
                        x: centre.x + rx * angle.cos(),
                        y: centre.y + ry * angle.sin(),
                    }
                };
                (0..ELLIPSE_SIDES).any(|side| visit(on(side), on(side + 1)))
            }
            KIND_CONTOUR => {
                let mut start = 0usize;
                let single = [stroke.points.len() as u32];
                let rings: &[u32] = if stroke.extras.rings.is_empty() {
                    &single
                } else {
                    &stroke.extras.rings
                };
                for &ring in rings {
                    let ring = ring as usize;
                    for offset in 0..ring {
                        let next = if offset + 1 == ring { 0 } else { offset + 1 };
                        if visit(point(start + offset), point(start + next)) {
                            return true;
                        }
                    }
                    start += ring;
                }
                false
            }
            // A rectangle, a text, a stamp: the four sides of the box.
            _ => {
                let (a, c) = (self.low, self.high);
                let (b, d) = (P { x: c.x, y: a.y }, P { x: a.x, y: c.y });
                visit(a, b) || visit(b, c) || visit(c, d) || visit(d, a)
            }
        }
    }

    /// Whether `p` lies in its painted inside: a filled shape, a zone, the
    /// box of a text or a stamp. Never for a trait or a hollow outline.
    fn inside(&self, p: P) -> bool {
        if !self.filled {
            return false;
        }
        match self.stroke.style.kind {
            3 => {
                let (rx, ry) = (
                    (self.high.x - self.low.x) / 2.0,
                    (self.high.y - self.low.y) / 2.0,
                );
                let (cx, cy) = (
                    (self.low.x + self.high.x) / 2.0,
                    (self.low.y + self.high.y) / 2.0,
                );
                rx > 0.0 && ry > 0.0 && {
                    let (u, v) = ((p.x - cx) / rx, (p.y - cy) / ry);
                    u * u + v * v <= 1.0
                }
            }
            KIND_CONTOUR => {
                // Even-odd, as a contour with rings is filled; for one ring
                // without self-crossing it is the same as non-zero.
                let mut inside = false;
                self.any_edge(|a, b| {
                    if (a.y > p.y) != (b.y > p.y) {
                        let x = a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x);
                        if p.x < x {
                            inside = !inside;
                        }
                    }
                    false
                });
                inside
            }
            _ => p.x >= self.low.x && p.x <= self.high.x && p.y >= self.low.y && p.y <= self.high.y,
        }
    }

    /// Whether the eraser of `radius` going from `a` to `b` reaches paint.
    fn touched_by(&self, a: P, b: P, radius: f64) -> bool {
        let (low, high) = self.bounds(radius);
        if a.x.max(b.x) < low.x
            || a.x.min(b.x) > high.x
            || a.y.max(b.y) < low.y
            || a.y.min(b.y) > high.y
        {
            return false;
        }
        if self.inside(a) || self.inside(b) {
            return true;
        }
        let reach = radius + self.extent;
        self.any_edge(|c, d| segment_distance(a, b, c, d) <= reach)
    }
}

/// The turn and mirror of an object, undone: where a point of the sheet is
/// in the object as the sheet shows it before them (document_renderer.dart,
/// untransformedPoint). They keep distances.
fn unturn(stroke: &Stroke) -> impl Fn(P) -> P {
    let look = stroke.extras.look;
    let (low, high) = visible_box(stroke);
    let centre = P {
        x: (f64::from(low.x) + f64::from(high.x)) / 2.0,
        y: (f64::from(low.y) + f64::from(high.y)) / 2.0,
    };
    let rotation = f64::from(look.rotation);
    let (sin, cos) = rotation.sin_cos();
    let turned = look.rotation != 0.0 || look.mirror != 0;
    move |p: P| {
        if !turned {
            return p;
        }
        let (dx, dy) = (p.x - centre.x, p.y - centre.y);
        let mut u = dx * cos + dy * sin;
        let mut v = -dx * sin + dy * cos;
        if look.mirror & 1 != 0 {
            u = -u;
        }
        if look.mirror & 2 != 0 {
            v = -v;
        }
        P {
            x: centre.x + u,
            y: centre.y + v,
        }
    }
}

/// A point the sheet shows before the turn, in the object's own units.
fn to_base(stroke: &Stroke, p: P) -> EpPoint {
    EpPoint {
        x: ((p.x - stroke.translation[0]) / stroke.scale) as f32,
        y: ((p.y - stroke.translation[1]) / stroke.scale) as f32,
    }
}

/// The parts of `path` that may reach the sheet when the eraser has this
/// `radius`: each side cut to the sheet grown by the radius, where every
/// point the eraser reaches on the sheet lies (a side is straight, the
/// grown sheet a box). Consecutive parts are separate runs.
fn runs_on_sheet(path: &[EpPoint], radius: f64, width: u32, height: u32) -> Vec<Vec<P>> {
    let (low, high) = (
        P {
            x: -radius,
            y: -radius,
        },
        P {
            x: f64::from(width) + radius,
            y: f64::from(height) + radius,
        },
    );
    let inside = |p: P| p.x >= low.x && p.x <= high.x && p.y >= low.y && p.y <= high.y;
    let mut runs: Vec<Vec<P>> = Vec::new();
    let mut current: Vec<P> = Vec::new();
    if path.len() == 1 {
        let p = at(path[0]);
        if inside(p) {
            runs.push(vec![p]);
        }
        return runs;
    }
    for pair in path.windows(2) {
        let (a, b) = (at(pair[0]), at(pair[1]));
        // Liang–Barsky: the part of the side inside the box.
        let (dx, dy) = (b.x - a.x, b.y - a.y);
        let (mut t0, mut t1) = (0.0f64, 1.0f64);
        let mut keep = true;
        for (p, q) in [
            (-dx, a.x - low.x),
            (dx, high.x - a.x),
            (-dy, a.y - low.y),
            (dy, high.y - a.y),
        ] {
            if p == 0.0 {
                if q < 0.0 {
                    keep = false;
                    break;
                }
            } else {
                let t = q / p;
                if p < 0.0 {
                    t0 = t0.max(t);
                } else {
                    t1 = t1.min(t);
                }
            }
        }
        if !keep || t0 > t1 {
            if !current.is_empty() {
                runs.push(std::mem::take(&mut current));
            }
            continue;
        }
        let start = if t0 == 0.0 {
            a
        } else {
            P {
                x: a.x + t0 * dx,
                y: a.y + t0 * dy,
            }
        };
        let end = if t1 == 1.0 {
            b
        } else {
            P {
                x: a.x + t1 * dx,
                y: a.y + t1 * dy,
            }
        };
        if current.last() != Some(&start) {
            if !current.is_empty() {
                runs.push(std::mem::take(&mut current));
            }
            current.push(start);
        }
        current.push(end);
        if t1 < 1.0 {
            runs.push(std::mem::take(&mut current));
        }
    }
    if !current.is_empty() {
        runs.push(current);
    }
    runs
}

/// What one call does to one object.
enum Change {
    /// A new hole, last of the object's holes.
    New(usize, Hole),
    /// The object's last hole, this rub's own, goes on with these points.
    Grow(usize, Vec<EpPoint>),
}

/// One call of a rub of the eraser of Color 1.3, along `path` (centres of the
/// eraser, `radius` in units of the sheet): each object of `targets` that it
/// reaches gets a hole there. The interface names the objects that may be in
/// its reach (by their boxes); the core decides which ones it really reaches.
/// Every target must be on an unlocked and visible layer.
///
/// `merge` 1 joins this call to the rub whose step is the last of the
/// history, when there is one: one step for the whole gesture; a hole that
/// this call continues from the end of the previous call grows. Call
/// `ep_rub_end` when the gesture ends.
///
/// Returns the number of objects changed (0: nothing reached), -1 invalid
/// arguments or limits, -2 allocation failure; nothing changes then.
///
/// # Safety
/// Non-null `document` must be live, aligned and exclusively accessible;
/// `path` readable for `count` points and `targets` for `target_count`
/// indices, aligned, read during the call only.
#[no_mangle]
#[allow(clippy::too_many_lines)]
pub unsafe extern "C" fn ep_rub(
    document: *mut EpDocument,
    path: *const EpPoint,
    count: usize,
    radius: f32,
    targets: *const usize,
    target_count: usize,
    merge: u32,
) -> i32 {
    let Some(doc) = (unsafe { document.as_mut() }) else {
        return INVALID;
    };
    if path.is_null()
        || !(1..=MAX_HOLE_POINTS).contains(&count)
        || !(radius.is_finite() && radius > 0.0 && radius <= 4096.0)
        || merge > 1
        || (target_count != 0 && targets.is_null())
        || target_count > MAX_STROKES
    {
        return INVALID;
    }
    let path = unsafe { slice::from_raw_parts(path, count) };
    if !path.iter().all(|p| p.x.is_finite() && p.y.is_finite()) {
        return INVALID;
    }
    let targets: &[usize] = if target_count == 0 {
        &[]
    } else {
        unsafe { slice::from_raw_parts(targets, target_count) }
    };
    let reachable = |index: usize| {
        doc.strokes.get(index).is_some_and(|stroke| {
            !doc.locked(stroke.layer)
                && doc
                    .layers()
                    .iter()
                    .any(|layer| layer.id == stroke.layer && layer.visible)
        })
    };
    if !targets.iter().all(|&index| reachable(index)) {
        return INVALID;
    }
    let mut targets: Vec<usize> = targets.to_vec();
    targets.sort_unstable();
    targets.dedup();

    let radius = f64::from(radius);
    let runs = runs_on_sheet(path, radius, doc.width, doc.height);
    let merging = merge == 1
        && doc.rub.is_some()
        && doc.cursor == doc.history.len()
        && matches!(
            doc.history.last(),
            Some(Edit::Batch {
                kind: HOLES_BATCH,
                ..
            })
        );
    // The holes of one rub show in the film after the objects it found.
    let order = doc.strokes.len() as u32;
    let mut changes: Vec<Change> = Vec::new();
    let mut added_points = 0usize;
    let mut new_holes = 0usize;
    for &index in &targets {
        let stroke = &doc.strokes[index];
        let shape = Shape::of(stroke);
        let unturned = unturn(stroke);
        let base_radius = (radius / stroke.scale) as f32;
        if !(base_radius.is_finite() && base_radius > 0.0) {
            continue;
        }
        // This rub changed the object last: its last hole is the rub's own.
        let own_last = merging
            && doc
                .rub
                .as_ref()
                .is_some_and(|rub| rub.revisions.contains(&stroke.revision));
        let mut holes_now = stroke.extras.holes.len();
        let mut first_run = true;
        for run in &runs {
            let local: Vec<P> = run.iter().map(|&p| unturned(p)).collect();
            let reached = if local.len() == 1 {
                shape.touched_by(local[0], local[0], radius).then_some(0)
            } else {
                (1..local.len())
                    .find(|&i| shape.touched_by(local[i - 1], local[i], radius))
                    .map(|i| i - 1)
            };
            let Some(start) = reached else {
                first_run = false;
                continue;
            };
            let base: Vec<EpPoint> = local.iter().map(|&p| to_base(stroke, p)).collect();
            let last = stroke.extras.holes.last();
            let grows = first_run
                && own_last
                && local.len() > 1
                && last.is_some_and(|hole| {
                    hole.radius == base_radius
                        && hole.points.last() == base.first()
                        && hole.points.len() + base.len() - 1 <= MAX_HOLE_POINTS
                });
            first_run = false;
            if grows {
                added_points += base.len() - 1;
                changes.push(Change::Grow(index, base[1..].to_vec()));
            } else if holes_now < MAX_HOLES_PER_OBJECT {
                let points = base[start..].to_vec();
                added_points += points.len();
                new_holes += 1;
                holes_now += 1;
                changes.push(Change::New(
                    index,
                    Hole {
                        radius: base_radius,
                        order,
                        points,
                    },
                ));
            }
        }
    }
    if changes.is_empty() {
        return 0;
    }
    if new_holes > MAX_TOTAL_HOLES - doc.active_holes
        || added_points > MAX_TOTAL_HOLE_POINTS - doc.active_hole_points
    {
        return INVALID;
    }
    let mut changed: Vec<usize> = changes
        .iter()
        .map(|change| match change {
            Change::New(index, _) | Change::Grow(index, _) => *index,
        })
        .collect();
    changed.dedup();
    if doc
        .next_revision
        .checked_add(changes.len() as u64)
        .is_none()
    {
        return INVALID;
    }
    if let Err(status) = doc.prepare_edit(added_points, 0, true) {
        return status;
    }
    // Every reservation before the first change: never half a call.
    let mut inverses: Vec<Edit> = Vec::new();
    if inverses.try_reserve(new_holes).is_err() {
        return ALLOCATION_FAILURE;
    }
    if merging {
        if let Some(Edit::Batch { edits, .. }) = doc.history.last_mut() {
            if edits.try_reserve(new_holes).is_err() {
                return ALLOCATION_FAILURE;
            }
        }
    }
    let mut revisions: Vec<u64> = match (merging, doc.rub.take()) {
        (true, Some(rub)) => rub.revisions,
        _ => Vec::new(),
    };
    if revisions.try_reserve(changed.len()).is_err() {
        return ALLOCATION_FAILURE;
    }
    for change in &changes {
        let status = match change {
            Change::New(index, _) => doc.strokes[*index].extras.holes.try_reserve(1),
            Change::Grow(index, points) => doc.strokes[*index]
                .extras
                .holes
                .last_mut()
                .map_or(Ok(()), |hole| hole.points.try_reserve(points.len())),
        };
        if status.is_err() {
            // The rub stays as it was: its revisions go back.
            if merging {
                doc.rub = Some(Rub { revisions });
            }
            return ALLOCATION_FAILURE;
        }
    }
    for change in changes {
        let index = match &change {
            Change::New(index, _) | Change::Grow(index, _) => *index,
        };
        let revision = doc.issue_revision();
        let stroke = &mut doc.strokes[index];
        let before = usize::from(stroke.needs_v6());
        let previous = std::mem::replace(&mut stroke.revision, revision);
        match change {
            Change::New(_, hole) => {
                doc.active_holes += 1;
                doc.active_hole_points += hole.points.len();
                stroke.extras.holes.push(hole);
                inverses.push(Edit::Hole {
                    index,
                    hole: None,
                    revision: previous,
                });
            }
            Change::Grow(_, points) => {
                doc.active_hole_points += points.len();
                if let Some(hole) = stroke.extras.holes.last_mut() {
                    hole.points.extend_from_slice(&points);
                }
            }
        }
        let after = usize::from(doc.strokes[index].needs_v6());
        doc.active_v6 = doc.active_v6 - before + after;
        revisions.retain(|&known| known != previous);
        revisions.push(revision);
    }
    // Undo applies the inverses from the last change back to the first.
    inverses.reverse();
    if merging {
        if let Some(Edit::Batch { edits, .. }) = doc.history.last_mut() {
            edits.splice(0..0, inverses);
        }
        doc.retained_points += added_points;
    } else {
        doc.commit_edit(
            Edit::Batch {
                edits: inverses,
                kind: HOLES_BATCH,
            },
            added_points,
            0,
        );
    }
    doc.rub = Some(Rub { revisions });
    changed.len() as i32
}

/// Ends the rub whose step is the last of the history: the objects it
/// changed that it has erased all over leave the drawing, in that same step.
/// Returns how many left (0 also when no rub goes on), -2 when memory is
/// missing (the rub is over all the same).
///
/// # Safety
/// Non-null `document` must be live, aligned and exclusively accessible.
#[no_mangle]
pub unsafe extern "C" fn ep_rub_end(document: *mut EpDocument) -> i32 {
    let Some(doc) = (unsafe { document.as_mut() }) else {
        return INVALID;
    };
    let Some(rub) = doc.rub.take() else {
        return 0;
    };
    if doc.cursor != doc.history.len()
        || !matches!(
            doc.history.last(),
            Some(Edit::Batch {
                kind: HOLES_BATCH,
                ..
            })
        )
    {
        return 0;
    }
    let mut gone: Vec<usize> = (0..doc.strokes.len())
        .filter(|&index| {
            rub.revisions.contains(&doc.strokes[index].revision)
                && erased_all_over(&doc.strokes[index])
        })
        .collect();
    if gone.is_empty() {
        return 0;
    }
    let mut inverses: Vec<Edit> = Vec::new();
    if inverses.try_reserve(gone.len()).is_err() {
        return ALLOCATION_FAILURE;
    }
    if let Some(Edit::Batch { edits, .. }) = doc.history.last_mut() {
        if edits.try_reserve(gone.len()).is_err() {
            return ALLOCATION_FAILURE;
        }
    }
    // The highest index first: removing one never moves one still to come.
    gone.sort_unstable_by(|a, b| b.cmp(a));
    for &index in &gone {
        let stroke = doc.strokes.remove(index);
        doc.count_detached(&stroke);
        inverses.push(Edit::Presence {
            index,
            detached: Some(stroke),
        });
    }
    inverses.reverse();
    if let Some(Edit::Batch { edits, .. }) = doc.history.last_mut() {
        edits.splice(0..0, inverses);
    }
    gone.len() as i32
}

/// The passes of the eraser, as capsules where the sheet shows the object
/// before its turn: segment ends and radius.
fn capsules(stroke: &Stroke) -> Vec<(P, P, f64)> {
    let mut capsules = Vec::new();
    for hole in &stroke.extras.holes {
        let radius = f64::from(hole.radius) * stroke.scale;
        let shown = |p: EpPoint| at(Stroke::transformed(p, stroke.scale, stroke.translation));
        if hole.points.len() == 1 {
            let p = shown(hole.points[0]);
            capsules.push((p, p, radius));
        }
        for pair in hole.points.windows(2) {
            capsules.push((shown(pair[0]), shown(pair[1]), radius));
        }
    }
    capsules
}

/// Segments sorted into the cells of a grid over a box: those whose reach
/// meets a cell are listed in it, so that a point asks its cell alone.
struct Grid {
    low: P,
    cell: f64,
    columns: usize,
    rows: usize,
    cells: Vec<Vec<u32>>,
}

impl Grid {
    fn new(low: P, high: P) -> Self {
        let side = (high.x - low.x).max(high.y - low.y).max(1.0);
        let cell = (side / 128.0).max(0.5);
        let columns = (((high.x - low.x) / cell).ceil() as usize).clamp(1, 129);
        let rows = (((high.y - low.y) / cell).ceil() as usize).clamp(1, 129);
        Self {
            low,
            cell,
            columns,
            rows,
            cells: (0..columns * rows).map(|_| Vec::new()).collect(),
        }
    }

    fn span(&self, from: f64, to: f64, along: f64, count: usize) -> Option<(usize, usize)> {
        let first = ((from - along) / self.cell).floor();
        let last = ((to - along) / self.cell).floor();
        if last < 0.0 || first >= count as f64 {
            return None;
        }
        Some((first.max(0.0) as usize, (last as usize).min(count - 1)))
    }

    fn insert(&mut self, id: u32, a: P, b: P, reach: f64) {
        let Some((c0, c1)) = self.span(
            a.x.min(b.x) - reach,
            a.x.max(b.x) + reach,
            self.low.x,
            self.columns,
        ) else {
            return;
        };
        let Some((r0, r1)) = self.span(
            a.y.min(b.y) - reach,
            a.y.max(b.y) + reach,
            self.low.y,
            self.rows,
        ) else {
            return;
        };
        for row in r0..=r1 {
            for column in c0..=c1 {
                self.cells[row * self.columns + column].push(id);
            }
        }
    }

    fn at(&self, p: P) -> &[u32] {
        let column = ((p.x - self.low.x) / self.cell).floor();
        let row = ((p.y - self.low.y) / self.cell).floor();
        if column < 0.0 || row < 0.0 || column >= self.columns as f64 || row >= self.rows as f64 {
            return &[];
        }
        &self.cells[row as usize * self.columns + column as usize]
    }
}

/// Whether the holes of an object cover all that it paints. Sampled on a
/// grid fine enough for its smallest hole, each sample checked with the
/// margin of its cell, so that the answer errs only on the side of keeping:
/// an object that may still show a pixel is never taken away.
pub(crate) fn erased_all_over(stroke: &Stroke) -> bool {
    if stroke.extras.holes.is_empty() {
        return false;
    }
    let capsules = capsules(stroke);
    // A point of the object itself that is still there ends it at once.
    let own_points_painted = matches!(stroke.style.kind, 0 | 1 | 2 | KIND_CONTOUR);
    // Most of the objects that a gesture touches keep a part of themselves:
    // a few of their own points, asked of every pass, say so before any
    // grid is made (Color 1.4). Each is asked as the grid would ask it, of
    // all the passes rather than of those of its cell: an answer of the same
    // sense.
    if own_points_painted {
        let count = stroke.points.len();
        let mut probes = [
            0,
            count / 4,
            count / 2,
            count * 3 / 4,
            count.saturating_sub(1),
        ];
        probes.sort_unstable();
        let mut last = usize::MAX;
        for index in probes {
            if index == last || index >= count {
                continue;
            }
            last = index;
            let p = at(stroke.point_at(index));
            if !capsules
                .iter()
                .any(|&(a, b, radius)| distance_to_segment(p, a, b) <= radius)
            {
                return false;
            }
        }
    }
    let shape = Shape::of(stroke);
    let smallest = capsules.iter().map(|c| c.2).fold(f64::INFINITY, f64::min);
    let largest = capsules.iter().map(|c| c.2).fold(0.0, f64::max);
    let (low, high) = shape.bounds(0.0);
    let area = (high.x - low.x).max(0.0) * (high.y - low.y).max(0.0);
    let step = (smallest / 3.0).max((area / MAX_SAMPLES).sqrt());
    let margin = step * std::f64::consts::FRAC_1_SQRT_2 * 1.0001;
    // NaN never reaches here: the radii are positive and finite.
    if margin >= largest || !step.is_finite() {
        return false;
    }
    let mut holes = Grid::new(low, high);
    for (id, &(a, b, radius)) in capsules.iter().enumerate() {
        holes.insert(id as u32, a, b, radius);
    }
    let covered = |p: P, margin: f64| {
        holes.at(p).iter().any(|&id| {
            let (a, b, radius) = capsules[id as usize];
            distance_to_segment(p, a, b) <= radius - margin
        })
    };
    if own_points_painted
        && (0..stroke.points.len()).any(|index| !covered(at(stroke.point_at(index)), 0.0))
    {
        return false;
    }
    // The sides of its line or outline, for the samples near them.
    let mut sides: Vec<(P, P)> = Vec::new();
    shape.any_edge(|a, b| {
        sides.push((a, b));
        false
    });
    let mut near = Grid::new(low, high);
    let reach = shape.extent + margin;
    for (id, &(a, b)) in sides.iter().enumerate() {
        near.insert(id as u32, a, b, reach);
    }
    let columns = ((high.x - low.x) / step).ceil() as usize;
    let rows = ((high.y - low.y) / step).ceil() as usize;
    for row in 0..rows {
        let y = low.y + (row as f64 + 0.5) * step;
        for column in 0..columns {
            let p = P {
                x: low.x + (column as f64 + 0.5) * step,
                y,
            };
            let painted = shape.inside(p)
                || near.at(p).iter().any(|&id| {
                    let (a, b) = sides[id as usize];
                    distance_to_segment(p, a, b) <= reach
                });
            if painted && !covered(p, margin) {
                return false;
            }
        }
    }
    true
}

/// One hole as the C contract gives it: radius and order, and how many of
/// the points copied with it are its own, in order.
#[repr(C)]
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EpHole {
    pub radius: f32,
    pub order: u32,
    pub point_count: u32,
}

/// The number of holes of the object at `index`, and in `out_point_count`
/// (when not NULL) the number of their points; 0 for an object without
/// holes, NULL, an index outside the drawing.
///
/// # Safety
/// Non-null `document` must be live, aligned and not concurrently mutated;
/// non-null `out_point_count` writable and aligned.
#[no_mangle]
pub unsafe extern "C" fn ep_object_hole_count(
    document: *const EpDocument,
    index: usize,
    out_point_count: *mut usize,
) -> usize {
    let (holes, points) = unsafe { document.as_ref() }
        .and_then(|doc| doc.strokes.get(index))
        .map_or((0, 0), |stroke| {
            (stroke.extras.holes.len(), stroke.hole_points())
        });
    if !out_point_count.is_null() {
        unsafe { out_point_count.write(points) };
    }
    holes
}

/// Copies the holes of the object at `index`, oldest first, and their points
/// one hole after the other: where the sheet shows them before the object's
/// mirror and rotation, as ep_copy_points gives its points, the radius in
/// units of the sheet. Returns the hole count, 0 for an object without
/// holes, -1 for NULL, an index outside the drawing or capacities below the
/// counts of ep_object_hole_count (nothing is written then).
///
/// # Safety
/// As ep_object_hole_count; non-null outputs must be writable for their
/// capacities, aligned and disjoint from the document and from each other.
#[no_mangle]
pub unsafe extern "C" fn ep_copy_holes(
    document: *const EpDocument,
    index: usize,
    out_holes: *mut EpHole,
    hole_capacity: usize,
    out_points: *mut EpPoint,
    point_capacity: usize,
) -> i32 {
    let Some(stroke) = (unsafe { document.as_ref() }).and_then(|doc| doc.strokes.get(index)) else {
        return INVALID;
    };
    let holes = &stroke.extras.holes;
    if holes.is_empty() {
        return 0;
    }
    let points = stroke.hole_points();
    if out_holes.is_null()
        || out_points.is_null()
        || hole_capacity < holes.len()
        || point_capacity < points
    {
        return INVALID;
    }
    let mut written = 0usize;
    for (slot, hole) in holes.iter().enumerate() {
        unsafe {
            out_holes.add(slot).write(EpHole {
                radius: (f64::from(hole.radius) * stroke.scale) as f32,
                order: hole.order,
                point_count: hole.points.len() as u32,
            });
        }
        for &point in &hole.points {
            unsafe {
                out_points.add(written).write(Stroke::transformed(
                    point,
                    stroke.scale,
                    stroke.translation,
                ));
            }
            written += 1;
        }
    }
    holes.len() as i32
}

/// The holes of an object as an SVG mask, in the frame of its plain drawing
/// (inside the group of its turn): white where it shows, the passes of the
/// eraser in black. Its id is `gomme-` and the object's number.
pub(crate) fn write_mask_svg(result: &mut String, stroke: &Stroke, index: usize) -> Option<()> {
    use std::fmt::Write as _;
    let shape = Shape::of(stroke);
    let (low, high) = shape.bounds(1.0);
    let (x, y, w, h) = (low.x, low.y, high.x - low.x, high.y - low.y);
    writeln!(
        result,
        "<mask id=\"gomme-{}\" maskUnits=\"userSpaceOnUse\" x=\"{x}\" y=\"{y}\" width=\"{w}\" height=\"{h}\">",
        index + 1
    )
    .ok()?;
    writeln!(
        result,
        "<rect x=\"{x}\" y=\"{y}\" width=\"{w}\" height=\"{h}\" fill=\"#fff\"/>"
    )
    .ok()?;
    let shown = |p: EpPoint| Stroke::transformed(p, stroke.scale, stroke.translation);
    for hole in &stroke.extras.holes {
        let radius = f64::from(hole.radius) * stroke.scale;
        if hole.points.len() == 1 {
            let p = shown(hole.points[0]);
            writeln!(
                result,
                "<circle cx=\"{}\" cy=\"{}\" r=\"{}\" fill=\"#000\"/>",
                p.x, p.y, radius as f32
            )
            .ok()?;
            continue;
        }
        result.push_str("<path d=\"");
        for (rank, &point) in hole.points.iter().enumerate() {
            let p = shown(point);
            write!(
                result,
                "{}{} {}",
                if rank == 0 { "M" } else { " L" },
                p.x,
                p.y
            )
            .ok()?;
        }
        writeln!(
            result,
            "\" fill=\"none\" stroke=\"#000\" stroke-width=\"{}\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>",
            (2.0 * radius) as f32
        )
        .ok()?;
    }
    result.push_str("</mask>\n");
    Some(())
}

#[cfg(test)]
mod tests;
