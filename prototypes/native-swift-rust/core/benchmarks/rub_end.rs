//! Release-mode cost of the end of an eraser gesture: ep_rub_end after a
//! gesture of 300 passes across a drawing of 2 000 traits, which looks, among
//! the objects the gesture touched, for those it erased all over. Color 1.4
//! (lot D of `claude/color-1.4-performances-phase-1.md`): an object that keeps
//! one of its own points is set aside before any grid is made; this bench
//! says what the end costs, before and after.
//!
//! rustc --edition=2021 -C opt-level=3 core/benchmarks/rub_end.rs -o /tmp/color-rub-end
//! /tmp/color-rub-end
//!
//! The drawing and the gesture are the same on every run, from a fixed
//! sequence; a few short traits lie on the path of the gesture, which erases
//! them all over. Each figure is the median and the minimum of repeated runs:
//! an order of magnitude on this machine, not a time on a phone.

#[path = "../src/lib.rs"]
mod core;

use core::*;
use std::time::Instant;

extern "C" {
    fn ep_rub(
        document: *mut EpDocument,
        path: *const EpPoint,
        count: usize,
        radius: f32,
        targets: *const usize,
        target_count: usize,
        merge: u32,
    ) -> i32;
    fn ep_rub_end(document: *mut EpDocument) -> i32;
}

struct Sequence(u64);

impl Sequence {
    fn next(&mut self) -> f32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        (self.0 >> 40) as f32 / (1u64 << 24) as f32
    }
}

fn gesture_point(step: usize) -> EpPoint {
    let t = step as f32 / 300.0;
    EpPoint {
        x: 100.0 + 1800.0 * t,
        y: 200.0 + 1100.0 * (t * 6.0).sin().abs(),
    }
}

/// One run: the drawing, the gesture, then the time of ep_rub_end in
/// microseconds, the objects touched and those that left.
fn run() -> (f64, i32, i32) {
    let doc = ep_document_new(2048, 1536);
    let mut random = Sequence(0x2545_f491_4f6c_dd1d);
    let mut boxes = Vec::new();
    for _ in 0..2000 {
        let (mut x, mut y) = (
            random.next() * 1900.0 + 74.0,
            random.next() * 1400.0 + 68.0,
        );
        let (mut vx, mut vy) = (random.next() * 4.0 - 2.0, random.next() * 4.0 - 2.0);
        let mut points = Vec::new();
        let (mut x0, mut y0, mut x1, mut y1) = (f32::MAX, f32::MAX, f32::MIN, f32::MIN);
        for _ in 0..150 {
            vx += random.next() * 0.6 - 0.3;
            vy += random.next() * 0.6 - 0.3;
            x = (x + vx).clamp(1.0, 2047.0);
            y = (y + vy).clamp(1.0, 1535.0);
            points.push(EpPoint { x, y });
            x0 = x0.min(x);
            y0 = y0.min(y);
            x1 = x1.max(x);
            y1 = y1.max(y);
        }
        assert_eq!(
            unsafe { ep_add_stroke(doc, points.as_ptr(), points.len(), 0x33_6699, 8.0) },
            0
        );
        boxes.push((x0 - 4.0, y0 - 4.0, x1 + 4.0, y1 + 4.0));
    }
    // Short traits on the path of the gesture: erased all over.
    for step in (20..300).step_by(40) {
        let at = gesture_point(step);
        let points = [EpPoint { x: at.x - 2.0, y: at.y }, EpPoint { x: at.x + 2.0, y: at.y }];
        assert_eq!(unsafe { ep_add_stroke(doc, points.as_ptr(), 2, 0xcc_3333, 3.0) }, 0);
        boxes.push((at.x - 4.0, at.y - 3.5, at.x + 4.0, at.y + 3.5));
    }
    let radius = 10.0f32;
    let mut touched = 0;
    for step in 0..300 {
        let (a, b) = (gesture_point(step), gesture_point(step + 1));
        let (lx, ly) = (a.x.min(b.x) - radius, a.y.min(b.y) - radius);
        let (hx, hy) = (a.x.max(b.x) + radius, a.y.max(b.y) + radius);
        let targets: Vec<usize> = boxes
            .iter()
            .enumerate()
            .filter(|(_, bx)| bx.0 <= hx && bx.2 >= lx && bx.1 <= hy && bx.3 >= ly)
            .map(|(index, _)| index)
            .collect();
        let path = [a, b];
        let changed = unsafe {
            ep_rub(
                doc,
                path.as_ptr(),
                2,
                radius,
                targets.as_ptr(),
                targets.len(),
                u32::from(step > 0),
            )
        };
        assert!(changed >= 0, "rub {changed}");
        touched += changed;
    }
    let start = Instant::now();
    let removed = unsafe { ep_rub_end(doc) };
    let micros = start.elapsed().as_secs_f64() * 1e6;
    assert!(removed >= 0, "rub end {removed}");
    unsafe { ep_document_free(doc) };
    (micros, touched, removed)
}

fn main() {
    let _ = run();
    let mut times = Vec::new();
    let mut last = (0, 0);
    for _ in 0..7 {
        let (micros, touched, removed) = run();
        times.push(micros);
        last = (touched, removed);
    }
    times.sort_by(f64::total_cmp);
    println!(
        "ep_rub_end : médiane {:.0} µs, minimum {:.0} µs ; objets touchés par les passages {}, retirés {}",
        times[times.len() / 2],
        times[0],
        last.0,
        last.1
    );
}
