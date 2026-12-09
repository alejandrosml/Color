// SPDX-License-Identifier: MIT
//! The eraser of Color 1.3, which erases where it passes: one hole per pass
//! and object, kept in the object's units, one step for a whole gesture, the
//! objects erased all over taken away, version 7 written only when needed;
//! and, against a geometric oracle, holes that cover exactly what the
//! eraser went over.

use super::*;
use crate::test_support::*;

fn rub(doc: &Owned, path: &[EpPoint], radius: f32, targets: &[usize], merge: bool) -> i32 {
    unsafe {
        ep_rub(
            doc.0,
            path.as_ptr(),
            path.len(),
            radius,
            if targets.is_empty() {
                ptr::null()
            } else {
                targets.as_ptr()
            },
            targets.len(),
            u32::from(merge),
        )
    }
}

fn end(doc: &Owned) -> i32 {
    unsafe { ep_rub_end(doc.0) }
}

fn all(doc: &Owned) -> Vec<usize> {
    (0..doc.count()).collect()
}

/// The holes of an object as the C contract gives them.
fn holes_of(doc: &Owned, index: usize) -> Vec<(f32, u32, Vec<EpPoint>)> {
    let mut points = 0usize;
    let count = unsafe { ep_object_hole_count(doc.0, index, &mut points) };
    if count == 0 {
        return Vec::new();
    }
    let mut holes = vec![
        EpHole {
            radius: 0.0,
            order: 0,
            point_count: 0,
        };
        count
    ];
    let mut flat = vec![point(0.0, 0.0); points];
    let copied = unsafe {
        ep_copy_holes(
            doc.0,
            index,
            holes.as_mut_ptr(),
            holes.len(),
            flat.as_mut_ptr(),
            flat.len(),
        )
    };
    assert_eq!(copied, count as i32);
    let mut next = 0usize;
    holes
        .iter()
        .map(|hole| {
            let own = flat[next..next + hole.point_count as usize].to_vec();
            next += hole.point_count as usize;
            (hole.radius, hole.order, own)
        })
        .collect()
}

fn undo_count(doc: &Owned) -> usize {
    unsafe { ep_undo_count(doc.0) }
}

fn horizontal(doc: &Owned, y: f32, width: f32) {
    let points: Vec<EpPoint> = (0..=10).map(|i| point(i as f32 * 10.0, y)).collect();
    assert_eq!(
        unsafe { ep_add_stroke(doc.0, points.as_ptr(), points.len(), 0x0010_2030, width) },
        0
    );
}

#[test]
fn a_rub_across_a_trait_leaves_one_hole_and_one_step() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    let before = (doc.v6(true), doc.svg());
    let steps = undo_count(&doc);
    // Out of reach: nothing, and no step.
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 0.0), point(50.0, 30.0)],
            5.0,
            &[0],
            false
        ),
        0
    );
    assert_eq!(undo_count(&doc), steps);
    // In reach: a hole from where the eraser came within reach.
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 30.0), point(50.0, 48.0)],
            5.0,
            &[0],
            true
        ),
        1
    );
    // The next call goes on from the end of the last: the hole grows.
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 48.0), point(50.0, 100.0)],
            5.0,
            &[0],
            true
        ),
        1
    );
    assert_eq!(undo_count(&doc), steps + 1);
    let holes = holes_of(&doc, 0);
    assert_eq!(holes.len(), 1);
    assert_eq!(holes[0].0, 5.0);
    assert_eq!(holes[0].1, 1);
    assert_eq!(
        holes[0].2,
        vec![point(50.0, 30.0), point(50.0, 48.0), point(50.0, 100.0)]
    );
    // The points of the trait are all there.
    assert_eq!(doc.points(0).len(), 11);
    assert_eq!(end(&doc), 0);
    doc.assert_accounting();
    let after = (doc.v6(true), doc.svg());
    assert_eq!(doc.undo(), 1);
    assert_eq!((doc.v6(true), doc.svg()), before);
    assert!(holes_of(&doc, 0).is_empty());
    doc.assert_accounting();
    assert_eq!(doc.redo(), 1);
    assert_eq!((doc.v6(true), doc.svg()), after);
    doc.assert_accounting();
}

