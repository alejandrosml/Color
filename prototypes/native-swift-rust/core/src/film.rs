//! « Emporter le film » (Color 1.5): the film of a drawing as an animated
//! GIF, the moving picture that every telephone, browser and message knows.
//!
//! The interface paints the pictures of the film and hands them over one by
//! one. A drawing of Color is made of a few flat colours and grows a trait
//! at a time: one palette serves the whole film, chosen from the pictures
//! shown to [`Film::learn`] first, and each picture only holds the
//! rectangle that changed, what did not change in it left transparent. A
//! film of twenty seconds takes a few hundred kilobytes.
//!
//! GIF89a, with the block that every reader takes for « again and again »;
//! LZW as the format defines it. Written here, in Rust, without a
//! dependency; no patent on it is left anywhere (the last one ended in
//! 2004).
use super::*;
use std::collections::HashMap;

/// Longest side of a film.
const MAX_SIDE: u32 = 2048;
/// The palette: 255 colours and the one that shows what was there before.
const COLOURS: usize = 255;
const TRANSPARENT: u8 = 255;
/// Colours that cover this part of a picture, one in so many, are in the
/// palette as they are: the paper, the flat colours of the drawing.
const LARGE_PART: u64 = 1500;
/// The most of them; the others share what is left of the palette.
const MOST_EXACT: usize = 120;
/// The longest that a picture may stay, in hundredths of a second.
const MAX_DELAY: u32 = 6000;

/// A film being made. See `ep_film_new`.
pub struct EpFilm {
    width: u32,
    height: u32,
    /// How many pixels each colour covers in the pictures learnt from.
    seen: HashMap<u32, u64>,
    palette: Vec<u32>,
    /// The palette entry of each colour met.
    nearest: HashMap<u32, u8>,
    /// What is on the screen, by palette entry; empty before the first
    /// picture.
    screen: Vec<u8>,
    /// The picture that waits for how long it stays.
    waiting: Option<Picture>,
    out: Vec<u8>,
}

struct Picture {
    left: u32,
    top: u32,
    width: u32,
    height: u32,
    pixels: Vec<u8>,
    delay: u32,
}

fn colour(pixel: &[u8]) -> u32 {
    u32::from(pixel[0]) << 16 | u32::from(pixel[1]) << 8 | u32::from(pixel[2])
}

fn channel(colour: u32, index: u32) -> i32 {
    (colour >> (16 - 8 * index) & 0xff) as i32
}

/// How far two colours are for the eye: green counts most, blue least.
fn distance(a: u32, b: u32) -> i32 {
    let [r, g, b] = [0, 1, 2].map(|i| channel(a, i) - channel(b, i));
    3 * r * r + 6 * g * g + b * b
}

/// At most [COLOURS] colours for what was `seen`: the large flat ones as
/// they are, then the others — the soft edges of the traits, a photo — cut
/// again and again in two halves of as many pixels along their longest
/// side, each part giving its mean.
fn palette_of(seen: &HashMap<u32, u64>) -> Vec<u32> {
    let mut colours: Vec<(u32, u64)> = seen.iter().map(|(&c, &n)| (c, n)).collect();
    // The order of a map changes from one run to the next; a film does not.
    colours.sort_unstable_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    if colours.len() <= COLOURS {
        return colours.into_iter().map(|(c, _)| c).collect();
    }
    let total: u64 = colours.iter().map(|&(_, n)| n).sum();
    let exact = colours
        .iter()
        .take(MOST_EXACT)
        .take_while(|&&(_, n)| n * LARGE_PART >= total)
        .count();
    let rest = colours.split_off(exact);
    let mut palette: Vec<u32> = colours.into_iter().map(|(c, _)| c).collect();
    let mut parts = vec![rest];
    while palette.len() + parts.len() < COLOURS {
        // The part that errs most: many pixels, far apart.
        let widest = parts
            .iter()
            .enumerate()
            .filter(|(_, part)| part.len() > 1)
            .map(|(at, part)| {
                let (axis, spread) = longest_side(part);
                let weight: u64 = part.iter().map(|&(_, n)| n).sum();
                (spread as f64 * (weight as f64).sqrt(), at, axis)
            })
            .max_by(|a, b| a.0.total_cmp(&b.0).then(b.1.cmp(&a.1)));
        let Some((_, at, axis)) = widest else { break };
        let mut part = parts.swap_remove(at);
        part.sort_unstable_by_key(|&(c, _)| (channel(c, axis), c));
        let half: u64 = part.iter().map(|&(_, n)| n).sum::<u64>() / 2;
        let mut sum = 0;
        let mut cut = part.len() - 1;
        for (index, &(_, n)) in part.iter().enumerate() {
            sum += n;
            if sum >= half {
                cut = index + 1;
                break;
            }
        }
        let after = part.split_off(cut.clamp(1, part.len() - 1));
        parts.push(part);
        parts.push(after);
    }
    for part in parts {
        let weight: u64 = part.iter().map(|&(_, n)| n).sum::<u64>().max(1);
        let mean = [0, 1, 2].map(|i| {
            let sum: u64 = part.iter().map(|&(c, n)| channel(c, i) as u64 * n).sum();
            ((sum + weight / 2) / weight) as u32
        });
        palette.push(mean[0] << 16 | mean[1] << 8 | mean[2]);
    }
    palette
}

