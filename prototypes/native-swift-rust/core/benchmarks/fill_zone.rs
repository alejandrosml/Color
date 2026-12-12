//! Release-mode cost of the paint pot: ep_fill_zone on a mask of the size
//! the interface uses at most (2048 × 1536), for zones of every size, with
//! the three radii a child meets (0 where gaps are not closed, 8 and 16).
//! Color 1.4 (lot B of `claude/color-1.4-performances-phase-1.md`): the pot
//! works in the piece of paper it touches; this bench says what it costs,
//! before and after.
//!
//! rustc --edition=2021 -C opt-level=3 core/benchmarks/fill_zone.rs -o /tmp/color-fill-zone
//! /tmp/color-fill-zone
//!
//! The mask is the same on every run: 100 straight lines and 15 circles of
//! ink, 6 pixels wide, drawn from a fixed sequence; the touched points too.
//! Each figure is the median and the minimum of repeated runs after one
//! warm-up run: an order of magnitude and a slope on this machine, not a
//! time on a phone.

#[path = "../src/lib.rs"]
mod core;

use core::*;
use std::hint::black_box;
use std::time::Instant;

const WIDTH: usize = 2048;
const HEIGHT: usize = 1536;

fn disc(mask: &mut [u8], cx: f32, cy: f32, r: f32) {
    let x0 = (cx - r).floor().max(0.0) as usize;
    let x1 = ((cx + r).ceil() as usize).min(WIDTH - 1);
    let y0 = (cy - r).floor().max(0.0) as usize;
    let y1 = ((cy + r).ceil() as usize).min(HEIGHT - 1);
    for y in y0..=y1 {
        for x in x0..=x1 {
            let (dx, dy) = (x as f32 + 0.5 - cx, y as f32 + 0.5 - cy);
            if dx * dx + dy * dy <= r * r {
                mask[y * WIDTH + x] = 255;
            }
        }
    }
}

fn line(mask: &mut [u8], a: (f32, f32), b: (f32, f32)) {
    let length = ((b.0 - a.0).powi(2) + (b.1 - a.1).powi(2)).sqrt();
    let steps = length.ceil() as usize + 1;
    for step in 0..=steps {
        let t = step as f32 / steps as f32;
        disc(mask, a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, 3.0);
    }
}

/// A fixed sequence, the same mask on every run.
struct Sequence(u32);

impl Sequence {
    fn next(&mut self, limit: f32) -> f32 {
        self.0 = self.0.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        (self.0 >> 8) as f32 / (1u32 << 24) as f32 * limit
    }
}

fn mask() -> Vec<u8> {
    let mut mask = vec![0u8; WIDTH * HEIGHT];
    let mut draw = Sequence(0x2545_f491);
    let (w, h) = (WIDTH as f32, HEIGHT as f32);
    for _ in 0..40 {
        let a = (draw.next(w), draw.next(h));
        let b = (draw.next(w), draw.next(h));
        line(&mut mask, a, b);
    }
    for _ in 0..60 {
        let a = (draw.next(w), draw.next(h));
        let b = (a.0 + draw.next(300.0) - 150.0, a.1 + draw.next(300.0) - 150.0);
        line(&mut mask, a, b);
    }
    for _ in 0..15 {
        let centre = (draw.next(w), draw.next(h));
        let radius = 30.0 + draw.next(120.0);
        let mut previous = (centre.0 + radius, centre.1);
        for k in 1..=72 {
            let angle = k as f32 / 72.0 * std::f32::consts::TAU;
            let point = (centre.0 + radius * angle.cos(), centre.1 + radius * angle.sin());
            line(&mut mask, previous, point);
            previous = point;
        }
    }
    mask
}

/// The paper reached from (x, y) without crossing ink, 4-connected.
fn paper_area(mask: &[u8], x: usize, y: usize) -> usize {
    let mut seen = vec![false; mask.len()];
    let mut stack = vec![y * WIDTH + x];
    seen[y * WIDTH + x] = true;
    let mut area = 0;
    while let Some(index) = stack.pop() {
        area += 1;
        let (px, py) = (index % WIDTH, index / WIDTH);
        let mut visit = |next: usize| {
            if !seen[next] && mask[next] < 128 {
                seen[next] = true;
                stack.push(next);
            }
        };
        if px > 0 {
            visit(index - 1);
        }
        if px + 1 < WIDTH {
            visit(index + 1);
        }
        if py > 0 {
            visit(index - WIDTH);
        }
        if py + 1 < HEIGHT {
            visit(index + WIDTH);
        }
    }
    area
}

fn main() {
    let mask = mask();
    let ink = mask.iter().filter(|&&byte| byte >= 128).count();
    println!(
        "mask {} x {}, ink {:.1} %",
        WIDTH,
        HEIGHT,
        100.0 * ink as f64 / mask.len() as f64
    );
    let mut points = vec![EpPoint { x: 0.0, y: 0.0 }; 100_000];
    let mut rings = vec![0u32; 4096];
    let mut touch = Sequence(12_345);
    let mut rows = Vec::new();
    while rows.len() < 8 * 3 {
        let x = touch.next(WIDTH as f32) as usize;
        let y = touch.next(HEIGHT as f32) as usize;
        if mask[y * WIDTH + x] >= 128 {
            continue;
        }
        let area = paper_area(&mask, x, y);
        for radius in [0u32, 8, 16] {
            let (mut point_count, mut ring_count) = (0usize, 0usize);
            let mut fill = || unsafe {
                ep_fill_zone(
                    mask.as_ptr(),
                    WIDTH as u32,
                    HEIGHT as u32,
                    x as u32,
                    y as u32,
                    radius,
                    points.as_mut_ptr(),
                    points.len(),
                    rings.as_mut_ptr(),
                    rings.len(),
                    &mut point_count,
                    &mut ring_count,
                )
            };
            let status = fill();
            let mut samples: Vec<f64> = (0..7)
                .map(|_| {
                    let start = Instant::now();
                    black_box(fill());
                    start.elapsed().as_secs_f64() * 1e3
                })
                .collect();
            samples.sort_by(f64::total_cmp);
            rows.push((area, radius, samples[samples.len() / 2], samples[0], status, point_count));
        }
    }
    rows.sort_by_key(|row| (row.0, row.1));
    println!("{:>9} {:>6} {:>12} {:>10} {:>6} {:>7}", "paper", "radius", "median ms", "min ms", "status", "points");
    for (area, radius, median, minimum, status, point_count) in rows {
        println!("{area:>9} {radius:>6} {median:>12.2} {minimum:>10.2} {status:>6} {point_count:>7}");
    }
}