#[test]
fn leaving_and_coming_back_makes_a_second_hole_and_a_new_gesture_a_new_step() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 4.0);
    let steps = undo_count(&doc);
    assert_eq!(
        rub(
            &doc,
            &[point(20.0, 40.0), point(20.0, 60.0)],
            3.0,
            &[0],
            false
        ),
        1
    );
    // Away from the trait, then back elsewhere: a hole of its own.
    assert_eq!(
        rub(
            &doc,
            &[point(20.0, 60.0), point(40.0, 80.0)],
            3.0,
            &[0],
            true
        ),
        0
    );
    assert_eq!(
        rub(
            &doc,
            &[point(40.0, 80.0), point(60.0, 50.0)],
            3.0,
            &[0],
            true
        ),
        1
    );
    assert_eq!(holes_of(&doc, 0).len(), 2);
    assert_eq!(undo_count(&doc), steps + 1);
    assert_eq!(end(&doc), 0);
    // A new gesture: a new step, even if it starts where the last ended.
    assert_eq!(
        rub(
            &doc,
            &[point(60.0, 50.0), point(80.0, 50.0)],
            3.0,
            &[0],
            false
        ),
        1
    );
    assert_eq!(holes_of(&doc, 0).len(), 3);
    assert_eq!(undo_count(&doc), steps + 2);
    // Joining an ended rub makes a step of its own too.
    assert_eq!(end(&doc), 0);
    assert_eq!(
        rub(
            &doc,
            &[point(80.0, 50.0), point(90.0, 50.0)],
            3.0,
            &[0],
            true
        ),
        1
    );
    assert_eq!(holes_of(&doc, 0).len(), 4);
    assert_eq!(undo_count(&doc), steps + 3);
    doc.assert_accounting();
    for _ in 0..3 {
        assert_eq!(doc.undo(), 1);
        doc.assert_accounting();
    }
    assert!(holes_of(&doc, 0).is_empty());
}

#[test]
fn a_press_without_a_move_leaves_a_dot_in_a_filled_shape_a_text_and_a_stamp() {
    let doc = Owned::new();
    assert_eq!(
        doc.add(&Spec {
            points: &corners(100.0, 100.0, 300.0, 200.0),
            kind: 2,
            fill: Some(0x00ff_0000),
            ..Spec::default()
        }),
        0
    );
    assert_eq!(
        doc.text(corners(400.0, 100.0, 600.0, 160.0), 0, 40.0, "Allo"),
        0
    );
    assert_eq!(
        doc.stamp(corners(700.0, 100.0, 800.0, 200.0), 0, 0x0000_ff00),
        0
    );
    for (index, at) in [
        (0, point(200.0, 150.0)),
        (1, point(500.0, 130.0)),
        (2, point(750.0, 150.0)),
    ] {
        assert_eq!(
            rub(&doc, &[at], 12.0, &all(&doc), false),
            1,
            "object {index}"
        );
        assert_eq!(end(&doc), 0);
        let holes = holes_of(&doc, index);
        assert_eq!(holes, vec![(12.0, 3, vec![at])]);
    }
    doc.assert_accounting();
}

#[test]
fn the_eraser_reaches_only_the_objects_it_passes_over() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    horizontal(&doc, 300.0, 6.0);
    // A hollow rectangle: the eraser inside it, far from its sides, misses it.
    assert_eq!(doc.shape(2, corners(400.0, 400.0, 800.0, 700.0), 0, 4.0), 0);
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(50.0, 60.0)],
            4.0,
            &all(&doc),
            false
        ),
        1
    );
    assert_eq!(holes_of(&doc, 0).len(), 1);
    assert!(holes_of(&doc, 1).is_empty());
    assert_eq!(
        rub(
            &doc,
            &[point(600.0, 550.0), point(620.0, 560.0)],
            4.0,
            &all(&doc),
            false
        ),
        0
    );
    assert_eq!(
        rub(
            &doc,
            &[point(600.0, 390.0), point(600.0, 410.0)],
            4.0,
            &all(&doc),
            false
        ),
        1
    );
    assert_eq!(holes_of(&doc, 2).len(), 1);
    doc.assert_accounting();
}