fn longest_side(part: &[(u32, u64)]) -> (u32, i32) {
    [0, 1, 2]
        .map(|axis| {
            let values = part.iter().map(|&(c, _)| channel(c, axis));
            let low = values.clone().min().unwrap_or(0);
            let high = values.max().unwrap_or(0);
            // As `distance` weighs them.
            let weight = [17, 24, 10][axis as usize];
            (axis, (high - low) * weight)
        })
        .into_iter()
        .max_by_key(|&(axis, spread)| (spread, 2 - axis))
        .unwrap_or((0, 0))
}

impl EpFilm {
    fn new(width: u32, height: u32) -> Self {
        Self {
            width,
            height,
            seen: HashMap::new(),
            palette: Vec::new(),
            nearest: HashMap::new(),
            screen: Vec::new(),
            waiting: None,
            out: Vec::new(),
        }
    }

    fn pixels(&self) -> usize {
        self.width as usize * self.height as usize
    }

    /// The colours of `rgba` will count for the palette.
    fn learn(&mut self, rgba: &[u8]) {
        let mut last = (u32::MAX, 0);
        for pixel in rgba.as_chunks::<4>().0 {
            let c = colour(pixel);
            if c == last.0 {
                last.1 += 1;
            } else {
                if last.1 > 0 {
                    *self.seen.entry(last.0).or_default() += last.1;
                }
                last = (c, 1);
            }
        }
        if last.1 > 0 {
            *self.seen.entry(last.0).or_default() += last.1;
        }
    }

    fn entry(&mut self, colour: u32) -> u8 {
        if let Some(&known) = self.nearest.get(&colour) {
            return known;
        }
        let nearest = self
            .palette
            .iter()
            .enumerate()
            .min_by_key(|&(index, &c)| (distance(c, colour), index))
            .map_or(0, |(index, _)| index as u8);
        self.nearest.insert(colour, nearest);
        nearest
    }

    /// The next picture, which stays `delay` hundredths of a second.
    fn show(&mut self, rgba: &[u8], delay: u32) {
        if self.palette.is_empty() {
            if self.seen.is_empty() {
                self.learn(rgba);
            }
            self.palette = palette_of(&std::mem::take(&mut self.seen));
            self.head();
        }
        let mut next = Vec::with_capacity(self.pixels());
        let mut last = (u32::MAX, 0);
        for pixel in rgba.as_chunks::<4>().0 {
            let c = colour(pixel);
            if c != last.0 {
                last = (c, self.entry(c));
            }
            next.push(last.1);
        }
        let whole = self.screen.is_empty();
        let (left, top, right, bottom) = if whole {
            (0, 0, self.width, self.height)
        } else {
            match self.changed(&next) {
                Some(edges) => edges,
                None => {
                    // The same picture: the one before stays longer.
                    if let Some(waiting) = &mut self.waiting {
                        waiting.delay = (waiting.delay + delay).min(MAX_DELAY);
                    }
                    return;
                }
            }
        };
        let wide = self.width as usize;
        let mut pixels = Vec::with_capacity((right - left) as usize * (bottom - top) as usize);
        for row in top..bottom {
            let from = row as usize * wide + left as usize;
            let to = row as usize * wide + right as usize;
            for (at, &index) in next[from..to].iter().enumerate() {
                let same = !whole && self.screen[from + at] == index;
                pixels.push(if same { TRANSPARENT } else { index });
            }
        }
        self.write_waiting();
        self.waiting = Some(Picture {
            left,
            top,
            width: right - left,
            height: bottom - top,
            pixels,
            delay: delay.min(MAX_DELAY),
        });
        self.screen = next;
    }

