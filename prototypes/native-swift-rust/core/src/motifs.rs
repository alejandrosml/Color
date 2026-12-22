// SPDX-License-Identifier: MIT
//! The patterns of the paint pot (Color 1.5): stripes, dots, squares, stars,
//! hearts and waves. A pattern is one small tile, repeated from the top-left
//! corner of the object's box, in units of the sheet: it follows the object
//! when it moves, turns or grows, without growing itself. The look of the
//! object says which one, where it says a gradient (EpObjectLook.gradient, 3
//! to 8): the fill colour is the ground, gradient_rgb the drawing on it.
//!
//! The interface paints the same tiles from its own copy of these outlines
//! (lib/pot_motifs.dart); a test there compares it with what this file
//! writes in the SVG export.

/// The side of a tile, in units of the sheet.
pub(crate) const TILE: u32 = 40;
/// The first pattern among the values of EpObjectLook.gradient.
pub(crate) const FIRST: u32 = 3;
/// What a pattern keeps in EpObjectLook.gradient_points: nothing to choose.
pub(crate) const POINTS: [f32; 4] = [0.0, 0.0, 1.0, 1.0];

/// The outline of each tile, as the data of an SVG path: M, L, C and Z.
pub(crate) const MOTIFS: [&str; 6] = [
    // Stripes, leaning to the right.
    "M 0 0 L 20 0 L 0 20 Z M 40 0 L 40 20 L 20 40 L 0 40 Z",
    // Dots, one row between the others.
    "M 16 10 C 16 13.3 13.3 16 10 16 C 6.7 16 4 13.3 4 10 C 4 6.7 6.7 4 10 4 \
     C 13.3 4 16 6.7 16 10 Z M 36 30 C 36 33.3 33.3 36 30 36 C 26.7 36 24 33.3 24 30 \
     C 24 26.7 26.7 24 30 24 C 33.3 24 36 26.7 36 30 Z",
    // Squares, as on a draughtboard.
    "M 0 0 L 20 0 L 20 20 L 0 20 Z M 20 20 L 40 20 L 40 40 L 20 40 Z",
    // A star.
    "M 20 6 L 24.1 14.6 L 33.5 15.8 L 26.6 22.4 L 28.3 31.7 L 20 27.1 \
     L 11.7 31.7 L 13.4 22.4 L 6.5 15.8 L 15.9 14.6 Z",
    // A heart.
    "M 20 33 C 6 23 7 9 14 9 C 17.5 9 20 12 20 14.5 C 20 12 22.5 9 26 9 \
     C 33 9 34 23 20 33 Z",
    // Waves.
    "M 0 6 C 7 0.5 13 0.5 20 6 C 27 11.5 33 11.5 40 6 L 40 15 C 33 20.5 27 20.5 20 15 \
     C 13 9.5 7 9.5 0 15 Z M 0 26 C 7 20.5 13 20.5 20 26 C 27 31.5 33 31.5 40 26 \
     L 40 35 C 33 40.5 27 40.5 20 35 C 13 29.5 7 29.5 0 35 Z",
];

/// The tile that a value of EpObjectLook.gradient names, if it names one.
pub(crate) fn motif(gradient: u32) -> Option<&'static str> {
    MOTIFS.get(gradient.checked_sub(FIRST)? as usize).copied()
}

#[cfg(test)]
mod tests;