#[test]
fn locked_hidden_and_unknown_objects_are_refused_whole() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    let before = doc.state();
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(50.0, 60.0)],
            4.0,
            &[0, 1],
            false
        ),
        INVALID
    );
    assert_eq!(unsafe { ep_set_layer_visible(doc.0, 0, 0) }, 1);
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(50.0, 60.0)],
            4.0,
            &[0],
            false
        ),
        INVALID
    );
    assert_eq!(unsafe { ep_set_layer_visible(doc.0, 0, 1) }, 1);
    assert_eq!(doc.undo(), 1);
    assert_eq!(doc.undo(), 1);
    assert_eq!(doc.redo(), 1);
    assert_eq!(doc.redo(), 1);
    assert_eq!(doc.state().0, before.0);
    for radius in [0.0, -1.0, f32::NAN, 4096.5] {
        assert_eq!(
            rub(&doc, &[point(50.0, 40.0)], radius, &[0], false),
            INVALID
        );
    }
    assert_eq!(
        rub(&doc, &[point(f32::INFINITY, 40.0)], 4.0, &[0], false),
        INVALID
    );
    assert_eq!(
        unsafe { ep_rub(doc.0, ptr::null(), 1, 4.0, ptr::null(), 0, 0) },
        INVALID
    );
    assert_eq!(unsafe { ep_rub_end(ptr::null_mut()) }, INVALID);
    doc.assert_accounting();
}

#[test]
fn what_the_rub_erases_all_over_leaves_in_the_same_step() {
    let doc = Owned::new();
    // A short trait and a long one: the big eraser covers the first only.
    assert_eq!(
        unsafe {
            ep_add_stroke(
                doc.0,
                [point(100.0, 100.0), point(110.0, 100.0)].as_ptr(),
                2,
                0,
                4.0,
            )
        },
        0
    );
    horizontal(&doc, 300.0, 4.0);
    let steps = undo_count(&doc);
    let before = doc.state();
    assert_eq!(
        rub(
            &doc,
            &[point(90.0, 100.0), point(120.0, 100.0)],
            20.0,
            &all(&doc),
            false
        ),
        1
    );
    assert_eq!(
        rub(
            &doc,
            &[point(120.0, 100.0), point(30.0, 300.0)],
            20.0,
            &all(&doc),
            true
        ),
        2
    );
    assert_eq!(doc.count(), 2);
    assert_eq!(end(&doc), 1);
    assert_eq!(doc.count(), 1);
    assert_eq!(holes_of(&doc, 0).len(), 1);
    assert_eq!(undo_count(&doc), steps + 1);
    doc.assert_accounting();
    // A second end has nothing to do.
    assert_eq!(end(&doc), 0);
    assert_eq!(doc.undo(), 1);
    assert_eq!(doc.state().0, before.0);
    assert_eq!(doc.count(), 2);
    doc.assert_accounting();
    assert_eq!(doc.redo(), 1);
    assert_eq!(doc.count(), 1);
    doc.assert_accounting();
}

#[test]
fn holes_follow_the_object_when_it_moves_grows_turns_and_mirrors() {
    let doc = Owned::new();
    assert_eq!(
        doc.add(&Spec {
            points: &corners(200.0, 200.0, 400.0, 300.0),
            kind: 2,
            fill: Some(0x00ff_00ff),
            quant: 255,
            ..Spec::default()
        }),
        0
    );
    let style = EpObjectStyle {
        kind: 2,
        fill_enabled: 1,
        fill_rgb: 0x00ff_00ff,
    };
    let mut look = PLAIN_LOOK;
    look.rotation = 0.5;
    look.mirror = 1;
    assert_eq!(unsafe { ep_set_object_paint(doc.0, 0, &style, &look) }, 1);
    assert_eq!(unsafe { ep_move_object(doc.0, 0, 30.0, -20.0) }, 1);
    assert_eq!(doc.scale(0, 1.5, 3.0), 1);
    let path = [point(300.0, 260.0), point(340.0, 300.0)];
    assert_eq!(rub(&doc, &path, 10.0, &[0], false), 1);
    let stroke = &doc.doc().strokes[0];
    let unturned = unturn(stroke);
    let holes = holes_of(&doc, 0);
    assert_eq!(holes.len(), 1);
    // Given where the sheet shows the object before its turn: the path,
    // turned back, and the radius in units of the sheet.
    assert!((holes[0].0 - 10.0).abs() < 1e-4);
    for (given, sheet) in holes[0].2.iter().zip(path) {
        let expected = unturned(at(sheet));
        assert!(
            (f64::from(given.x) - expected.x).abs() < 1e-3,
            "{given:?} {expected:?}"
        );
        assert!(
            (f64::from(given.y) - expected.y).abs() < 1e-3,
            "{given:?} {expected:?}"
        );
    }
    // Moved again, it takes its hole along.
    let moved_before = holes_of(&doc, 0)[0].2.clone();
    assert_eq!(unsafe { ep_move_object(doc.0, 0, 10.0, 10.0) }, 1);
    let moved = holes_of(&doc, 0);
    for (a, b) in moved[0].2.iter().zip(&moved_before) {
        assert!((a.x - b.x - 10.0).abs() < 1e-3 && (a.y - b.y - 10.0).abs() < 1e-3);
    }
    // Grown, the hole grows with it.
    assert_eq!(doc.scale(0, 2.0, 3.0), 1);
    assert!((holes_of(&doc, 0)[0].0 - 20.0).abs() < 1e-3);
    doc.assert_accounting();
}

