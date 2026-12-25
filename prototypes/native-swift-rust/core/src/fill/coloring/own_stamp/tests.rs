//! Pictures made by hand, and the stamp each becomes, painted again on a
//! grid of pixels to be compared with it.
use super::*;

const SIDE: usize = 240;

fn picture(colour: impl Fn(f32, f32) -> Option<u32>) -> Vec<u8> {
    (0..SIDE * SIDE)
        .flat_map(|i| {
            let (x, y) = ((i % SIDE) as f32 + 0.5, (i / SIDE) as f32 + 0.5);
            match colour(x, y) {
                Some(c) => [(c >> 16) as u8, (c >> 8) as u8, c as u8, 255],
                None => [0; 4],
            }
        })
        .collect()
}

/// The colour of a point of the grid: the last layer whose path holds it,
/// by the number of times its flattened outline turns around it.
fn painted(text: &str, x: f32, y: f32) -> Option<u32> {
    let mut found = None;
    for layer in text.split(';') {
        let parts: Vec<&str> = layer.splitn(4, ',').collect();
        let mut turns = 0i32;
        let mut line = |a: (f32, f32), b: (f32, f32)| {
            if (a.1 <= y) != (b.1 <= y) {
                let cross = a.0 + (y - a.1) / (b.1 - a.1) * (b.0 - a.0);
                if cross > x {
                    turns += if b.1 > a.1 { 1 } else { -1 };
                }
            }
        };
        let mut tokens = parts[3].split(' ');
        let (mut at, mut start) = ((0.0, 0.0), (0.0, 0.0));
        while let Some(command) = tokens.next() {
            let mut point = || -> (f32, f32) {
                (
                    tokens.next().unwrap().parse().unwrap(),
                    tokens.next().unwrap().parse().unwrap(),
                )
            };
            match command {
                "M" => {
                    at = point();
                    start = at;
                }
                "L" => {
                    let to = point();
                    line(at, to);
                    at = to;
                }
                "Q" => {
                    let (by, to) = (point(), point());
                    let from = at;
                    for step in 1..=8 {
                        let t = step as f32 / 8.0;
                        let u = 1.0 - t;
                        let next = (
                            u * u * from.0 + 2.0 * u * t * by.0 + t * t * to.0,
                            u * u * from.1 + 2.0 * u * t * by.1 + t * t * to.1,
                        );
                        line(at, next);
                        at = next;
                    }
                }
                "Z" => {
                    line(at, start);
                    at = start;
                }
                _ => unreachable!(),
            }
        }
        if turns != 0 {
            found = Some(u32::from_str_radix(&parts[0][1..], 16).unwrap());
        }
    }
    found
}

fn made(pixels: &[u8]) -> Option<String> {
    let mut status = 9;
    let text =
        unsafe { ep_stamp_from_picture(pixels.as_ptr(), SIDE as u32, SIDE as u32, &mut status) };
    if text.is_null() {
        assert_eq!(status, 1);
        return None;
    }
    assert_eq!(status, 0);
    let owned = unsafe { std::ffi::CStr::from_ptr(text) }
        .to_str()
        .unwrap()
        .to_owned();
    unsafe { ep_string_free(text) };
    assert!(valid_drawing(owned.as_bytes()));
    Some(owned)
}

/// A face: a disc, two eyes in it, a hole through it, a square under it.
fn face(x: f32, y: f32) -> Option<u32> {
    let disc = |cx: f32, cy: f32, r: f32| (x - cx).hypot(y - cy) <= r;
    if disc(120.0, 150.0, 14.0) {
        None
    } else if disc(90.0, 95.0, 9.0) || disc(150.0, 95.0, 9.0) {
        Some(0x2f3d4a)
    } else if disc(120.0, 110.0, 80.0) {
        Some(0xeebf4e)
    } else if (60.0..180.0).contains(&x) && (170.0..220.0).contains(&y) {
        Some(0x3370d1)
    } else {
        None
    }
}

#[test]
fn a_drawing_becomes_a_stamp_that_looks_like_it() {
    let text = made(&picture(face)).unwrap();
    assert_eq!(text.split(';').count(), 3, "{text}");
    assert!(text.starts_with("#eebf4e,#eebf4e,0.5,M "));
    // What is drawn is 160 pixels wide and 190 high: the height fills the
    // grid, but for its margin.
    let scale = 96.0 / 190.0;
    let mut wrong = 0;
    for i in 0..SIDE * SIDE {
        let (x, y) = ((i % SIDE) as f32 + 0.5, (i / SIDE) as f32 + 0.5);
        let seen = painted(
            &text,
            50.0 + (x - 120.0) * scale,
            50.0 + (y - 125.0) * scale,
        );
        wrong += u32::from(seen != face(x, y));
    }
    // Under one pixel of the outlines, which are some 1 300 pixels long.
    assert!(wrong < 700, "{wrong} pixels differ");
}

#[test]
fn nothing_drawn_is_no_stamp_and_a_wrong_request_is_refused() {
    assert_eq!(made(&vec![0; SIDE * SIDE * 4]), None);
    // White on nothing is a drawing.
    let white = picture(|x, y| ((x - 100.0).hypot(y - 100.0) < 40.0).then_some(0xffffff));
    assert!(made(&white).unwrap().starts_with("#ffffff,"));
    let mut status = 0;
    unsafe {
        assert!(ep_stamp_from_picture(ptr::null(), 20, 20, &mut status).is_null());
        assert_eq!(status, INVALID);
        assert!(ep_stamp_from_picture(white.as_ptr(), 7, 20, &mut status).is_null());
        assert!(ep_stamp_from_picture(white.as_ptr(), 20, 2049, ptr::null_mut()).is_null());
    }
}

