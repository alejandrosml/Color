//! The films are read back by a reader written here from the definition of
//! the format, which knows nothing of the writer.
use super::*;

struct Shown {
    pixels: Vec<u32>,
    delay: u32,
}

fn word(bytes: &[u8], at: usize) -> usize {
    usize::from(u16::from_le_bytes([bytes[at], bytes[at + 1]]))
}

fn unpack(codes: &[u8], count: usize) -> Vec<u8> {
    let mut table: Vec<Vec<u8>> = Vec::new();
    let reset = |table: &mut Vec<Vec<u8>>| {
        table.clear();
        table.extend((0..=255u8).map(|v| vec![v]));
        table.push(Vec::new());
        table.push(Vec::new());
    };
    reset(&mut table);
    let (mut at, mut size) = (0, 9);
    let mut before: Option<Vec<u8>> = None;
    let mut out = Vec::new();
    loop {
        let mut code = 0usize;
        for bit in 0..size {
            let place = at + bit;
            code |= usize::from(codes[place / 8] >> (place % 8) & 1) << bit;
        }
        at += size;
        match code {
            256 => {
                reset(&mut table);
                size = 9;
                before = None;
                continue;
            }
            257 => break,
            _ => {}
        }
        let string = if code < table.len() {
            table[code].clone()
        } else {
            assert_eq!(code, table.len(), "a code that cannot be known yet");
            let mut string = before.clone().expect("a string before");
            string.push(string[0]);
            string
        };
        out.extend_from_slice(&string);
        if let Some(mut last) = before.take() {
            if table.len() < 4096 {
                last.push(string[0]);
                table.push(last);
                if table.len() == 1 << size && size < 12 {
                    size += 1;
                }
            }
        }
        before = Some(string);
    }
    assert_eq!(out.len(), count);
    // Nothing is left after the last code but the end of its byte.
    assert!(at.div_ceil(8) == codes.len());
    out
}

fn read(bytes: &[u8]) -> (usize, usize, Vec<Shown>) {
    assert_eq!(&bytes[..6], b"GIF89a");
    let (width, height) = (word(bytes, 6), word(bytes, 8));
    assert_eq!(bytes[10], 0xf7);
    let palette: Vec<u32> = bytes[13..13 + 768].chunks(3).map(colour).collect();
    let mut at = 13 + 768;
    assert_eq!(&bytes[at..at + 14], b"\x21\xff\x0bNETSCAPE2.0");
    assert_eq!(&bytes[at + 14..at + 19], &[3, 1, 0, 0, 0]);
    at += 19;
    let mut screen = vec![0u32; width * height];
    let mut shown = Vec::new();
    while bytes[at] != 0x3b {
        assert_eq!(&bytes[at..at + 4], &[0x21, 0xf9, 4, 5]);
        let delay = word(bytes, at + 4) as u32;
        assert_eq!((bytes[at + 6], bytes[at + 7]), (255, 0));
        at += 8;
        assert_eq!(bytes[at], 0x2c);
        let [left, top, wide, high] = [1, 3, 5, 7].map(|i| word(bytes, at + i));
        assert_eq!(bytes[at + 9], 0);
        assert!(wide > 0 && high > 0 && left + wide <= width && top + high <= height);
        assert_eq!(bytes[at + 10], 8);
        at += 11;
        let mut codes = Vec::new();
        while bytes[at] != 0 {
            let length = usize::from(bytes[at]);
            codes.extend_from_slice(&bytes[at + 1..at + 1 + length]);
            at += 1 + length;
        }
        at += 1;
        for (index, &entry) in unpack(&codes, wide * high).iter().enumerate() {
            if entry != 255 {
                let place = (top + index / wide) * width + left + index % wide;
                screen[place] = palette[usize::from(entry)];
            }
        }
        shown.push(Shown {
            pixels: screen.clone(),
            delay,
        });
    }
    assert_eq!(at + 1, bytes.len());
    (width, height, shown)
}

fn rgba(pixels: &[u32]) -> Vec<u8> {
    pixels
        .iter()
        .flat_map(|c| [(c >> 16) as u8, (c >> 8) as u8, *c as u8, 255])
        .collect()
}

fn film(width: u32, height: u32, learnt: &[Vec<u32>], pictures: &[(Vec<u32>, u32)]) -> Vec<u8> {
    let film = ep_film_new(width, height);
    for picture in learnt {
        let bytes = rgba(picture);
        assert_eq!(
            unsafe { ep_film_learn(film, bytes.as_ptr(), bytes.len()) },
            0
        );
    }
    for (picture, delay) in pictures {
        let bytes = rgba(picture);
        assert_eq!(
            unsafe { ep_film_add(film, bytes.as_ptr(), bytes.len(), *delay) },
            0
        );
    }
    let size = unsafe { ep_film_finish(film) };
    let mut out = vec![0u8; size];
    assert_eq!(unsafe { ep_film_copy(film, out.as_mut_ptr(), size - 1) }, 0);
    assert_eq!(unsafe { ep_film_copy(film, out.as_mut_ptr(), size) }, size);
    // Finished: nothing joins it any more.
    let bytes = rgba(&pictures[0].0);
    assert_eq!(
        unsafe { ep_film_add(film, bytes.as_ptr(), bytes.len(), 5) },
        INVALID
    );
    unsafe { ep_film_free(film) };
    out
}