    /// The rectangle of what differs from the screen; None when nothing does.
    fn changed(&self, next: &[u8]) -> Option<(u32, u32, u32, u32)> {
        let wide = self.width as usize;
        let mut edges: Option<(u32, u32, u32, u32)> = None;
        for (row, (new, old)) in next
            .chunks_exact(wide)
            .zip(self.screen.chunks_exact(wide))
            .enumerate()
        {
            if new == old {
                continue;
            }
            let differs = |at: &usize| new[*at] != old[*at];
            let first = (0..wide).find(differs).unwrap_or(0) as u32;
            let last = (0..wide).rfind(differs).unwrap_or(0) as u32 + 1;
            let row = row as u32;
            edges = Some(match edges {
                None => (first, row, last, row + 1),
                Some((left, top, right, _)) => (left.min(first), top, right.max(last), row + 1),
            });
        }
        edges
    }

    fn word(&mut self, value: u32) {
        self.out.extend_from_slice(&(value as u16).to_le_bytes());
    }

    fn head(&mut self) {
        self.out.extend_from_slice(b"GIF89a");
        let (width, height) = (self.width, self.height);
        self.word(width);
        self.word(height);
        // A palette of 256 colours of eight bits, for the whole film.
        self.out.extend_from_slice(&[0xf7, 0, 0]);
        for index in 0..=COLOURS {
            let c = self.palette.get(index).copied().unwrap_or(0);
            self.out.extend_from_slice(&c.to_be_bytes()[1..]);
        }
        // Again and again.
        self.out
            .extend_from_slice(b"\x21\xff\x0bNETSCAPE2.0\x03\x01\x00\x00\x00");
    }

    fn write_waiting(&mut self) {
        let Some(picture) = self.waiting.take() else {
            return;
        };
        // What is drawn stays under the next picture; 255 is transparent.
        self.out.extend_from_slice(&[0x21, 0xf9, 4, 0x05]);
        self.word(picture.delay);
        self.out.extend_from_slice(&[TRANSPARENT, 0, 0x2c]);
        for value in [picture.left, picture.top, picture.width, picture.height] {
            self.word(value);
        }
        self.out.push(0);
        compress(&picture.pixels, &mut self.out);
    }

    /// Ends the film; its bytes.
    fn finish(&mut self) -> &[u8] {
        if self.waiting.is_some() {
            self.write_waiting();
            self.out.push(0x3b);
        }
        &self.out
    }
}

/// LZW with codes of nine to twelve bits, lowest bit first, in blocks of at
/// most 255 bytes.
fn compress(pixels: &[u8], out: &mut Vec<u8>) {
    const CLEAR: u16 = 256;
    const END: u16 = 257;
    /// Open addressing: more than twice the 4096 codes there can be.
    const SLOTS: usize = 1 << 14;
    out.push(8);
    let mut block: Vec<u8> = Vec::with_capacity(255);
    let mut bits = 0u32;
    let mut held = 0u32;
    let mut put = |code: u16, size: u32, out: &mut Vec<u8>, last: bool| {
        bits |= u32::from(code) << held;
        held += size;
        while held >= 8 || (last && held > 0) {
            block.push(bits as u8);
            bits >>= 8;
            held = held.saturating_sub(8);
            if block.len() == 255 {
                out.push(255);
                out.append(&mut block);
            }
        }
        if last {
            if !block.is_empty() {
                out.push(block.len() as u8);
                out.append(&mut block);
            }
            out.push(0);
        }
    };
    // Each slot: the string it continues and its next pixel, then its code.
    let mut slots: Vec<(u32, u16)> = vec![(u32::MAX, 0); SLOTS];
    let mut next = 258u16;
    let mut size = 9u32;
    put(CLEAR, size, out, false);
    let Some((&first, rest)) = pixels.split_first() else {
        put(END, size, out, true);
        return;
    };
    let mut string = u16::from(first);
    for &pixel in rest {
        let key = u32::from(string) << 8 | u32::from(pixel);
        let mut slot = (key.wrapping_mul(0x9e37_79b1) >> 18) as usize;
        while slots[slot].0 != key && slots[slot].0 != u32::MAX {
            slot = (slot + 1) % SLOTS;
        }
        if slots[slot].0 == key {
            string = slots[slot].1;
            continue;
        }
        put(string, size, out, false);
        string = u16::from(pixel);
        if next < 4096 {
            slots[slot] = (key, next);
            // The reader learns this string one code later: the size grows
            // once the code that needs it exists there too.
            if u32::from(next) == 1 << size && size < 12 {
                size += 1;
            }
            next += 1;
        } else {
            put(CLEAR, size, out, false);
            slots.fill((u32::MAX, 0));
            next = 258;
            size = 9;
        }
    }
    put(string, size, out, false);
    // The last string made one more code for the reader.
    if u32::from(next) == 1 << size && size < 12 {
        size += 1;
    }
    put(END, size, out, true);
}