/// A picture of confetti, then one of noise: simpler, never longer than a
/// stamp may be.
#[test]
fn a_very_busy_drawing_is_made_simpler() {
    let confetti = picture(|x, y| {
        let (cell_x, cell_y) = ((x / 12.0).floor(), (y / 12.0).floor());
        let colours = [0xe83d48, 0x4db266, 0x3370d1, 0xeebf4e, 0x9385bc];
        let inside = (x - cell_x * 12.0 - 6.0).hypot(y - cell_y * 12.0 - 6.0) < 4.5;
        inside.then_some(colours[(cell_x as usize * 7 + cell_y as usize * 3) % 5])
    });
    let text = made(&confetti).unwrap();
    assert_eq!(text.split(';').count(), 5);
    assert!(text.len() <= MAX_DRAWING_BYTES);
    // As many of the four hundred dots as a stamp has room for.
    assert!(
        text.matches('M').count() > 100,
        "{}",
        text.matches('M').count()
    );
    let mut seed = 3u32;
    let noise: Vec<u8> = (0..SIDE * SIDE)
        .flat_map(|_| {
            seed = seed.wrapping_mul(1_103_515_245).wrapping_add(12345);
            [
                (seed >> 16) as u8,
                (seed >> 20) as u8,
                (seed >> 24) as u8,
                255,
            ]
        })
        .collect();
    let mut status = 0;
    let text =
        unsafe { ep_stamp_from_picture(noise.as_ptr(), SIDE as u32, SIDE as u32, &mut status) };
    // One region without form, or too much of everything: either is an
    // answer, and nothing is lost by it.
    assert_eq!(text.is_null(), status != 0);
    unsafe { ep_string_free(text) };
}

/// Posed, saved, read again, drawn in an SVG: the stamp goes with the
/// drawing, whatever the catalogue of the device that opens it.
#[test]
fn a_stamp_of_ones_own_goes_with_its_drawing() {
    let text = made(&picture(face)).unwrap();
    let mut doc = EpDocument::blank(1200, 800);
    let corners = [
        EpPoint { x: 100.0, y: 100.0 },
        EpPoint { x: 300.0, y: 300.0 },
    ];
    let object = |text: &str, param: u32| EpNewObject {
        points: corners.as_ptr(),
        count: 2,
        style: EpObjectStyle {
            kind: KIND_STAMP,
            fill_enabled: 0,
            fill_rgb: 0,
        },
        rgb: 0x3370d1,
        width: 1.0,
        param,
        text: text.as_ptr(),
        text_length: text.len(),
        look: PLAIN_LOOK,
        pressures: ptr::null(),
        rings: ptr::null(),
        ring_count: 0,
        quant: 4,
        placement: 0,
        above: 0,
    };
    unsafe {
        for _ in 0..10 {
            assert_eq!(ep_add_object(&mut doc, &object(&text, OWN_STAMP)), 0);
        }
        // Without its drawing, with one it may not have, or under the number
        // of another stamp.
        assert_eq!(ep_add_object(&mut doc, &object("", OWN_STAMP)), INVALID);
        assert_eq!(ep_add_object(&mut doc, &object(&text, 3)), INVALID);
        for wrong in [
            "#ff0000,-,0,M 1 1 L 2 2 Z;",
            "#ff0000,-,0,L 1 1 L 2 2",
            "#ff0000,-,0,M 1 1",
            "#ff0000,-,0,M 1 1 L 2",
            "#ff0000,-,0,M 1 1 L 2 1e3",
            "#ff0000,-,0,M 1 1 L 2 inf",
            "#ff0000,-,0,M 1 1 L 2 900",
            "#ff0000,-,99,M 1 1 L 2 2",
            "-,-,0,M 1 1 L 2 2",
            "red,-,0,M 1 1 L 2 2",
            "#ff0000,-,0,M 1 1 L 2 2\"/><script/>",
        ] {
            assert_eq!(
                ep_add_object(&mut doc, &object(wrong, OWN_STAMP)),
                INVALID,
                "{wrong}"
            );
        }
        assert_eq!(
            ep_add_stamp(&mut doc, corners.as_ptr(), OWN_STAMP, 0),
            INVALID
        );
        assert_eq!(doc.strokes.len(), 10);
        // Ten times the same stamp weighs hardly more than once.
        let mut bytes = vec![0u8; crate::project_v6::bound(&doc)];
        let mut size = 0;
        assert_eq!(
            ep_write_project(&doc, bytes.as_mut_ptr(), bytes.len(), 1, &mut size),
            0
        );
        assert!(size > 0);
        #[cfg(feature = "deflate")]
        assert!(size < text.len() + 1500, "{size} for {}", text.len());
        bytes.truncate(size);
        assert_eq!(u16::from_le_bytes([bytes[8], bytes[9]]), 8);
        let read = ep_document_from_project(bytes.as_ptr(), bytes.len(), ptr::null_mut());
        assert!(!read.is_null());
        assert!((*read).strokes.iter().all(|s| s.text == text.as_bytes()));
        let svg = ep_export_svg(read);
        let written = std::ffi::CStr::from_ptr(svg).to_str().unwrap();
        let path = text.split(',').nth(3).unwrap().split(';').next().unwrap();
        assert_eq!(written.matches(path).count(), 10);
        ep_string_free(svg);
        ep_document_free(read);
        // Taken back, and posed again.
        assert_eq!(ep_undo(&mut doc), 1);
        assert_eq!(doc.active_text_bytes, 9 * text.len());
        assert_eq!(ep_redo(&mut doc), 1);
        assert_eq!(doc.active_text_bytes, 10 * text.len());
    }
}
