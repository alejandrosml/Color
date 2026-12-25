// SPDX-License-Identifier: MIT
//! The patterns of the paint pot: what a look may say, the SVG export, and
//! version 8 of the project, written for them alone.
use super::*;
use crate::test_support::*;
use crate::*;

fn motif_look(gradient: u32) -> EpObjectLook {
    EpObjectLook {
        gradient,
        gradient_rgb: 0x0033_70d1,
        gradient_points: POINTS,
        ..PLAIN_LOOK
    }
}

fn filled(gradient: u32) -> Spec<'static> {
    static BOX: [EpPoint; 2] = [
        EpPoint { x: 100.0, y: 80.0 },
        EpPoint { x: 400.0, y: 300.0 },
    ];
    Spec {
        points: &BOX,
        kind: 3,
        fill: Some(0x00d6_e2f6),
        look: motif_look(gradient),
        ..Spec::default()
    }
}

#[test]
fn a_pattern_is_a_whole_tile_of_a_filled_shape() {
    let doc = Owned::new();
    for gradient in FIRST..FIRST + MOTIFS.len() as u32 {
        assert_eq!(doc.add(&filled(gradient)), 0);
    }
    let before = doc.v6(false);
    // No such pattern; no fill; points of its own; a colour that is none.
    assert_eq!(doc.add(&filled(FIRST + MOTIFS.len() as u32)), INVALID);
    assert_eq!(doc.add(&filled(u32::MAX)), INVALID);
    let unfilled = Spec {
        fill: None,
        ..filled(FIRST)
    };
    assert_eq!(doc.add(&unfilled), INVALID);
    for look in [
        EpObjectLook {
            gradient_points: [0.0, 0.0, 1.0, 0.5],
            ..motif_look(FIRST)
        },
        EpObjectLook {
            gradient_rgb: 0x0100_0000,
            ..motif_look(FIRST)
        },
    ] {
        assert_eq!(
            doc.add(&Spec {
                look,
                ..filled(FIRST)
            }),
            INVALID
        );
    }
    assert_eq!(doc.v6(false), before);
    let svg = doc.svg();
    for motif in MOTIFS {
        assert!(svg.contains(motif));
        // Only what every reader of these outlines knows.
        assert!(motif
            .chars()
            .all(|c| "MLCZ .0123456789".contains(c) && c != '\n'));
    }
    assert_eq!(svg.matches("<pattern ").count(), MOTIFS.len());
    assert!(svg.contains("x=\"100\" y=\"80\" width=\"40\" height=\"40\""));
}

#[test]
fn version_8_is_written_for_a_pattern_alone_with_holes_or_without() {
    let doc = Owned::new();
    assert_eq!(doc.add(&filled(4)), 0);
    for with_hole in [false, true] {
        if with_hole {
            let path = [
                EpPoint { x: 150.0, y: 200.0 },
                EpPoint { x: 260.0, y: 190.0 },
            ];
            let target = 0usize;
            assert_eq!(
                unsafe { holes::ep_rub(doc.0, path.as_ptr(), 2, 12.0, &target, 1, 0) },
                1
            );
            assert_eq!(unsafe { holes::ep_rub_end(doc.0) }, 0);
        }
        for compress in [true, false] {
            let bytes = doc.v6(compress);
            assert_eq!(&bytes[8..12], &[8, 0, 0, 0]);
            let back = Owned::from_project(&bytes);
            back.assert_accounting();
            assert_eq!(back.svg(), doc.svg());
            assert_eq!(back.v6(compress), bytes);
            // Called an older version, it is refused: Color 1.4 says that
            // the drawing is newer, and never shows it wrong.
            for older in [6, 7] {
                let mut other = bytes.clone();
                other[8] = older;
                let header = crc32(&other[..28]);
                other[28..32].copy_from_slice(&header.to_le_bytes());
                assert!(Owned::try_from_project(&resealed(other)).is_err());
            }
        }
    }
    // The pot takes the pattern away: the drawing has holes only.
    let style = EpObjectStyle {
        kind: 3,
        fill_enabled: 1,
        fill_rgb: 0x00ff_0000,
    };
    assert_eq!(
        unsafe { ep_set_object_paint(doc.0, 0, &style, &PLAIN_LOOK) },
        1
    );
    assert_eq!(doc.v6(true)[8], 7);
    assert_eq!(doc.undo(), 1);
    assert_eq!(doc.v6(true)[8], 8);
}

