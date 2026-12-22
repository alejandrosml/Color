use super::*;

const RED: Rgb = [220, 40, 40];
const BLUE: Rgb = [40, 80, 220];
const BLACK: Rgb = [20; 3];

/// A sheet of 400 × 300 units seen at two pixels a unit, where a shape
/// covers a pixel by as much as the four quarters of it say.
struct Sheet(Vec<u8>);

const SIZE: (u32, u32) = (800, 600);
const UNITS: (u32, u32) = (400, 300);

impl Sheet {
    fn new() -> Self {
        Self(vec![255; (SIZE.0 * SIZE.1 * 4) as usize])
    }

    fn paint(mut self, colour: Rgb, covers: impl Fn(f32, f32) -> bool) -> Self {
        for (index, pixel) in self.0.as_chunks_mut::<4>().0.iter_mut().enumerate() {
            let (x, y) = (
                (index as u32 % SIZE.0) as f32,
                (index as u32 / SIZE.0) as f32,
            );
            let part = [(0.25, 0.25), (0.75, 0.25), (0.25, 0.75), (0.75, 0.75)]
                .iter()
                .filter(|(dx, dy)| covers((x + dx) / 2.0, (y + dy) / 2.0))
                .count() as u32;
            for (under, over) in pixel.iter_mut().zip(colour) {
                *under = ((u32::from(*under) * (4 - part) + u32::from(over) * part) / 4) as u8;
            }
        }
        self
    }

    fn page(&self) -> Option<EpDocument> {
        page(&self.0, SIZE, UNITS, 0x00ff_ffff).unwrap()
    }
}

fn disc(cx: f32, cy: f32, r: f32) -> impl Fn(f32, f32) -> bool {
    move |x, y| (x - cx).hypot(y - cy) <= r
}

fn block(x0: f32, y0: f32, x1: f32, y1: f32) -> impl Fn(f32, f32) -> bool {
    move |x, y| x >= x0 && x <= x1 && y >= y0 && y <= y1
}

fn rings(document: &EpDocument) -> Vec<usize> {
    document
        .strokes
        .iter()
        .map(|stroke| stroke.extras.rings.len().max(1))
        .collect()
}

#[test]
fn a_blank_sheet_makes_no_page() {
    assert!(Sheet::new().page().is_none());
}

#[test]
fn a_shape_becomes_its_outline_on_a_locked_layer() {
    let page = Sheet::new()
        .paint(RED, disc(200.0, 150.0, 60.0))
        .page()
        .unwrap();
    assert_eq!(
        (page.width, page.height, page.paper),
        (400, 300, WHITE_PAPER)
    );
    // One line, closed: its outside and its inside.
    assert_eq!(rings(&page), [2]);
    let line = &page.strokes[0];
    assert_eq!(line.style.fill_rgb, LINE_RGB);
    assert_eq!(line.layer, LINES_LAYER);
    assert!(page.locked(LINES_LAYER) && !page.locked(0));
    assert_eq!((page.active_layer, page.history.len()), (0, 0));
    // Around the edge of the disc, half a line each way, and round.
    for point in &line.points {
        let away = ((point.x - 200.0).hypot(point.y - 150.0) - 60.0).abs();
        assert!((0.4..2.2).contains(&away), "{away}");
    }
}

#[test]
fn a_line_of_the_child_stays_a_line() {
    // Black, then yellow: neither is outlined, both turn dark.
    for colour in [BLACK, [250, 200, 40]] {
        let page = Sheet::new()
            .paint(colour, block(50.0, 100.0, 350.0, 106.0))
            .page()
            .unwrap();
        assert_eq!(rings(&page), [1]);
        let (low, high) = visible_box(&page.strokes[0]);
        assert!((low.y - 100.0).abs() < 1.1 && (high.y - 106.0).abs() < 1.1);
        assert!((low.x - 50.0).abs() < 1.1 && (high.x - 350.0).abs() < 1.1);
    }
}

#[test]
fn an_outlined_shape_gets_no_second_outline() {
    // As a child draws a balloon: a black line, then paint inside.
    let page = Sheet::new()
        .paint(BLACK, disc(200.0, 150.0, 80.0))
        .paint(BLUE, disc(200.0, 150.0, 74.0))
        .page()
        .unwrap();
    assert_eq!(rings(&page), [2]);
    for point in &page.strokes[0].points {
        let from = (point.x - 200.0).hypot(point.y - 150.0);
        assert!((73.0..75.0).contains(&from) || (79.0..81.0).contains(&from));
    }
}