#[test]
fn a_copy_keeps_its_holes_and_counts_them() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(50.0, 60.0)],
            4.0,
            &[0],
            false
        ),
        1
    );
    assert_eq!(end(&doc), 0);
    assert_eq!(unsafe { ep_duplicate_object(doc.0, 0, 20.0, 20.0) }, 1);
    assert_eq!(holes_of(&doc, 1).len(), 1);
    doc.assert_accounting();
    assert_eq!(doc.undo(), 1);
    doc.assert_accounting();
}

#[test]
fn version_7_only_with_holes_and_holes_come_back_as_they_were() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    assert_eq!(doc.v6(true)[8], 6);
    let mut look = PLAIN_LOOK;
    look.rotation = -1.0;
    let style = EpObjectStyle {
        kind: 0,
        fill_enabled: 0,
        fill_rgb: 0,
    };
    assert_eq!(unsafe { ep_set_object_paint(doc.0, 0, &style, &look) }, 1);
    assert_eq!(unsafe { ep_move_object(doc.0, 0, 100.0, 200.0) }, 1);
    assert_eq!(
        rub(
            &doc,
            &[point(150.0, 220.0), point(160.0, 300.0)],
            6.0,
            &[0],
            false
        ),
        1
    );
    assert_eq!(
        rub(
            &doc,
            &[point(160.0, 300.0), point(100.0, 260.0)],
            6.0,
            &[0],
            true
        ),
        1
    );
    assert_eq!(end(&doc), 0);
    for compress in [true, false] {
        let bytes = doc.v6(compress);
        assert_eq!(&bytes[8..12], &[7, 0, 0, 0]);
        let back = Owned::from_project(&bytes);
        back.assert_accounting();
        assert_eq!(back.svg(), doc.svg());
        let (a, b) = (holes_of(&doc, 0), holes_of(&back, 0));
        assert_eq!(a.len(), b.len());
        for (x, y) in a.iter().zip(&b) {
            assert_eq!(x.0, y.0);
            assert_eq!(x.1, y.1);
            assert_eq!(x.2, y.2);
        }
        // Written again, the same bytes.
        assert_eq!(back.v6(compress), bytes);
        // Color 1.2 read version 6 alone: the older reader refuses it, and
        // the interface, seeing 7 announced, says the drawing is newer.
        assert_eq!(validate_project(&bytes).err(), Some(INVALID));
        // Called version 6, it is refused: the flag of holes is unknown there.
        let mut six = bytes.clone();
        six[8] = 6;
        let header = crc32(&six[..28]);
        six[28..32].copy_from_slice(&header.to_le_bytes());
        assert!(Owned::try_from_project(&resealed(six)).is_err());
    }
    // Undone, the drawing has no hole: version 6 again.
    assert_eq!(doc.undo(), 1);
    assert_eq!(doc.v6(true)[8], 6);
}

/// The blocks of an uncompressed project: (offset of the header, length of
/// the payload).
fn blocks(bytes: &[u8]) -> Vec<(usize, usize)> {
    let mut found = Vec::new();
    let mut at = 32;
    while at + 20 <= bytes.len() - 4 {
        let stored = u32::from_le_bytes(bytes[at + 4..at + 8].try_into().unwrap()) as usize;
        found.push((at, stored));
        at += 20 + stored;
    }
    found
}