#[test]
fn a_film_of_few_colours_is_read_back_to_the_pixel() {
    const W: usize = 90;
    const H: usize = 60;
    let mut paper = vec![0xffffffu32; W * H];
    let mut pictures = vec![(paper.clone(), 8)];
    // A trait that grows, over what is there, in a colour of its own.
    for step in 0..40 {
        for y in 0..7 {
            for x in 0..5 {
                paper[(10 + y + step % 9) * W + step * 2 + x] = [0xe83d48, 0x3370d1][step / 20];
            }
        }
        pictures.push((paper.clone(), 8));
    }
    let bytes = film(W as u32, H as u32, &[paper.clone()], &pictures);
    let (width, height, shown) = read(&bytes);
    assert_eq!((width, height, shown.len()), (W, H, pictures.len()));
    for (index, (seen, (expected, delay))) in shown.iter().zip(&pictures).enumerate() {
        assert!(seen.pixels == *expected, "picture {index}");
        assert_eq!(seen.delay, *delay);
    }
    // Forty pictures weigh what changed, not forty sheets.
    assert!(bytes.len() < 8000, "{}", bytes.len());
}

#[test]
fn a_picture_that_does_not_change_stays_longer() {
    let white = vec![0xffffffu32; 12];
    let mut spot = white.clone();
    spot[5] = 0x4db266;
    let bytes = film(
        4,
        3,
        &[spot.clone()],
        &[
            (white.clone(), 10),
            (white.clone(), 10),
            (white.clone(), 5),
            (spot.clone(), MAX_DELAY),
            (spot.clone(), 100),
        ],
    );
    let (_, _, shown) = read(&bytes);
    assert_eq!(shown.len(), 2);
    assert_eq!(shown[0].delay, 25);
    assert_eq!(shown[1].delay, MAX_DELAY);
}

/// Every length of code, and a table that fills up several times: a picture
/// of noise, of every size around those where a code grows.
#[test]
fn every_picture_is_read_back_whatever_its_noise() {
    let mut seed = 7u32;
    let mut noise = || {
        seed = seed.wrapping_mul(1_103_515_245).wrapping_add(12345);
        seed >> 16
    };
    for (width, height) in [
        (1, 1),
        (2, 1),
        (1, 3),
        (127, 2),
        (255, 1),
        (256, 1),
        (257, 1),
        (511, 1),
        (512, 3),
        (300, 200),
    ] {
        let colours = [0u32, 0xffffff, 0xe83d48, 0x4db266, 0x3370d1];
        let picture: Vec<u32> = (0..width * height)
            .map(|_| colours[noise() as usize % colours.len()])
            .collect();
        let bytes = film(width, height, &[], &[(picture.clone(), 4)]);
        let (_, _, shown) = read(&bytes);
        assert!(shown[0].pixels == picture, "{width} × {height}");
    }
}

/// Thousands of colours, as in a photo under the drawing: the large flat
/// ones stay what they are, the others stay close.
#[test]
fn many_colours_share_the_palette_and_the_flat_ones_keep_theirs() {
    const W: u32 = 256;
    const H: u32 = 200;
    let picture: Vec<u32> = (0..W * H)
        .map(|i| {
            let (x, y) = (i % W, i / W);
            if y < 100 {
                x << 16 | (y * 2) << 8 | (255 - x)
            } else if y < 150 {
                0xeebf4e
            } else {
                0xffffff
            }
        })
        .collect();
    let bytes = film(W, H, &[], &[(picture.clone(), 4)]);
    let (_, _, shown) = read(&bytes);
    let mut worst = 0;
    let mut sum = 0u64;
    for (&got, &wanted) in shown[0].pixels.iter().zip(&picture) {
        if [0xeebf4e, 0xffffff].contains(&wanted) {
            assert_eq!(got, wanted);
        }
        let error = (0..3)
            .map(|i| (channel(got, i) - channel(wanted, i)).abs())
            .max()
            .unwrap();
        worst = worst.max(error);
        sum += error as u64;
    }
    assert!(worst <= 40, "{worst}");
    assert!(sum / u64::from(W * H) <= 6, "{sum}");
    // The same pictures give the same film.
    assert!(bytes == film(W, H, &[], &[(picture, 4)]));
}

#[test]
fn what_is_not_a_picture_of_the_film_is_refused() {
    for (width, height) in [(0, 5), (5, 0), (MAX_SIDE + 1, 5), (5, u32::MAX)] {
        assert!(ep_film_new(width, height).is_null());
    }
    let film = ep_film_new(2, 2);
    let bytes = [255u8; 16];
    unsafe {
        assert_eq!(ep_film_finish(film), 0);
        assert_eq!(ep_film_learn(film, bytes.as_ptr(), 15), INVALID);
        assert_eq!(ep_film_learn(film, ptr::null(), 16), INVALID);
        assert_eq!(ep_film_add(film, bytes.as_ptr(), 16, 1), INVALID);
        assert_eq!(
            ep_film_add(film, bytes.as_ptr(), 16, MAX_DELAY + 1),
            INVALID
        );
        assert_eq!(ep_film_add(film, bytes.as_ptr(), 16, 2), 0);
        assert_eq!(ep_film_learn(film, bytes.as_ptr(), 16), INVALID);
        assert_eq!(ep_film_add(ptr::null_mut(), bytes.as_ptr(), 16, 2), INVALID);
        assert_eq!(ep_film_finish(ptr::null_mut()), 0);
        assert_eq!(ep_film_copy(ptr::null_mut(), ptr::null_mut(), 0), 0);
        ep_film_free(ptr::null_mut());
        ep_film_free(film);
    }
}
