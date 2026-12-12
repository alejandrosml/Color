//! Release-mode cost of the marks of a stroke being drawn, sample by sample:
//! with ep_stroke_marks, which is given every point at every sample and goes
//! over the stroke from its first point, and with the stroke the core keeps
//! (ep_live_stroke_add and ep_live_stroke_marks, Color 1.4), which is given
//! the new point alone. Lot E of `claude/color-1.4-performances-phase-1.md`.
//!
//! rustc --edition=2021 -C opt-level=3 core/benchmarks/live_marks.rs -o /tmp/color-live-marks
//! /tmp/color-live-marks
//!
//! The airbrush and the chalk, width 8, along a wave; for each length, the
//! time of one sample (two calls, as the studio makes them: the counts, then
//! the marks), its median and minimum over repeated samples, in microseconds.
//! An order of magnitude on this machine, not a time on a tablet.

#[path = "../src/lib.rs"]
mod core;

use core::*;
use std::ptr;

// The codes of the tools, as the C contract has them.
const TOOL_CHALK: u32 = 3;
const TOOL_AIRBRUSH: u32 = 4;
use std::time::Instant;

fn wave(count: usize) -> Vec<EpPoint> {
    (0..count)
        .map(|i| {
            let t = i as f32 / 10.0;
            EpPoint {
                x: 30.0 + t * 4.0,
                y: 700.0 + 300.0 * (t * 0.05).sin(),
            }
        })
        .collect()
}

fn sample_whole(points: &[EpPoint], tool: u32, from: usize, room: &mut (Vec<EpMark>, Vec<EpPoint>)) {
    let (mut marks, mut count) = (0usize, 0usize);
    unsafe {
        ep_stroke_marks(
            points.as_ptr(),
            points.len(),
            ptr::null(),
            8.0,
            0x33_6699,
            tool,
            7,
            from,
            ptr::null_mut(),
            0,
            ptr::null_mut(),
            0,
            &mut marks,
            &mut count,
        );
        room.0.resize(marks, room.0.first().copied().unwrap_or(blank()));
        room.1.resize(count, EpPoint { x: 0.0, y: 0.0 });
        let status = ep_stroke_marks(
            points.as_ptr(),
            points.len(),
            ptr::null(),
            8.0,
            0x33_6699,
            tool,
            7,
            from,
            room.0.as_mut_ptr(),
            marks,
            room.1.as_mut_ptr(),
            count,
            &mut marks,
            &mut count,
        );
        assert_eq!(status, 0);
    }
}

fn blank() -> EpMark {
    EpMark {
        shape: 0,
        rgb: 0,
        alpha: 0,
        group: 0,
        first: 0,
        count: 0,
        radius: 0.0,
    }
}

fn median(mut times: Vec<f64>) -> (f64, f64) {
    times.sort_by(f64::total_cmp);
    (times[times.len() / 2], times[0])
}

fn main() {
    for (tool, name) in [(TOOL_AIRBRUSH, "aérographe"), (TOOL_CHALK, "craie")] {
        for length in [1_000usize, 5_000, 20_000] {
            let points = wave(length + 41);
            let mut room = (vec![blank()], Vec::new());
            // Given every point at every sample, as before.
            let mut whole = Vec::new();
            for sample in 0..40 {
                let count = length + sample + 1;
                let start = Instant::now();
                // The studio copies every point to native memory, too.
                let copied = points[..count].to_vec();
                sample_whole(&copied, tool, count - 2, &mut room);
                whole.push(start.elapsed().as_secs_f64() * 1e6);
            }
            // The stroke the core keeps: the new point alone.
            let live = ep_live_stroke_new(8.0, 0x33_6699, tool, 7, 0);
            assert!(!live.is_null());
            assert_eq!(unsafe { ep_live_stroke_add(live, points.as_ptr(), ptr::null(), length) }, 0);
            let mut kept = Vec::new();
            for sample in 0..40 {
                let count = length + sample + 1;
                let start = Instant::now();
                let (mut marks, mut number) = (0usize, 0usize);
                unsafe {
                    assert_eq!(ep_live_stroke_add(live, points[count - 1..].as_ptr(), ptr::null(), 1), 0);
                    ep_live_stroke_marks(
                        live,
                        count - 2,
                        ptr::null_mut(),
                        0,
                        ptr::null_mut(),
                        0,
                        &mut marks,
                        &mut number,
                    );
                    room.0.resize(marks, blank());
                    room.1.resize(number, EpPoint { x: 0.0, y: 0.0 });
                    let status = ep_live_stroke_marks(
                        live,
                        count - 2,
                        room.0.as_mut_ptr(),
                        marks,
                        room.1.as_mut_ptr(),
                        number,
                        &mut marks,
                        &mut number,
                    );
                    assert_eq!(status, 0);
                }
                kept.push(start.elapsed().as_secs_f64() * 1e6);
            }
            unsafe { ep_live_stroke_free(live) };
            let (whole_median, whole_least) = median(whole);
            let (kept_median, kept_least) = median(kept);
            println!(
                "{name:11} {length:6} points : tous les points {whole_median:7.1} µs (min {whole_least:7.1}) ; trait gardé {kept_median:5.1} µs (min {kept_least:5.1})"
            );
        }
    }
}