/// After a change in a block's payload: its CRC and the file's again.
fn reseal_block(bytes: &mut [u8], header: usize, stored: usize) {
    let crc = crc32(&bytes[header + 20..header + 20 + stored]);
    bytes[header + 16..header + 20].copy_from_slice(&crc.to_le_bytes());
    let end = bytes.len() - 4;
    let whole = crc32(&bytes[..end]);
    bytes[end..].copy_from_slice(&whole.to_le_bytes());
}

struct Draw(u64);

impl Draw {
    fn next(&mut self) -> u64 {
        // xorshift64*: enough for tests that must give the same draws.
        self.0 ^= self.0 >> 12;
        self.0 ^= self.0 << 25;
        self.0 ^= self.0 >> 27;
        self.0.wrapping_mul(0x2545_f491_4f6c_dd1d)
    }
    fn unit(&mut self) -> f64 {
        (self.next() >> 11) as f64 / (1u64 << 53) as f64
    }
    fn between(&mut self, low: f64, high: f64) -> f64 {
        low + (high - low) * self.unit()
    }
    fn below(&mut self, count: u64) -> u64 {
        self.next() % count
    }
}

#[test]
fn damaged_files_of_version_7_are_refused_without_harm() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    assert_eq!(doc.shape(3, corners(300.0, 300.0, 500.0, 400.0), 0, 3.0), 0);
    let targets = all(&doc);
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(60.0, 60.0), point(400.0, 350.0)],
            9.0,
            &targets,
            false
        ),
        2
    );
    let bytes = doc.v6(false);
    let objects: Vec<(usize, usize)> = blocks(&bytes)
        .into_iter()
        .filter(|&(header, _)| &bytes[header..header + 4] == b"OBJS")
        .collect();
    assert_eq!(objects.len(), 1);
    let (header, stored) = objects[0];
    let mut draw = Draw(0x00c0_10e7);
    let mut refused = 0;
    for round in 0..3000 {
        let mut damaged = bytes.clone();
        // Inside the objects, with their checks made again: the reader of
        // the records and of their holes sees the damage itself.
        for _ in 0..1 + draw.below(3) {
            let offset = header + 20 + draw.below(stored as u64) as usize;
            damaged[offset] = match draw.below(3) {
                0 => damaged[offset] ^ (1 << draw.below(8)),
                1 => 0xff,
                _ => draw.next() as u8,
            };
        }
        reseal_block(&mut damaged, header, stored);
        if round % 7 == 0 {
            let keep = draw.below(damaged.len() as u64) as usize;
            damaged.truncate(keep);
        }
        match Owned::try_from_project(&damaged) {
            Ok(back) => back.assert_accounting(),
            Err(_) => refused += 1,
        }
        // Read as damaged, never more than it holds.
        let mut status = 99;
        let mut lost = 0u32;
        let pointer = unsafe {
            ep_document_from_damaged_project(
                damaged.as_ptr(),
                damaged.len(),
                &mut lost,
                &mut status,
            )
        };
        if !pointer.is_null() {
            let back = Owned(pointer);
            back.assert_accounting();
        }
    }
    assert!(refused > 1000, "{refused}");
}

#[test]
fn the_svg_masks_the_holes_in_the_frame_of_the_turned_object() {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    assert_eq!(
        doc.add(&Spec {
            points: &corners(100.0, 100.0, 300.0, 200.0),
            kind: 3,
            fill: Some(0x00ff_0000),
            ..Spec::default()
        }),
        0
    );
    assert_eq!(
        rub(
            &doc,
            &[point(50.0, 40.0), point(200.0, 150.0)],
            9.0,
            &all(&doc),
            false
        ),
        2
    );
    assert_eq!(rub(&doc, &[point(250.0, 150.0)], 9.0, &all(&doc), false), 1);
    let svg = doc.svg();
    assert!(svg.contains("<mask id=\"gomme-1\""), "{svg}");
    assert!(svg.contains("<g mask=\"url(#gomme-1)\">"));
    assert!(svg.contains("<g mask=\"url(#gomme-2)\">"));
    assert!(svg.contains("<circle cx=\"250\" cy=\"150\" r=\"9\" fill=\"#000\"/>"));
    assert!(svg.contains("stroke-width=\"18\" stroke-linecap=\"round\""));
    // What reads SVG files reads this one, masks and all.
    #[cfg(feature = "svg")]
    assert!(usvg::Tree::from_str(&svg, &usvg::Options::default()).is_ok());
}

