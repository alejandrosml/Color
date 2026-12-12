// SPDX-License-Identifier: MIT
//! The sounds packed without loss (Color 1.4): what
//! `scripts/sons/emballer-les-sons.py` writes into `sons/emballes/`, unpacked
//! here into the very WAV file it came from, to the last byte.
//!
//! Each block of 4096 samples is predicted from the samples before it by a
//! polynomial of order 0 to 4; what the prediction misses, folded to a whole
//! number (0, −1, 1, −2, 2… become 0, 1, 2, 3, 4…), is written in Rice codes,
//! with a parameter for every 256 samples: the idea of FLAC's fixed
//! predictors, written here. The script says the format.

use super::{RATE, WAV_HEADER_BYTES};

const MAGIC: &[u8] = b"CSON\x01";
const BLOCK: usize = 4096;
const PART: usize = 256;
const MAX_K: u32 = 20;
/// No sound of the core lasts longer than a second.
const MAX_FRAMES: usize = RATE as usize;

/// The bits of a packed sound, the first one the highest of its byte.
struct Bits<'a> {
    bytes: &'a [u8],
    /// The next byte to load.
    at: usize,
    /// Loaded bits, the next one the highest.
    buffer: u64,
    /// How many bits of `buffer` are loaded.
    count: u32,
}

impl<'a> Bits<'a> {
    fn new(bytes: &'a [u8]) -> Self {
        Self {
            bytes,
            at: 0,
            buffer: 0,
            count: 0,
        }
    }

    /// Loads whole bytes while there is room; past the end, nothing.
    fn fill(&mut self) {
        while self.count <= 56 && self.at < self.bytes.len() {
            self.buffer |= u64::from(self.bytes[self.at]) << (56 - self.count);
            self.at += 1;
            self.count += 8;
        }
    }

    /// The next `width` bits (at most 32); None past the end.
    fn take(&mut self, width: u32) -> Option<u32> {
        if width == 0 {
            return Some(0);
        }
        if self.count < width {
            self.fill();
            if self.count < width {
                return None;
            }
        }
        let value = (self.buffer >> (64 - width)) as u32;
        self.buffer <<= width;
        self.count -= width;
        Some(value)
    }

    /// A number written in unary: as many 0 as it says, then a 1. None past
    /// the end, or beyond what any sound needs.
    fn unary(&mut self) -> Option<u32> {
        let mut quotient = 0u32;
        loop {
            if self.count == 0 {
                self.fill();
                if self.count == 0 {
                    return None;
                }
            }
            // The zeros loaded, up to the first 1.
            let zeros = self.buffer.leading_zeros().min(self.count);
            quotient += zeros;
            if quotient > 1 << 18 {
                return None;
            }
            if zeros < self.count {
                // The 1 that ends it, taken too (all 64 bits at most).
                self.buffer = self.buffer.checked_shl(zeros + 1).unwrap_or(0);
                self.count -= zeros + 1;
                return Some(quotient);
            }
            self.buffer = 0;
            self.count = 0;
        }
    }
}

/// The complete WAV file of a packed sound: the 44-byte header every sound
/// of the core has, then its samples. None for bytes that are no packed
/// sound, or when the memory for it is missing.
pub(super) fn unpacked(packed: &[u8]) -> Option<Vec<u8>> {
    let rest = packed.strip_prefix(MAGIC)?;
    let (frames, rest) = rest.split_first_chunk::<4>()?;
    let frames = u32::from_le_bytes(*frames) as usize;
    if frames > MAX_FRAMES {
        return None;
    }
    let mut wav = Vec::new();
    wav.try_reserve_exact(WAV_HEADER_BYTES + 2 * frames).ok()?;
    let data = 2 * frames as u32;
    wav.extend_from_slice(b"RIFF");
    wav.extend_from_slice(&(36 + data).to_le_bytes());
    wav.extend_from_slice(b"WAVEfmt ");
    wav.extend_from_slice(&16u32.to_le_bytes());
    wav.extend_from_slice(&1u16.to_le_bytes());
    wav.extend_from_slice(&1u16.to_le_bytes());
    wav.extend_from_slice(&RATE.to_le_bytes());
    wav.extend_from_slice(&(2 * RATE).to_le_bytes());
    wav.extend_from_slice(&2u16.to_le_bytes());
    wav.extend_from_slice(&16u16.to_le_bytes());
    wav.extend_from_slice(b"data");
    wav.extend_from_slice(&data.to_le_bytes());
    let mut bits = Bits::new(rest);
    // The four samples before the one to predict, the last one first.
    let mut history = [0i64; 4];
    let mut start = 0;
    while start < frames {
        let end = frames.min(start + BLOCK);
        let order = bits.take(3)?;
        if order > 4 {
            return None;
        }
        let mut part = start;
        while part < end {
            let k = bits.take(5)?;
            if k > MAX_K {
                return None;
            }
            for _ in part..end.min(part + PART) {
                let value = (u64::from(bits.unary()?) << k) | u64::from(bits.take(k)?);
                let residual = if value % 2 == 0 {
                    (value / 2) as i64
                } else {
                    -(value.div_ceil(2) as i64)
                };
                let [a, b, c, d] = history;
                let predicted = match order {
                    0 => 0,
                    1 => a,
                    2 => 2 * a - b,
                    3 => 3 * a - 3 * b + c,
                    _ => 4 * a - 6 * b + 4 * c - d,
                };
                let sample = i16::try_from(predicted + residual).ok()?;
                wav.extend_from_slice(&sample.to_le_bytes());
                history = [i64::from(sample), a, b, c];
            }
            part += PART;
        }
        start = end;
    }
    Some(wav)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bytes_that_are_no_packed_sound_are_refused() {
        assert!(unpacked(b"").is_none());
        assert!(unpacked(b"RIFF\0\0\0\0WAVE").is_none());
        // Cut short: the samples it announces are missing.
        assert!(unpacked(b"CSON\x01\x10\0\0\0\x80").is_none());
        // Longer than any sound of the core.
        let mut long = b"CSON\x01".to_vec();
        long.extend_from_slice(&(MAX_FRAMES as u32 + 1).to_le_bytes());
        assert!(unpacked(&long).is_none());
    }

    #[test]
    fn an_empty_sound_is_a_header_alone() {
        let wav = unpacked(b"CSON\x01\0\0\0\0").unwrap();
        assert_eq!(wav.len(), WAV_HEADER_BYTES);
        assert_eq!(&wav[..4], b"RIFF");
        assert_eq!(&wav[36..40], b"data");
    }
}