#[test]
fn version_8_without_a_pattern_is_refused() {
    let doc = Owned::new();
    assert_eq!(doc.add(&filled(5)), 0);
    let mut bytes = doc.v6(false);
    // In the record of the object, the pattern becomes a gradient.
    let look: Vec<u8> = [5u8, 0x33, 0x70, 0xd1].to_vec();
    let other: Vec<u8> = [5u8, 0xd1, 0x70, 0x33].to_vec();
    let at = bytes
        .windows(4)
        .position(|four| four == look.as_slice() || four == other.as_slice())
        .unwrap();
    bytes[at] = 1;
    let starts = {
        let mut starts = Vec::new();
        let mut at = 32;
        while at + 20 <= bytes.len() - 4 {
            let stored = u32::from_le_bytes(bytes[at + 4..at + 8].try_into().unwrap()) as usize;
            starts.push((at, stored));
            at += 20 + stored;
        }
        starts
    };
    let (header, stored) = starts
        .into_iter()
        .find(|&(start, stored)| (start + 20..start + 20 + stored).contains(&at))
        .unwrap();
    let crc = crc32(&bytes[header + 20..header + 20 + stored]);
    bytes[header + 16..header + 20].copy_from_slice(&crc.to_le_bytes());
    assert!(Owned::try_from_project(&resealed(bytes)).is_err());
}

/// The drawing of the file of version 8 kept in test-fixtures/project-v8:
/// each pattern of the pot, on a rectangle, an oval turned or a contour; a
/// stamp of Color 1.5, and one of the child's own, mirrored.
fn kept_with_what_is_new() -> Owned {
    let doc = Owned::new();
    let box_at = |x: f32, y: f32| [point(x, y), point(x + 200.0, y + 150.0)];
    for gradient in FIRST..FIRST + MOTIFS.len() as u32 {
        let index = (gradient - FIRST) as f32;
        let mut look = motif_look(gradient);
        if gradient % 2 == 0 {
            look.rotation = 0.5;
        }
        assert_eq!(
            doc.add(&Spec {
                points: &box_at(20.0 + 220.0 * (index % 5.0), 20.0),
                kind: if gradient % 2 == 0 { 3 } else { 2 },
                fill: Some(0x00ff_e08a),
                look,
                quant: 4,
                ..Spec::default()
            }),
            0
        );
    }
    let mut mirrored = PLAIN_LOOK;
    mirrored.mirror = 1;
    for (param, text, look) in [
        (100, "", PLAIN_LOOK),
        (
            u32::MAX,
            "#ffcd62,#293d4b,1.5,M 10 50 C 10 20 90 20 90 50 Q 90 90 50 90 Q 10 90 10 50 Z;\
             #293d4b,-,0,M 30 40 L 40 40 L 35 50 Z",
            mirrored,
        ),
    ] {
        assert_eq!(
            doc.add(&Spec {
                points: &box_at(if param == 100 { 100.0 } else { 500.0 }, 400.0),
                kind: 5,
                param,
                text,
                width: 1.0,
                look,
                quant: 4,
                ..Spec::default()
            }),
            0
        );
    }
    doc
}

#[test]
#[ignore = "writes test-fixtures/project-v8 again: only when the format changes on purpose"]
fn write_the_kept_file_of_version_8() {
    let folder = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("test-fixtures/project-v8");
    std::fs::create_dir_all(&folder).unwrap();
    std::fs::write(
        folder.join("motifs-et-tampons.edupaint"),
        kept_with_what_is_new().v6(false),
    )
    .unwrap();
}

/// Written by write_the_kept_file_of_version_8 when the format was made, as
/// those of the versions before.
#[test]
fn the_kept_file_of_version_8_reads_and_writes_the_same_bytes() {
    const KEPT: &[u8] = include_bytes!("../../test-fixtures/project-v8/motifs-et-tampons.edupaint");
    assert_eq!(&KEPT[8..10], &[8, 0]);
    assert_eq!(kept_with_what_is_new().v6(false), KEPT);
    let read = Owned::from_project(KEPT);
    read.assert_accounting();
    assert_eq!(read.v6(false), KEPT);
    assert_eq!(read.svg(), kept_with_what_is_new().svg());
    let compressed = read.v6(true);
    assert_eq!(Owned::from_project(&compressed).v6(false), KEPT);
}