/// Whether the holes of the object at `index` take away the point `q` of
/// the sheet: the oracle's reading of what the core keeps.
fn erased(doc: &Owned, index: usize, q: P) -> bool {
    let stroke = &doc.doc().strokes[index];
    let unturned = unturn(stroke);
    let local = unturned(q);
    holes_of(doc, index).iter().any(|(radius, _, points)| {
        let radius = f64::from(*radius);
        if points.len() == 1 {
            return (local.x - f64::from(points[0].x)).hypot(local.y - f64::from(points[0].y))
                <= radius;
        }
        points
            .windows(2)
            .any(|pair| distance_to_segment(local, at(pair[0]), at(pair[1])) <= radius)
    })
}

fn distance_to_path(q: P, path: &[EpPoint]) -> f64 {
    if path.len() == 1 {
        return (q.x - f64::from(path[0].x)).hypot(q.y - f64::from(path[0].y));
    }
    path.windows(2)
        .map(|pair| distance_to_segment(q, at(pair[0]), at(pair[1])))
        .fold(f64::INFINITY, f64::min)
}

/// Whether the object paints the point `q` of the sheet, as the oracle knows
/// it for the kinds it draws: a round trait, a filled rectangle or ellipse.
fn painted(doc: &Owned, index: usize, q: P) -> bool {
    let stroke = &doc.doc().strokes[index];
    let local = unturn(stroke)(q);
    let shown: Vec<P> = (0..stroke.points.len())
        .map(|i| at(stroke.point_at(i)))
        .collect();
    match stroke.style.kind {
        0 => {
            let half = f64::from(stroke.width) / 2.0;
            shown
                .windows(2)
                .any(|pair| distance_to_segment(local, pair[0], pair[1]) <= half)
        }
        2 | 3 => {
            let (low, high) = (
                P {
                    x: shown[0].x.min(shown[1].x),
                    y: shown[0].y.min(shown[1].y),
                },
                P {
                    x: shown[0].x.max(shown[1].x),
                    y: shown[0].y.max(shown[1].y),
                },
            );
            if stroke.style.kind == 2 {
                local.x >= low.x && local.x <= high.x && local.y >= low.y && local.y <= high.y
            } else {
                let (cx, cy) = ((low.x + high.x) / 2.0, (low.y + high.y) / 2.0);
                let (rx, ry) = ((high.x - low.x) / 2.0, (high.y - low.y) / 2.0);
                let (u, v) = ((local.x - cx) / rx, (local.y - cy) / ry);
                u * u + v * v <= 1.0
            }
        }
        _ => unreachable!(),
    }
}

