// SPDX-License-Identifier: MIT
//! Papers that help (Color 1.5): squares, the lines of an exercise book, dots
//! and staves, printed on the sheet. A pattern is a locked layer under the
//! child's (see layers.rs): the eraser, the arrow and « Annuler » leave it
//! where it is; it is seen, exported and printed with the drawing. Each colour
//! and direction of a pattern is one closed contour of many rings: a sheet of
//! squares is two objects, not fifty.
use super::super::layers::Layer;
use super::*;

/// The layer of a pattern: an identifier that neither the zones (1) nor the
/// lines (2) of a colouring page have.
const PATTERN_LAYER: u8 = 3;
/// The largest side of a sheet with a pattern: what « Nouveau » offers is
/// half of it, and every pattern holds in the rings of an object.
const MAX_SIDE: u32 = 2400;

/// The rings of one contour, and its colour.
struct Print {
    rgb: u32,
    rings: Vec<Vec<EpPoint>>,
}

fn bar(x0: f32, y0: f32, x1: f32, y1: f32) -> Vec<EpPoint> {
    [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        .into_iter()
        .map(|(x, y)| EpPoint { x, y })
        .collect()
}

/// Lines across the sheet, `thick` units thick, at the heights `at`.
fn across(width: f32, thick: f32, at: impl Iterator<Item = f32>) -> Vec<Vec<EpPoint>> {
    at.map(|y| bar(0.0, y - thick / 2.0, width, y + thick / 2.0))
        .collect()
}

/// Lines down the sheet, as `across`.
fn down(height: f32, thick: f32, at: impl Iterator<Item = f32>) -> Vec<Vec<EpPoint>> {
    at.map(|x| bar(x - thick / 2.0, 0.0, x + thick / 2.0, height))
        .collect()
}

/// `step`, 2 × `step`… short of the edge at `end`, without those that `kept`
/// refuses by their number.
fn every(step: f32, end: f32, kept: impl Fn(u32) -> bool) -> impl Iterator<Item = f32> {
    (1..)
        .map(move |n| (n, n as f32 * step))
        .take_while(move |&(_, at)| at < end - step / 4.0)
        .filter(move |&(n, _)| kept(n))
        .map(|(_, at)| at)
}

fn prints(pattern: u32, w: f32, h: f32) -> Option<Vec<Print>> {
    let print = |rgb, rings| Print { rgb, rings };
    Some(match pattern {
        // Nothing but the colour of the sheet.
        0 => Vec::new(),
        // Squares of forty units, as those of a page of sums.
        1 => vec![
            print(0x00c3_d9ea, across(w, 1.5, every(40.0, h, |_| true))),
            print(0x00c3_d9ea, down(h, 1.5, every(40.0, w, |_| true))),
        ],
        // The « Seyès » of French schools: a strong line every four, a line
        // down as far apart, and a margin.
        2 => vec![
            print(0x00d3_e2ef, across(w, 1.2, every(16.0, h, |n| n % 4 != 0))),
            print(0x00a9_a4d6, down(h, 1.4, every(64.0, w, |n| n != 2))),
            print(0x008f_93cc, across(w, 2.0, every(64.0, h, |_| true))),
            print(0x00e5_8a93, down(h, 2.6, std::iter::once(128.0))),
        ],
        // A dot every forty units.
        3 => vec![print(
            0x00a6_b5c1,
            every(40.0, h, |_| true)
                .flat_map(|y| every(40.0, w, |_| true).map(move |x| (x, y)))
                .map(|(x, y)| {
                    // An octagon: round at this size.
                    const R: f32 = 2.75;
                    const D: f32 = 1.9375;
                    [
                        (R, 0.0),
                        (D, D),
                        (0.0, R),
                        (-D, D),
                        (-R, 0.0),
                        (-D, -D),
                        (0.0, -R),
                        (D, -D),
                    ]
                    .into_iter()
                    .map(|(dx, dy)| EpPoint {
                        x: x + dx,
                        y: y + dy,
                    })
                    .collect()
                })
                .collect(),
        )],
        // Staves of five lines, a finger's width between them.
        4 => {
            let staves = ((h - 90.0) / 160.0).floor().max(1.0) as u32;
            let top = (h - (staves - 1) as f32 * 160.0 - 72.0) / 2.0;
            let of = |stave: u32| top + stave as f32 * 160.0;
            vec![
                print(
                    0x0095_a3b0,
                    (0..staves)
                        .flat_map(|s| (0..5).map(move |line| of(s) + line as f32 * 18.0))
                        .map(|y| bar(48.0, y - 1.0, w - 48.0, y + 1.0))
                        .collect(),
                ),
                print(
                    0x0095_a3b0,
                    (0..staves)
                        .flat_map(|s| {
                            [48.0, w - 50.0].map(|x| bar(x, of(s) - 1.0, x + 2.0, of(s) + 73.0))
                        })
                        .collect(),
                ),
            ]
        }
        _ => return None,
    })
}

fn on_paper(width: u32, height: u32, paper: u32, pattern: u32) -> Result<EpDocument, i32> {
    if !(1..=MAX_SIDE).contains(&width) || !(1..=MAX_SIDE).contains(&height) || paper > WHITE_PAPER
    {
        return Err(INVALID);
    }
    let prints = prints(pattern, width as f32, height as f32).ok_or(INVALID)?;
    let mut document = EpDocument::blank(width, height);
    document.paper = paper;
    for print in &prints {
        let points: Vec<EpPoint> = print
            .rings
            .iter()
            .flatten()
            .map(|point| EpPoint {
                x: point.x.clamp(0.0, width as f32),
                y: point.y.clamp(0.0, height as f32),
            })
            .collect();
        if points.is_empty() {
            // A sheet too small for a line of this pattern.
            continue;
        }
        let counts: Vec<u32> = if print.rings.len() > 1 {
            print.rings.iter().map(|ring| ring.len() as u32).collect()
        } else {
            Vec::new()
        };
        let mut stroke = new_stroke(
            &document,
            &NewObject {
                points: &points,
                rgb: print.rgb,
                width: 0.1,
                style: EpObjectStyle {
                    kind: KIND_CONTOUR,
                    fill_enabled: 1,
                    fill_rgb: print.rgb,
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
        )?;
        stroke.revision = document.issue_revision();
        stroke.layer = PATTERN_LAYER;
        document.strokes.push(stroke);
        document.count_attached(document.strokes.len() - 1);
    }
    if document.strokes.is_empty() {
        return Ok(document);
    }
    document.retained_points = document.active_points;
    document.retained_objects = document.strokes.len();
    document.layers[1] = document.layers[0];
    document.layers[0] = Layer {
        id: PATTERN_LAYER,
        visible: true,
        locked: true,
    };
    document.layer_count = 2;
    Ok(document)
}

/// A NEW document whose sheet has a pattern printed on it: `pattern` 0
/// nothing, 1 squares, 2 the lines of a French exercise book, 3 dots, 4 staves; 1 to
/// 2400 units a side, `paper` the colour of the sheet. Its layers, bottom to
/// top: identifier 3, locked, the pattern, where there is one; identifier 0,
/// active and empty. Nothing is in the history. NULL for an invalid request or when memory is
/// short. Released with ep_document_free.
#[no_mangle]
pub extern "C" fn ep_document_on_paper(
    width: u32,
    height: u32,
    paper: u32,
    pattern: u32,
) -> *mut EpDocument {
    match on_paper(width, height, paper, pattern) {
        Ok(document) => owned_document(document),
        Err(_) => ptr::null_mut(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_pattern_is_a_locked_layer_under_the_drawing() {
        for pattern in 1..=4 {
            for (w, h) in [(1200, 800), (800, 1200), (1200, 1200), (2400, 2400)] {
                let document = on_paper(w, h, 0x00f0_e0c0, pattern).unwrap();
                assert_eq!(document.paper, 0x00f0_e0c0);
                assert!((1..=4).contains(&document.strokes.len()));
                assert!(document.locked(PATTERN_LAYER) && !document.locked(0));
                assert_eq!((document.active_layer, document.history.len()), (0, 0));
                assert_eq!(document.layers()[0].id, PATTERN_LAYER);
                // Read again as any project, the same points.
                let mut bytes = vec![0; project_v6::bound(&document)];
                let mut length = 0;
                let status = unsafe {
                    ep_write_project(&document, bytes.as_mut_ptr(), bytes.len(), 1, &mut length)
                };
                assert_eq!(status, 0);
                let again = load_project(&bytes[..length]).ok().unwrap();
                assert!(again.locked(PATTERN_LAYER));
                assert_eq!(again.strokes.len(), document.strokes.len());
                for (a, b) in again.strokes.iter().zip(&document.strokes) {
                    assert_eq!(a.points, b.points);
                }
            }
        }
    }

    #[test]
    fn a_sheet_of_another_colour_has_nothing_printed_on_it() {
        let document = on_paper(1200, 800, 0x0023_262b, 0).unwrap();
        assert_eq!((document.paper, document.layer_count), (0x0023_262b, 1));
        assert!(document.strokes.is_empty() && document.history.is_empty());
    }

    #[test]
    fn the_lines_of_an_exercise_book_keep_their_places() {
        let document = on_paper(1200, 800, WHITE_PAPER, 2).unwrap();
        let rings: Vec<usize> = document
            .strokes
            .iter()
            .map(|stroke| stroke.extras.rings.len().max(1))
            .collect();
        // 49 lines less the 12 strong ones; 18 down less the margin's.
        assert_eq!(rings, [37, 17, 12, 1]);
    }

    #[test]
    fn what_is_no_paper_is_refused() {
        for (w, h, paper, pattern) in [
            (0, 800, 0, 1),
            (1200, 2401, 0, 1),
            (1200, 800, 0x0100_0000, 1),
            (1200, 800, 0, 5),
        ] {
            assert!(ep_document_on_paper(w, h, paper, pattern).is_null());
        }
        // As small as a sheet can be: a pattern, or a plain sheet.
        for pattern in 1..=4 {
            let document = ep_document_on_paper(1, 1, 0, pattern);
            unsafe { ep_document_free(document) };
        }
    }
}