/// A film of pictures of `width` by `height` pixels (1 to 2048 each way), or
/// NULL. Release with ep_film_free only. A film is used by one thread at a
/// time.
#[no_mangle]
pub extern "C" fn ep_film_new(width: u32, height: u32) -> *mut EpFilm {
    if !(1..=MAX_SIDE).contains(&width) || !(1..=MAX_SIDE).contains(&height) {
        return ptr::null_mut();
    }
    Box::into_raw(Box::new(EpFilm::new(width, height)))
}

/// Shows the film a picture whose colours its palette must have: the last
/// one, and a few of those before. 0, or -1 for a NULL film, a picture that
/// is not `width` × `height` × 4 bytes (red, green, blue, and a fourth that
/// is not read), or once the first picture was added.
///
/// # Safety
/// `film` comes from `ep_film_new`; `rgba` points to `length` readable bytes.
#[no_mangle]
pub unsafe extern "C" fn ep_film_learn(film: *mut EpFilm, rgba: *const u8, length: usize) -> i32 {
    let Some((film, picture)) = (unsafe { received(film, rgba, length) }) else {
        return INVALID;
    };
    if !film.palette.is_empty() {
        return INVALID;
    }
    film.learn(picture);
    0
}

/// Adds the next picture, which stays `delay` hundredths of a second (2 to
/// 6000). Answers as `ep_film_learn` does.
///
/// # Safety
/// As `ep_film_learn`.
#[no_mangle]
pub unsafe extern "C" fn ep_film_add(
    film: *mut EpFilm,
    rgba: *const u8,
    length: usize,
    delay: u32,
) -> i32 {
    let Some((film, picture)) = (unsafe { received(film, rgba, length) }) else {
        return INVALID;
    };
    if !(2..=MAX_DELAY).contains(&delay) || film.out.last() == Some(&0x3b) && film.waiting.is_none()
    {
        return INVALID;
    }
    film.show(picture, delay);
    0
}

unsafe fn received<'a>(
    film: *mut EpFilm,
    rgba: *const u8,
    length: usize,
) -> Option<(&'a mut EpFilm, &'a [u8])> {
    let film = unsafe { film.as_mut() }?;
    if rgba.is_null() || length != film.pixels() * 4 {
        return None;
    }
    Some((film, unsafe { slice::from_raw_parts(rgba, length) }))
}

/// Ends the film and gives the number of bytes of its GIF; 0 for NULL or a
/// film without a picture. Nothing more can be added.
///
/// # Safety
/// `film` comes from `ep_film_new`, or is NULL.
#[no_mangle]
pub unsafe extern "C" fn ep_film_finish(film: *mut EpFilm) -> usize {
    match unsafe { film.as_mut() } {
        Some(film) => film.finish().len(),
        None => 0,
    }
}

/// Copies the bytes of a finished film into `out`; their number, or 0 when
/// `capacity` is too small.
///
/// # Safety
/// `film` comes from `ep_film_new`; `out` points to `capacity` writable bytes.
#[no_mangle]
pub unsafe extern "C" fn ep_film_copy(film: *mut EpFilm, out: *mut u8, capacity: usize) -> usize {
    let Some(film) = (unsafe { film.as_mut() }) else {
        return 0;
    };
    let bytes = film.finish();
    if out.is_null() || bytes.is_empty() || bytes.len() > capacity {
        return 0;
    }
    unsafe { ptr::copy_nonoverlapping(bytes.as_ptr(), out, bytes.len()) };
    bytes.len()
}

/// # Safety
/// `film` comes from `ep_film_new` and is not used afterwards, or is NULL.
#[no_mangle]
pub unsafe extern "C" fn ep_film_free(film: *mut EpFilm) {
    if !film.is_null() {
        drop(unsafe { Box::from_raw(film) });
    }
}

#[cfg(test)]
mod tests;