/// Property against the oracle: for random objects, turned, mirrored, moved
/// and grown at random, and random rubs of random sizes, every painted point
/// the eraser went over is taken away, and nothing beyond its reach is.
#[test]
fn holes_take_away_exactly_what_the_eraser_went_over() {
    let mut draw = Draw(0x0001_3e57);
    for round in 0..40 {
        let doc = Owned::sized(800, 600);
        let kind = [0u32, 2, 3][round % 3];
        let (x0, y0) = (
            draw.between(150.0, 350.0) as f32,
            draw.between(150.0, 250.0) as f32,
        );
        let (x1, y1) = (
            x0 + draw.between(60.0, 250.0) as f32,
            y0 + draw.between(40.0, 200.0) as f32,
        );
        if kind == 0 {
            let points: Vec<EpPoint> = (0..12)
                .map(|i| {
                    let t = i as f32 / 11.0;
                    point(x0 + (x1 - x0) * t, y0 + (y1 - y0) * (t * 3.0).sin().abs())
                })
                .collect();
            assert_eq!(
                doc.add(&Spec {
                    points: &points,
                    width: draw.between(2.0, 40.0) as f32,
                    quant: 255,
                    ..Spec::default()
                }),
                0
            );
        } else {
            assert_eq!(
                doc.add(&Spec {
                    points: &corners(x0, y0, x1, y1),
                    kind,
                    fill: Some(0x00ab_cdef),
                    quant: 255,
                    ..Spec::default()
                }),
                0
            );
        }
        let style = doc.doc().strokes[0].style;
        let mut look = PLAIN_LOOK;
        look.rotation = draw.between(-3.0, 3.0) as f32;
        look.mirror = draw.below(4) as u32;
        assert_eq!(unsafe { ep_set_object_paint(doc.0, 0, &style, &look) }, 1);
        assert_eq!(doc.scale(0, draw.between(0.7, 1.4) as f32, 3.0), 1);
        assert_eq!(
            unsafe {
                ep_move_object(
                    doc.0,
                    0,
                    draw.between(-40.0, 40.0) as f32,
                    draw.between(-40.0, 40.0) as f32,
                )
            },
            1
        );
        // A rub: a random walk across the sheet, in calls of a few points,
        // some leaving the sheet.
        let radius = draw.between(2.0, 30.0) as f32;
        let mut walk = vec![point(
            draw.between(-50.0, 850.0) as f32,
            draw.between(-50.0, 650.0) as f32,
        )];
        for _ in 0..30 {
            let last = *walk.last().unwrap();
            walk.push(point(
                last.x + draw.between(-90.0, 90.0) as f32,
                last.y + draw.between(-90.0, 90.0) as f32,
            ));
        }
        let mut from = 0;
        let mut first = true;
        while from + 1 < walk.len() {
            let to = (from + 1 + draw.below(3) as usize).min(walk.len() - 1);
            let status = rub(&doc, &walk[from..=to], radius, &[0], !first);
            assert!(status >= 0, "round {round}");
            first &= status == 0;
            from = to;
        }
        doc.assert_accounting();
        let slack = 1e-3;
        for _ in 0..1500 {
            let q = P {
                x: draw.between(0.0, 800.0),
                y: draw.between(0.0, 600.0),
            };
            let distance = distance_to_path(q, &walk);
            if distance <= f64::from(radius) - slack && painted(&doc, 0, q) {
                assert!(
                    erased(&doc, 0, q),
                    "round {round}: {q:?} painted and under the eraser"
                );
            }
            if distance >= f64::from(radius) + slack {
                assert!(
                    !erased(&doc, 0, q),
                    "round {round}: {q:?} beyond the eraser"
                );
            }
        }
        // At the end, the object leaves only if nothing of it is left.
        let gone = end(&doc);
        assert!(gone == 0 || gone == 1);
        if gone == 1 {
            assert_eq!(doc.count(), 0);
        }
        doc.assert_accounting();
    }
}

/// Property: an object taken away at the end of a rub showed nothing more:
/// every point it painted was within the eraser's reach.
#[test]
fn only_what_is_erased_all_over_is_taken_away() {
    let mut draw = Draw(0x0005_ca1e);
    let mut taken = 0;
    for round in 0..60 {
        let doc = Owned::sized(400, 300);
        let (x0, y0) = (
            draw.between(100.0, 200.0) as f32,
            draw.between(100.0, 150.0) as f32,
        );
        let size = draw.between(5.0, 40.0) as f32;
        let kind = [0u32, 2, 3][round % 3];
        if kind == 0 {
            assert_eq!(
                doc.add(&Spec {
                    points: &[point(x0, y0), point(x0 + size, y0 + size / 3.0)],
                    width: draw.between(2.0, 12.0) as f32,
                    quant: 255,
                    ..Spec::default()
                }),
                0
            );
        } else {
            assert_eq!(
                doc.add(&Spec {
                    points: &corners(x0, y0, x0 + size, y0 + size * 0.7),
                    kind,
                    fill: Some(0x0012_3456),
                    quant: 255,
                    ..Spec::default()
                }),
                0
            );
        }
        // Back and forth over it, with a radius about its size, over all of
        // it or a part only.
        let radius = draw.between(f64::from(size) * 0.2, f64::from(size) * 1.2) as f32;
        let cover = draw.between(0.2, 1.0) as f32;
        let mut walk = Vec::new();
        for i in 0..8 {
            walk.push(point(
                x0 + if i % 2 == 0 { -radius } else { size + radius },
                y0 + (i as f32 / 7.0) * size * 0.8 * cover + draw.between(-2.0, 2.0) as f32,
            ));
        }
        let mut first = true;
        for pair in walk.windows(2) {
            let status = rub(&doc, pair, radius, &[0], !first);
            first &= status == 0;
        }
        let kept: Vec<P> = {
            let stroke = &doc.doc().strokes[0];
            let shape = Shape::of(stroke);
            let (low, high) = shape.bounds(0.0);
            let mut samples = Vec::new();
            let step = 0.25;
            let mut y = low.y;
            while y <= high.y {
                let mut x = low.x;
                while x <= high.x {
                    let q = P { x, y };
                    if painted(&doc, 0, q) {
                        samples.push(q);
                    }
                    x += step;
                }
                y += step;
            }
            samples
        };
        if end(&doc) == 1 {
            taken += 1;
            for q in kept {
                assert!(
                    distance_to_path(q, &walk) <= f64::from(radius) + 1e-6,
                    "round {round}: {q:?} still painted"
                );
            }
        }
        doc.assert_accounting();
    }
    // The test means something: some were taken, some kept.
    assert!(taken > 5 && taken < 55, "{taken}");
}