#[test]
fn two_shapes_that_touch_share_one_line() {
    let page = Sheet::new()
        .paint(RED, block(100.0, 100.0, 200.0, 200.0))
        .paint(BLUE, block(200.0, 100.0, 300.0, 200.0))
        .page()
        .unwrap();
    // The outside, and the inside of each.
    assert_eq!(rings(&page), [3]);
}

#[test]
fn crumbs_and_hardly_different_colours_are_not_drawn() {
    let page = Sheet::new()
        .paint(RED, block(100.0, 100.0, 300.0, 200.0))
        .paint([228, 48, 46], block(150.0, 120.0, 250.0, 180.0))
        .paint(BLACK, disc(40.0, 40.0, 1.0))
        .page()
        .unwrap();
    assert_eq!(rings(&page), [2]);
}

#[test]
fn bands_side_by_side_are_a_shape() {
    // Six thin bands, as the rainbow brush leaves them.
    let mut sheet = Sheet::new();
    let bands: [Rgb; 6] = [
        RED,
        [250, 150, 30],
        [250, 220, 40],
        [40, 170, 70],
        BLUE,
        [140, 60, 180],
    ];
    for (at, colour) in bands.into_iter().enumerate() {
        let top = 100.0 + 6.0 * at as f32;
        sheet = sheet.paint(colour, block(60.0, top, 340.0, top + 6.0));
    }
    let page = sheet.page().unwrap();
    assert_eq!(rings(&page), [2]);
}

#[test]
fn a_page_is_a_project_like_any_other() {
    let page = Sheet::new()
        .paint(RED, disc(120.0, 150.0, 60.0))
        .paint(BLACK, block(200.0, 100.0, 380.0, 104.0))
        .page()
        .unwrap();
    let mut bytes = vec![0; project_v6::bound(&page)];
    let mut length = 0;
    let written =
        unsafe { ep_write_project(&page, bytes.as_mut_ptr(), bytes.len(), 1, &mut length) };
    assert_eq!(written, 0);
    let again = load_project(&bytes[..length]).ok().unwrap();
    assert_eq!(rings(&again), rings(&page));
    assert!(again.locked(LINES_LAYER));
    assert_eq!(again.active_layer, 0);
    for (a, b) in again.strokes.iter().zip(&page.strokes) {
        assert_eq!(a.points, b.points);
    }
}

#[test]
fn what_is_not_a_picture_is_refused() {
    let sheet = Sheet::new().paint(RED, disc(120.0, 150.0, 60.0));
    let mut status = 7;
    let mut ask = |pixels: *const u8, size: (u32, u32), units: (u32, u32), paper| {
        let made = unsafe {
            ep_document_from_picture(pixels, size.0, size.1, units.0, units.1, paper, &mut status)
        };
        let found = (made.is_null(), status);
        unsafe { ep_document_free(made) };
        found
    };
    let pixels = sheet.0.as_ptr();
    assert_eq!(ask(pixels, SIZE, UNITS, 0x00ff_ffff), (false, 0));
    assert_eq!(ask(ptr::null(), SIZE, UNITS, 0), (true, INVALID));
    assert_eq!(ask(pixels, (0, 600), UNITS, 0), (true, INVALID));
    assert_eq!(ask(pixels, (4097, 1), UNITS, 0), (true, INVALID));
    assert_eq!(ask(pixels, SIZE, (0, 300), 0), (true, INVALID));
    assert_eq!(ask(pixels, SIZE, UNITS, 0x0100_0000), (true, INVALID));
    // Every pixel another colour: nothing to draw a line around.
    let noise: Vec<u8> = (0..SIZE.0 * SIZE.1 * 4)
        .map(|i| (i.wrapping_mul(2_654_435_761) >> 24) as u8)
        .collect();
    assert!(ask(noise.as_ptr(), SIZE, UNITS, 0x00ff_ffff).0);
    let blank = Sheet::new();
    assert_eq!(ask(blank.0.as_ptr(), SIZE, UNITS, WHITE_PAPER), (true, 1));
}