/// The drawing of the file of version 7 kept in test-fixtures/project-v7: a
/// trait turned and moved, a filled ellipse and a text, rubbed across, one
/// of them in two gestures, and a press.
fn kept_with_holes() -> Owned {
    let doc = Owned::new();
    horizontal(&doc, 50.0, 6.0);
    let mut look = PLAIN_LOOK;
    look.rotation = 0.75;
    let style = EpObjectStyle {
        kind: 0,
        fill_enabled: 0,
        fill_rgb: 0,
    };
    assert_eq!(unsafe { ep_set_object_paint(doc.0, 0, &style, &look) }, 1);
    assert_eq!(unsafe { ep_move_object(doc.0, 0, 200.0, 150.0) }, 1);
    assert_eq!(
        doc.add(&Spec {
            points: &corners(500.0, 300.0, 800.0, 500.0),
            kind: 3,
            fill: Some(0x00ff_8800),
            ..Spec::default()
        }),
        0
    );
    assert_eq!(
        doc.text(
            corners(100.0, 600.0, 400.0, 680.0),
            0x0000_4488,
            48.0,
            "Gomme"
        ),
        0
    );
    let all = all(&doc);
    assert_eq!(
        rub(
            &doc,
            &[point(240.0, 120.0), point(300.0, 260.0)],
            9.0,
            &all,
            false
        ),
        1
    );
    assert_eq!(
        rub(
            &doc,
            &[point(300.0, 260.0), point(650.0, 420.0)],
            9.0,
            &all,
            true
        ),
        1
    );
    assert_eq!(end(&doc), 0);
    assert_eq!(
        rub(
            &doc,
            &[point(-30.0, 640.0), point(450.0, 650.0)],
            15.5,
            &all,
            false
        ),
        1
    );
    assert_eq!(end(&doc), 0);
    assert_eq!(rub(&doc, &[point(700.0, 400.0)], 30.0, &all, false), 1);
    assert_eq!(end(&doc), 0);
    doc
}

#[test]
#[ignore = "writes test-fixtures/project-v7 again: only when the format changes on purpose"]
fn write_the_kept_file_of_version_7() {
    let folder = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("test-fixtures/project-v7");
    std::fs::create_dir_all(&folder).unwrap();
    std::fs::write(folder.join("gomme.edupaint"), kept_with_holes().v6(false)).unwrap();
}

/// Written by write_the_kept_file_of_version_7 when the format was made: a
/// change of the reader or of the writer that would change what Color 1.3
/// wrote shows here. It seeds the fuzzer too.
#[test]
fn the_kept_file_of_version_7_reads_and_writes_the_same_bytes() {
    const KEPT: &[u8] = include_bytes!("../../test-fixtures/project-v7/gomme.edupaint");
    assert_eq!(&KEPT[8..10], &[7, 0]);
    assert_eq!(kept_with_holes().v6(false), KEPT);
    let read = Owned::from_project(KEPT);
    read.assert_accounting();
    assert_eq!(read.v6(false), KEPT);
    assert_eq!(read.svg(), kept_with_holes().svg());
    // Compressed, the same drawing.
    let compressed = read.v6(true);
    assert_eq!(Owned::from_project(&compressed).v6(false), KEPT);
}
