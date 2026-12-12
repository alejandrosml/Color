//! Sounds of the interface: short recordings, compiled in.
//!
//! Every sound is a WAV file in `sons/`: a short extract of a recording that
//! its author dedicated to the public domain (CC0), cut, filtered, faded and
//! scaled by `scripts/sons/preparer-les-sons.py` to the format and the rules
//! of the tests of this module. `sons/PROVENANCE.md` says where each one
//! comes from and what was done to it; `sons/notices.txt` credits them in the
//! notices of the core. None comes from Tux Paint or EduPaint.
//!
//! A tool that travels over the sheet has five sounds from one recording:
//! its contact, heard when it touches the sheet, then four grains of about a
//! quarter of a second, which the interface plays one after the other while
//! the hand moves — the first two light, the last two pressed, chosen by the
//! speed of the hand or the pressure of a stylus. The bricks and the
//! confetti of the magic have sounds heard one by one as the wall rises or
//! the confetti fly.
//!
//! Identifiers are positions in the catalogue and are used by the interface:
//! sounds may be appended, never reordered or removed.
//!
//! Playing is offered where the interface has no player of its own: winmm
//! on Windows, ALSA on Linux, AAudio on Android. Elsewhere the interface
//! reads the WAV bytes and plays them itself. These functions touch no
//! document and may be called from any thread.
use super::*;

/// Frames per second of every sound: one channel, sixteen bits.
const RATE: u32 = 44_100;
/// RIFF, format and data headers in front of the samples of a WAV file.
const WAV_HEADER_BYTES: usize = 44;
/// No sound lasts longer than a second, nor asks for more memory than that.
#[cfg(test)]
const MAX_FRAMES: usize = RATE as usize;
/// Answers of ep_sound_play, beside -1 for an unknown identifier.
const STARTED: i32 = 0;
const NO_PLAYER: i32 = 1;

struct Sound {
    /// Stable ASCII name, for the interface and the catalogue checks: small
    /// letters, then the number of a grain.
    key: &'static str,
    /// A complete WAV file: a 44-byte header, then mono 16-bit samples at
    /// RATE. See `sons/PROVENANCE.md`. Compiled into the core without the
    /// `deflate` feature, and into the tests, which hold every packed sound
    /// to its file.
    #[cfg(any(test, not(feature = "deflate")))]
    wav: &'static [u8],
    /// The same file packed without loss (Color 1.4): what the cores of the
    /// stores carry, half as large, unpacked the first time the sound is
    /// asked for (`packed.rs`, `sons/emballes/`).
    #[cfg(feature = "deflate")]
    packed: &'static [u8],
}

#[cfg(feature = "deflate")]
mod packed;

/// The sound of `sons/<key>.wav`.
macro_rules! recording {
    ($key:literal) => {
        Sound {
            key: $key,
            #[cfg(any(test, not(feature = "deflate")))]
            wav: include_bytes!(concat!("../sons/", $key, ".wav")),
            #[cfg(feature = "deflate")]
            packed: include_bytes!(concat!("../sons/emballes/", $key, ".son")),
        }
    };
}

static SOUNDS: [Sound; 71] = [
    // 0. A tool or a button is chosen: the cap of a pen comes off.
    recording!("outil"),
    // 1. A colour is chosen: one drop of water.
    recording!("couleur"),
    // 2. The round brush, or the mirror of the magic, touches the sheet;
    // pinceau1 to pinceau4 follow while it travels.
    recording!("trait"),
    // 3. The pencil of the lines, rectangles, ovals, shapes and of the magnet
    // touches the sheet; crayon1 to crayon4 follow while it travels. Alone,
    // the second click of a shape made of two.
    recording!("forme"),
    // 4. A stamp pressed on the paper.
    recording!("tampon"),
    // 5. The paint pot fills something: a bucket is emptied.
    recording!("pot"),
    // 6. The eraser touches the sheet; gomme1 to gomme4 follow while it rubs.
    recording!("gomme"),
    // 7. Undo: a page of a book turns.
    recording!("annuler"),
    // 8. Redo: another page turns.
    recording!("retablir"),
    // 9. A new sheet: a sheet of paper handled.
    recording!("feuille"),
    // 10. The drawing was saved: the G of a metallophone, the idea of the
    // cartoons.
    recording!("enregistre"),
    // 11. "This cannot be done here": the boing of a jaw harp. A remark,
    // never an alarm.
    recording!("oups"),
    // 12. The replay of the drawing starts: a film projector runs.
    recording!("film"),
    // 13. The replay is finished: applause.
    recording!("bravo"),
    // 14. First click of a gesture made of two: the smallest sound of all.
    recording!("clic"),
    // 15. A key of a typewriter: each letter typed in a text.
    recording!("texte"),
    // 16. An element is selected: a short, gentle click.
    recording!("choisir"),
    // 17. A print was sent: an inkjet printer at work.
    recording!("imprime"),
    // 18–21. The round brush travels: two light grains, two pressed ones.
    recording!("pinceau1"),
    recording!("pinceau2"),
    recording!("pinceau3"),
    recording!("pinceau4"),
    // 22–26. The felt-tip pen: its contact, then its grains.
    recording!("feutre"),
    recording!("feutre1"),
    recording!("feutre2"),
    recording!("feutre3"),
    recording!("feutre4"),
    // 27–31. The nib (« Plume »).
    recording!("plume"),
    recording!("plume1"),
    recording!("plume2"),
    recording!("plume3"),
    recording!("plume4"),
    // 32–36. The chalk: each grain is one stroke, a tap and a scratch.
    recording!("craie"),
    recording!("craie1"),
    recording!("craie2"),
    recording!("craie3"),
    recording!("craie4"),
    // 37–41. The airbrush: the start of a jet, then its breath, heard as
    // long as it is pressed, the four at the same level.
    recording!("aerographe"),
    recording!("aerographe1"),
    recording!("aerographe2"),
    recording!("aerographe3"),
    recording!("aerographe4"),
    // 42–45. The pencil travels (its contact is « forme »).
    recording!("crayon1"),
    recording!("crayon2"),
    recording!("crayon3"),
    recording!("crayon4"),
    // 46–49. The eraser rubs (its contact is « gomme »).
    recording!("gomme1"),
    recording!("gomme2"),
    recording!("gomme3"),
    recording!("gomme4"),
    // 50–54. The rainbow of the magic: a little chime, then all of them.
    recording!("arcenciel"),
    recording!("arcenciel1"),
    recording!("arcenciel2"),
    recording!("arcenciel3"),
    recording!("arcenciel4"),
    // 55–59. The grass of the magic: reeds rustling.
    recording!("herbe"),
    recording!("herbe1"),
    recording!("herbe2"),
    recording!("herbe3"),
    recording!("herbe4"),
    // 60–63. The bricks of the magic: one brick laid, then one more, and
    // another.
    recording!("briques"),
    recording!("briques1"),
    recording!("briques2"),
    recording!("briques3"),
    // 64–68. The confetti of the magic: bubbles of packing paper bursting.
    recording!("confettis"),
    recording!("confettis1"),
    recording!("confettis2"),
    recording!("confettis3"),
    recording!("confettis4"),
    // 69. The space bar of the typewriter.
    recording!("espace"),
    // 70. A text is placed: the bell of the typewriter.
    recording!("sonnette"),
];

/// The WAV file of a sound, as it was compiled in: Windows plays these
/// bytes after ep_sound_play has returned, and the Linux threads read them
/// while the interface goes on. They live as long as the process.
#[cfg(not(feature = "deflate"))]
fn wav(id: u32) -> Option<&'static [u8]> {
    SOUNDS.get(id as usize).map(|sound| sound.wav)
}

/// The WAV file of a sound, unpacked the first time it is asked for and kept
/// for the life of the process: winmm reads it after its call has returned.
/// None for an unknown identifier, or when the memory for it is missing —
/// the next demand tries again.
#[cfg(feature = "deflate")]
fn wav(id: u32) -> Option<&'static [u8]> {
    use std::sync::OnceLock;
    static UNPACKED: [OnceLock<Box<[u8]>>; 71] = [const { OnceLock::new() }; 71];
    let sound = SOUNDS.get(id as usize)?;
    let cell = &UNPACKED[id as usize];
    if let Some(wav) = cell.get() {
        return Some(wav);
    }
    let wav = packed::unpacked(sound.packed)?.into_boxed_slice();
    // Two threads that ask first at the same moment both unpack; what one of
    // them unpacked is kept, the other released.
    Some(cell.get_or_init(|| wav))
}

// One line per sound: `id|key`.
fn names_text() -> Option<CString> {
    let capacity = SOUNDS
        .iter()
        .map(|sound| sound.key.len() + 12)
        .sum::<usize>()
        + 1;
    let mut result = String::new();
    result.try_reserve_exact(capacity).ok()?;
    for (id, sound) in SOUNDS.iter().enumerate() {
        writeln!(result, "{}|{}", id, sound.key).ok()?;
    }
    let mut bytes = result.into_bytes();
    bytes.push(0);
    CString::from_vec_with_nul(bytes).ok()
}

/// Number of sounds of this core; valid identifiers are 0..count.
#[no_mangle]
pub extern "C" fn ep_sound_count() -> u32 {
    SOUNDS.len() as u32
}

/// Returns the names of the sounds as owned, NUL-terminated ASCII text, or
/// NULL on allocation failure. One line per sound, in identifier order:
/// `id|key`. Release with ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_sound_names() -> *mut c_char {
    names_text().map_or(ptr::null_mut(), CString::into_raw)
}

/// Exact byte count of the WAV file of a sound (mono, 16 bits, 44 100 Hz),
/// or 0 for an unknown identifier. Nothing is allocated.
#[no_mangle]
pub extern "C" fn ep_sound_wav_size(id: u32) -> usize {
    wav(id).map_or(0, <[u8]>::len)
}

/// Copies the complete WAV file of a sound and returns its size. Returns 0
/// and writes nothing for an unknown identifier, a NULL output or a
/// capacity below ep_sound_wav_size. The bytes are those compiled in: they
/// never change.
///
/// # Safety
/// Non-null `out` must be writable for `capacity` bytes and exclusively
/// accessible during the call. Bytes beyond the returned size are untouched.
#[no_mangle]
pub unsafe extern "C" fn ep_copy_sound_wav(id: u32, out: *mut u8, capacity: usize) -> usize {
    let Some(bytes) = wav(id) else {
        return 0;
    };
    if out.is_null() || capacity < bytes.len() {
        return 0;
    }
    unsafe {
        ptr::copy_nonoverlapping(bytes.as_ptr(), out, bytes.len());
    }
    bytes.len()
}

/// Starts playing a sound through the system and returns without waiting
/// for its end. Returns 0 when the sound was handed to the system, 1 when
/// there is no way to play here and the caller must use its own, -1 for an
/// unknown identifier.
///
/// Windows: PlaySoundW of winmm, from memory and asynchronously; a new sound
/// interrupts the one that was playing (under Wine, the only place where it
/// was measured, such a call waits a few milliseconds for winmm to stop the
/// old sound): the interface never makes two grains of a gesture overlap
/// there.
///
/// Linux: ALSA, loaded at run time, on a short-lived thread per sound; the
/// device is `default`, or the value that the environment variable
/// COLOR_ALSA_DEVICE had at the first call. At most four sounds play at once:
/// while four do, a new one is dropped and 0 is still returned, as it is for
/// a sound dropped because its device took over a second to open. Once the
/// library, one of its functions or the device is found missing, which only
/// the thread of the first sound can discover, every later call returns 1.
///
/// Android: AAudio, loaded at run time by the first call (Android 8 and
/// later). A thread of the core opens one output stream at low latency, at
/// the rate of the device, when a sound is asked for, and closes it three
/// seconds after the last one; its callback mixes up to four sounds, a fifth
/// is dropped and 0 is still returned. Nothing of AAudio but its loading
/// runs on the caller's thread: the call only hands the sound over. A stream
/// that cannot be opened, that the system takes away or that stops calling
/// back costs the sounds asked for meanwhile (0 still); the next one tries
/// again, half a second after a failed opening at the soonest. Once the
/// library or one of its functions is found missing, every later call
/// returns 1.
///
/// Elsewhere (macOS, iOS: the application plays the WAV bytes itself):
/// always 1.
#[no_mangle]
pub extern "C" fn ep_sound_play(id: u32) -> i32 {
    if id as usize >= SOUNDS.len() {
        return INVALID;
    }
    if play(id) {
        STARTED
    } else {
        NO_PLAYER
    }
}

/// Whether the sound was handed to the system. Here: there is no system.
#[cfg(not(any(target_os = "linux", target_os = "android", windows)))]
fn play(_id: u32) -> bool {
    false
}

#[cfg(windows)]
use winmm::play;

#[cfg(windows)]
mod winmm {
    use super::wav;
    use std::ffi::c_void;
    use std::ptr;

    #[link(name = "winmm")]
    extern "system" {
        // BOOL PlaySoundW(LPCWSTR, HMODULE, DWORD); with SND_MEMORY the first
        // argument is the address of a WAV file in memory.
        fn PlaySoundW(sound: *const c_void, module: *mut c_void, flags: u32) -> i32;
    }
    const SND_ASYNC: u32 = 0x0001;
    const SND_NODEFAULT: u32 = 0x0002;
    const SND_MEMORY: u32 = 0x0004;

    pub(super) fn play(id: u32) -> bool {
        let Some(wav) = wav(id) else {
            return false;
        };
        // Asynchronous: winmm reads these bytes after the call has returned;
        // they were compiled in and live as long as the process. Without
        // SND_NODEFAULT a failure would play the system's own beep instead.
        let flags = SND_MEMORY | SND_ASYNC | SND_NODEFAULT;
        unsafe { PlaySoundW(wav.as_ptr().cast(), ptr::null_mut(), flags) != 0 }
    }
}

#[cfg(target_os = "linux")]
use alsa::play;

#[cfg(target_os = "linux")]
mod alsa {
    use super::{wav, RATE, WAV_HEADER_BYTES};
    use std::ffi::{c_char, c_int, c_long, c_uint, c_ulong, c_void, CStr, CString, OsString};
    use std::os::unix::ffi::OsStringExt;
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
    use std::sync::{Mutex, OnceLock};
    use std::time::{Duration, Instant};
    use std::{mem, ptr, thread};

    extern "C" {
        fn dlopen(filename: *const c_char, flags: c_int) -> *mut c_void;
        fn dlsym(handle: *mut c_void, symbol: *const c_char) -> *mut c_void;
    }
    /// `<dlfcn.h>`: resolve every symbol of the library while loading it.
    const RTLD_NOW: c_int = 2;

    // `<alsa/pcm.h>`. The three constants are those of the kernel, and
    // snd_pcm_sframes_t / snd_pcm_uframes_t are long / unsigned long.
    const SND_PCM_STREAM_PLAYBACK: c_int = 0;
    const SND_PCM_FORMAT_S16_LE: c_int = 2;
    const SND_PCM_ACCESS_RW_INTERLEAVED: c_int = 3;
    /// An opaque `snd_pcm_t`.
    pub(super) type Pcm = c_void;
    type Open = unsafe extern "C" fn(*mut *mut Pcm, *const c_char, c_int, c_int) -> c_int;
    type SetParams =
        unsafe extern "C" fn(*mut Pcm, c_int, c_int, c_uint, c_uint, c_int, c_uint) -> c_int;
    type Writei = unsafe extern "C" fn(*mut Pcm, *const c_void, c_ulong) -> c_long;
    type Recover = unsafe extern "C" fn(*mut Pcm, c_int, c_int) -> c_int;
    type Finish = unsafe extern "C" fn(*mut Pcm) -> c_int;

    /// The six functions of libasound that playing a sound takes.
    pub(super) struct Alsa {
        pub open: Open,
        pub set_params: SetParams,
        pub writei: Writei,
        pub recover: Recover,
        pub drain: Finish,
        pub close: Finish,
    }

    /// Sounds that may play at the same time; a fifth is not worth a thread.
    pub(super) const MAX_PLAYING: usize = 4;
    /// Stack of a playing thread. It runs ALSA and whatever stands behind
    /// `default` (PulseAudio, PipeWire), code that is not ours: 512 KiB is
    /// four times what every thread of a musl system gets, a quarter of
    /// Rust's own default, and costs nothing until it is touched.
    const STACK_BYTES: usize = 512 * 1024;
    /// Buffer asked of the device, in microseconds. A sound shorter than
    /// this starts when it is drained, at once.
    const LATENCY_US: c_uint = 100_000;
    /// A sound answers a gesture. One that could only start this long after
    /// it, because the device was held or slow to wake, would answer nothing.
    const TOO_LATE: Duration = Duration::from_secs(1);
    /// Failed writes forgiven to one sound before it is abandoned.
    pub(super) const PATIENCE: u32 = 8;

    static LIBRARY: OnceLock<Option<Alsa>> = OnceLock::new();
    static DEVICE: OnceLock<CString> = OnceLock::new();
    /// Set when the library, one of its functions or the device is missing.
    /// Never cleared: ALSA says why on the standard error, and must not say
    /// it again at every stroke of the brush.
    pub(super) static GIVEN_UP: AtomicBool = AtomicBool::new(false);
    pub(super) static PLAYING: AtomicUsize = AtomicUsize::new(0);
    /// Devices are opened one at a time: when the first opening fails, the
    /// threads that waited behind it give up without asking ALSA again.
    static OPENING: Mutex<()> = Mutex::new(());

    impl Alsa {
        fn load() -> Option<Self> {
            // Never closed: a sound may be playing until the process ends.
            let library = unsafe { dlopen(c"libasound.so.2".as_ptr(), RTLD_NOW) };
            if library.is_null() {
                return None;
            }
            let find = |name: &CStr| {
                let symbol = unsafe { dlsym(library, name.as_ptr()) };
                (!symbol.is_null()).then_some(symbol)
            };
            // The addresses are those of functions with exactly these C
            // signatures; a data pointer and a function pointer have the
            // same size on every Linux target.
            unsafe {
                Some(Self {
                    open: mem::transmute::<*mut c_void, Open>(find(c"snd_pcm_open")?),
                    set_params: mem::transmute::<*mut c_void, SetParams>(find(
                        c"snd_pcm_set_params",
                    )?),
                    writei: mem::transmute::<*mut c_void, Writei>(find(c"snd_pcm_writei")?),
                    recover: mem::transmute::<*mut c_void, Recover>(find(c"snd_pcm_recover")?),
                    drain: mem::transmute::<*mut c_void, Finish>(find(c"snd_pcm_drain")?),
                    close: mem::transmute::<*mut c_void, Finish>(find(c"snd_pcm_close")?),
                })
            }
        }
    }

    fn device_name() -> CString {
        std::env::var_os("COLOR_ALSA_DEVICE")
            .map(OsString::into_vec)
            .filter(|name| !name.is_empty())
            .and_then(|name| CString::new(name).ok())
            .unwrap_or_else(|| c"default".to_owned())
    }

    /// One of the few places among the sounds that play at the same time.
    struct Turn;

    impl Turn {
        fn take() -> Option<Self> {
            // Counted only when granted: the count never passes the limit,
            // not even for the instant of a refusal.
            let mut playing = PLAYING.load(Ordering::Relaxed);
            while playing < MAX_PLAYING {
                let one_more = playing + 1;
                match PLAYING.compare_exchange_weak(
                    playing,
                    one_more,
                    Ordering::Relaxed,
                    Ordering::Relaxed,
                ) {
                    Ok(_) => return Some(Self),
                    Err(now) => playing = now,
                }
            }
            None
        }
    }

    impl Drop for Turn {
        fn drop(&mut self) {
            PLAYING.fetch_sub(1, Ordering::Relaxed);
        }
    }

    /// A device ready for mono 16-bit frames at RATE, or None.
    pub(super) fn open(alsa: &Alsa, device: &CStr) -> Option<*mut Pcm> {
        let mut pcm = ptr::null_mut();
        // Mode 0: blocking calls, which is what a thread of its own is for.
        if unsafe { (alsa.open)(&mut pcm, device.as_ptr(), SND_PCM_STREAM_PLAYBACK, 0) } < 0
            || pcm.is_null()
        {
            return None;
        }
        // One channel, ALSA's own resampling allowed (the 1) when the
        // device does not run at our rate.
        let set = unsafe {
            (alsa.set_params)(
                pcm,
                SND_PCM_FORMAT_S16_LE,
                SND_PCM_ACCESS_RW_INTERLEAVED,
                1,
                RATE,
                1,
                LATENCY_US,
            )
        };
        if set < 0 {
            unsafe { (alsa.close)(pcm) };
            return None;
        }
        Some(pcm)
    }

    /// Writes every frame, waits for the last one to be heard and closes
    /// the device. `frames` are little-endian 16-bit samples.
    pub(super) fn write(alsa: &Alsa, pcm: *mut Pcm, mut frames: &[u8]) {
        let mut patience = PATIENCE;
        while frames.len() >= 2 {
            let asked = (frames.len() / 2) as c_ulong;
            let written = unsafe { (alsa.writei)(pcm, frames.as_ptr().cast(), asked) };
            if written > 0 {
                // ALSA may take a part only: go on with the rest.
                let bytes = (written as usize).saturating_mul(2).min(frames.len());
                frames = &frames[bytes..];
                continue;
            }
            // An underrun, a suspended device, an interrupted call: ALSA
            // puts the device back on its feet (the 1: without a message)
            // and the same frames are offered again. Anything else, or a
            // device that keeps failing, ends this sound and no other.
            patience -= 1;
            if patience == 0 || unsafe { (alsa.recover)(pcm, written as c_int, 1) } < 0 {
                break;
            }
        }
        if frames.len() < 2 {
            unsafe { (alsa.drain)(pcm) };
        }
        unsafe { (alsa.close)(pcm) };
    }

    fn play_to_the_end(id: u32, device: &CStr, asked: Instant) {
        let Some(alsa) = LIBRARY.get_or_init(Alsa::load) else {
            GIVEN_UP.store(true, Ordering::Relaxed);
            return;
        };
        // The samples start at an even offset of their allocation.
        let Some(frames) = wav(id).and_then(|wav| wav.get(WAV_HEADER_BYTES..)) else {
            return;
        };
        let pcm = {
            let _alone = OPENING.lock();
            if GIVEN_UP.load(Ordering::Relaxed) || asked.elapsed() > TOO_LATE {
                return;
            }
            let Some(pcm) = open(alsa, device) else {
                GIVEN_UP.store(true, Ordering::Relaxed);
                return;
            };
            pcm
        };
        if asked.elapsed() > TOO_LATE {
            // The opening itself was the wait: a device held by another
            // program, or a sound server that had to be woken.
            unsafe { (alsa.close)(pcm) };
            return;
        }
        write(alsa, pcm, frames);
    }

    pub(super) fn play(id: u32) -> bool {
        if GIVEN_UP.load(Ordering::Relaxed) {
            return false;
        }
        // Read here, on the caller's thread, and once: the environment is
        // not something to read while another thread may be changing it.
        let device = DEVICE.get_or_init(device_name).as_c_str();
        let Some(turn) = Turn::take() else {
            // Four are playing: this one is dropped, and it is no failure.
            return true;
        };
        let asked = Instant::now();
        let thread = thread::Builder::new()
            .name("color-sound".to_owned())
            .stack_size(STACK_BYTES);
        let started = thread.spawn(move || {
            let _turn = turn;
            play_to_the_end(id, device, asked);
        });
        // Dropping the handle detaches the thread: nobody waits for a sound,
        // and the end of the process simply ends it. A thread that could not
        // be created has given its turn back with the closure.
        started.is_ok()
    }
}

#[cfg(target_os = "android")]
use aaudio::play;

/// What the player of Android does to the samples, apart from AAudio: here,
/// where the tests of every system reach it.
#[cfg_attr(not(any(target_os = "android", test)), allow(dead_code))]
mod mixing {
    use super::{RATE, WAV_HEADER_BYTES};
    use std::ptr;
    use std::sync::atomic::{AtomicBool, AtomicPtr, AtomicUsize, Ordering};
    use std::time::{Duration, Instant};

    /// The samples of a WAV file of the core, read as numbers from -1 to 1
    /// and brought from RATE to `rate` frames a second by drawing a straight
    /// line between two neighbours: the sounds of Color are short, and their
    /// highest partials stay far below what such a line blurs. None for a
    /// rate outside what a device plays.
    pub(super) fn ready_at(wav: &[u8], rate: u32) -> Option<Vec<f32>> {
        if !(8_000..=192_000).contains(&rate) {
            return None;
        }
        let samples: Vec<f32> = wav
            .get(WAV_HEADER_BYTES..)?
            .as_chunks::<2>()
            .0
            .iter()
            .map(|&pair| f32::from(i16::from_le_bytes(pair)) / 32_768.0)
            .collect();
        if samples.is_empty() {
            return Some(samples);
        }
        if rate == RATE {
            return Some(samples);
        }
        let length = (samples.len() as u64 * u64::from(rate)).div_ceil(u64::from(RATE)) as usize;
        let mut out = Vec::new();
        out.try_reserve_exact(length).ok()?;
        let last = samples.len() - 1;
        for frame in 0..length {
            // The place of this frame among the samples, as a whole number
            // of samples and a fraction of one, computed without rounding.
            let numerator = frame as u64 * u64::from(RATE);
            let at = (numerator / u64::from(rate)) as usize;
            let fraction = (numerator % u64::from(rate)) as f32 / rate as f32;
            let here = samples[at.min(last)];
            let next = samples[(at + 1).min(last)];
            out.push(here + (next - here) * fraction);
        }
        Some(out)
    }

    /// Adds `frames` frames of `samples`, from `position`, to every one of
    /// the `channels` of `out`. Returns the position after them.
    pub(super) fn mix_into(
        out: &mut [f32],
        channels: usize,
        samples: &[f32],
        position: usize,
    ) -> usize {
        let channels = channels.max(1);
        let frames = out.len() / channels;
        let Some(rest) = samples.get(position..) else {
            return position;
        };
        let taken = rest.len().min(frames);
        for (frame, &sample) in rest[..taken].iter().enumerate() {
            for value in &mut out[frame * channels..(frame + 1) * channels] {
                *value += sample;
            }
        }
        position + taken
    }

    /// A mix of numbers from -1 to 1 into 16-bit samples, the loud parts held
    /// at the limit rather than wrapped around.
    pub(super) fn to_i16(value: f32) -> i16 {
        (value.clamp(-1.0, 1.0) * 32_767.0) as i16
    }

    /// A sound made ready at the rate of a stream, kept for as long as the
    /// process runs.
    pub(super) struct Prepared {
        pub(super) samples: &'static [f32],
    }

    /// One place among the sounds that play: its sound and where it is in
    /// it. Taken by the thread of the sounds, which writes the sound and the
    /// position and sets `playing` last; given back by the callback, which
    /// clears `playing` after its last reading. The sound is one pointer, so
    /// that the samples of one sound are never read with the length of
    /// another.
    pub(super) struct Voice {
        sound: AtomicPtr<Prepared>,
        position: AtomicUsize,
        playing: AtomicBool,
    }

    impl Voice {
        pub(super) const fn new() -> Self {
            Self {
                sound: AtomicPtr::new(ptr::null_mut()),
                position: AtomicUsize::new(0),
                playing: AtomicBool::new(false),
            }
        }

        /// Plays `sound` from its start, unless the voice plays one already.
        pub(super) fn start(&self, sound: &'static Prepared) -> bool {
            if self.playing() {
                return false;
            }
            self.sound
                .store(ptr::from_ref(sound).cast_mut(), Ordering::Relaxed);
            self.position.store(0, Ordering::Relaxed);
            self.playing.store(true, Ordering::Release);
            true
        }

        pub(super) fn playing(&self) -> bool {
            self.playing.load(Ordering::Acquire)
        }

        pub(super) fn stop(&self) {
            self.playing.store(false, Ordering::Release);
        }
    }

    /// The frames that a stream asks for, in its format.
    pub(super) enum Output<'a> {
        Float(&'a mut [f32]),
        Short(&'a mut [i16]),
    }

    /// The voices that play, mixed into `out`: `channels` values a frame,
    /// as many whole frames as `out` holds. Advances them, and gives back
    /// those that end. Takes no lock and asks for no memory: the frames are
    /// mixed in pieces, on the stack.
    pub(super) fn fill(voices: &[Voice], channels: usize, mut out: Output<'_>) {
        const PIECE: usize = 1_024;
        let channels = channels.clamp(1, 8);
        let length = match &out {
            Output::Float(values) => values.len(),
            Output::Short(values) => values.len(),
        };
        let total = length / channels * channels;
        let mut done = 0;
        while done < total {
            // Whole frames in each piece.
            let count = (total - done).min(PIECE / channels * channels);
            let mut mix = [0f32; PIECE];
            let mix = &mut mix[..count];
            for voice in voices {
                if !voice.playing() {
                    continue;
                }
                let sound = voice.sound.load(Ordering::Relaxed);
                // Written by `start`, from a sound that lives as long as the
                // process, before `playing`.
                let Some(sound) = (unsafe { sound.as_ref() }) else {
                    voice.stop();
                    continue;
                };
                let position = voice.position.load(Ordering::Relaxed);
                let after = mix_into(mix, channels, sound.samples, position);
                voice.position.store(after, Ordering::Relaxed);
                if after >= sound.samples.len() {
                    voice.stop();
                }
            }
            match &mut out {
                Output::Float(values) => {
                    for (value, &mixed) in values[done..done + count].iter_mut().zip(mix.iter()) {
                        *value = mixed.clamp(-1.0, 1.0);
                    }
                }
                Output::Short(values) => {
                    for (value, &mixed) in values[done..done + count].iter_mut().zip(mix.iter()) {
                        *value = to_i16(mixed);
                    }
                }
            }
            done += count;
        }
    }

    /// After this long without a sound asked for, and none playing, the
    /// stream is closed.
    pub(super) const SILENCE: Duration = Duration::from_secs(3);
    /// A stream that has not called back for this long while sounds play is
    /// taken for lost: no sound of Color lasts a second.
    pub(super) const STALL: Duration = Duration::from_secs(1);

    /// Whether the thread of the sounds closes its stream: the system took
    /// it away (`lost`), it stopped calling back while sounds play, or no
    /// sound was asked for during SILENCE and none plays.
    pub(super) fn closes(
        now: Instant,
        last_asked: Option<Instant>,
        playing: bool,
        lost: bool,
        last_callback: Instant,
    ) -> bool {
        if lost {
            return true;
        }
        if playing {
            return now.saturating_duration_since(last_callback) >= STALL;
        }
        last_asked.is_none_or(|asked| now.saturating_duration_since(asked) >= SILENCE)
    }
}

/// AAudio of the NDK (Android 8 and later), opened with dlopen (P-02 of the
/// retrospective of October 2026, reworked after its review). One thread of
/// the core, for the life of the process, does everything AAudio asks for:
/// it opens one output stream at low latency when a sound is asked for,
/// gives each sound made ready at the rate of the device to one of four
/// voices, and closes the stream three seconds after the last sound, or as
/// soon as the system takes it away or it stops calling back. The stream's
/// callback mixes the voices. The caller of `play` only hands its sound
/// over: no binder call, no conversion of a sound, no wait on its thread,
/// which is the thread of the interface. A stream that cannot be opened
/// costs the sounds asked for meanwhile, and the next one tries again half a
/// second later at the soonest. A telephone without AAudio is silent, never
/// stopped.
#[cfg(target_os = "android")]
mod aaudio {
    use super::mixing::{closes, fill, ready_at, Output, Prepared, Voice};
    use super::{wav, SOUNDS};
    use std::ffi::{c_char, c_int, c_void, CStr};
    use std::sync::atomic::{AtomicBool, AtomicPtr, AtomicU32, AtomicU64, Ordering};
    use std::sync::{Condvar, Mutex, OnceLock};
    use std::time::{Duration, Instant};
    use std::{mem, ptr, thread};

    extern "C" {
        fn dlopen(filename: *const c_char, flags: c_int) -> *mut c_void;
        fn dlsym(handle: *mut c_void, symbol: *const c_char) -> *mut c_void;
    }
    /// `<dlfcn.h>` of bionic: RTLD_NOW is 2 on 64-bit systems, 0 on 32-bit.
    #[cfg(target_pointer_width = "64")]
    const RTLD_NOW: c_int = 2;
    #[cfg(not(target_pointer_width = "64"))]
    const RTLD_NOW: c_int = 0;

    // `<aaudio/AAudio.h>`.
    const AAUDIO_OK: i32 = 0;
    const AAUDIO_DIRECTION_OUTPUT: i32 = 0;
    const AAUDIO_FORMAT_PCM_I16: i32 = 1;
    const AAUDIO_FORMAT_PCM_FLOAT: i32 = 2;
    const AAUDIO_SHARING_MODE_SHARED: i32 = 1;
    const AAUDIO_PERFORMANCE_MODE_LOW_LATENCY: i32 = 12;
    const AAUDIO_CALLBACK_RESULT_CONTINUE: i32 = 0;
    const AAUDIO_STREAM_STATE_UNINITIALIZED: i32 = 0;
    const AAUDIO_STREAM_STATE_STOPPING: i32 = 9;

    type Builder = c_void;
    type Stream = c_void;
    type DataCallback = unsafe extern "C" fn(*mut Stream, *mut c_void, *mut c_void, i32) -> i32;
    type ErrorCallback = unsafe extern "C" fn(*mut Stream, *mut c_void, i32);
    type CreateBuilder = unsafe extern "C" fn(*mut *mut Builder) -> i32;
    type SetInt = unsafe extern "C" fn(*mut Builder, i32);
    type SetDataCallback = unsafe extern "C" fn(*mut Builder, Option<DataCallback>, *mut c_void);
    type SetErrorCallback = unsafe extern "C" fn(*mut Builder, Option<ErrorCallback>, *mut c_void);
    type OpenStream = unsafe extern "C" fn(*mut Builder, *mut *mut Stream) -> i32;
    type DeleteBuilder = unsafe extern "C" fn(*mut Builder) -> i32;
    type StreamCall = unsafe extern "C" fn(*mut Stream) -> i32;
    type WaitForStateChange = unsafe extern "C" fn(*mut Stream, i32, *mut i32, i64) -> i32;

    /// The functions of libaaudio that the player takes.
    struct AAudio {
        create_builder: CreateBuilder,
        set_direction: SetInt,
        set_format: SetInt,
        set_channel_count: SetInt,
        set_sharing_mode: SetInt,
        set_performance_mode: SetInt,
        set_data_callback: SetDataCallback,
        set_error_callback: SetErrorCallback,
        open_stream: OpenStream,
        delete_builder: DeleteBuilder,
        request_start: StreamCall,
        request_stop: StreamCall,
        wait_for_state_change: WaitForStateChange,
        close: StreamCall,
        sample_rate: StreamCall,
        format: StreamCall,
        channel_count: StreamCall,
    }

    /// Sounds that play at the same time; a fifth is dropped.
    const VOICES: usize = 4;
    /// While a stream is open, the thread looks at it this often.
    const LOOK: Duration = Duration::from_millis(100);
    /// After a stream that could not be opened, the next try waits this long.
    const PATIENCE: Duration = Duration::from_millis(500);
    /// How long a stop is awaited before the stream is closed anyway.
    const STOPPING_NANOS: i64 = 100_000_000;
    /// Some versions of Android still call back a moment after a stop; Oboe
    /// waits as long before it closes a stream.
    const BEFORE_CLOSE: Duration = Duration::from_millis(10);
    /// In a layout, the flag of a stream of 16-bit samples.
    const SHORT: u32 = 1 << 8;

    static VOICE: [Voice; VOICES] = [const { Voice::new() }; VOICES];
    /// The layout of the last two streams, each read by its own callback
    /// only: its channels, and SHORT for 16-bit samples. A stream that still
    /// calls back a moment after the next one opened reads its own.
    static LAYOUT: [AtomicU32; 2] = [const { AtomicU32::new(1) }; 2];
    /// The open stream, whose loss alone counts, and that loss.
    static CURRENT: AtomicPtr<Stream> = AtomicPtr::new(ptr::null_mut());
    static LOST: AtomicBool = AtomicBool::new(false);
    /// Every call of a callback: a stream that stopped calling back is seen.
    static CALLBACKS: AtomicU64 = AtomicU64::new(0);

    static LIBRARY: OnceLock<Option<AAudio>> = OnceLock::new();

    /// What the caller hands to the thread of the sounds.
    struct Asked {
        sounds: Vec<u32>,
        /// When the last sound was asked for.
        last: Option<Instant>,
        /// Whether the thread runs.
        running: bool,
    }

    static ASKED: Mutex<Asked> = Mutex::new(Asked {
        sounds: Vec::new(),
        last: None,
        running: false,
    });
    static WAKE: Condvar = Condvar::new();

    /// The stream, while it is open: the thread of the sounds alone has it.
    struct Open {
        stream: *mut Stream,
        rate: u32,
    }

    impl AAudio {
        fn load() -> Option<Self> {
            // Never closed: a stream may be open until the process ends.
            let library = unsafe { dlopen(c"libaaudio.so".as_ptr(), RTLD_NOW) };
            if library.is_null() {
                return None;
            }
            let find = |name: &CStr| {
                let symbol = unsafe { dlsym(library, name.as_ptr()) };
                (!symbol.is_null()).then_some(symbol)
            };
            // The addresses are those of functions with exactly these C
            // signatures.
            unsafe {
                Some(Self {
                    create_builder: mem::transmute::<*mut c_void, CreateBuilder>(find(
                        c"AAudio_createStreamBuilder",
                    )?),
                    set_direction: mem::transmute::<*mut c_void, SetInt>(find(
                        c"AAudioStreamBuilder_setDirection",
                    )?),
                    set_format: mem::transmute::<*mut c_void, SetInt>(find(
                        c"AAudioStreamBuilder_setFormat",
                    )?),
                    set_channel_count: mem::transmute::<*mut c_void, SetInt>(find(
                        c"AAudioStreamBuilder_setChannelCount",
                    )?),
                    set_sharing_mode: mem::transmute::<*mut c_void, SetInt>(find(
                        c"AAudioStreamBuilder_setSharingMode",
                    )?),
                    set_performance_mode: mem::transmute::<*mut c_void, SetInt>(find(
                        c"AAudioStreamBuilder_setPerformanceMode",
                    )?),
                    set_data_callback: mem::transmute::<*mut c_void, SetDataCallback>(find(
                        c"AAudioStreamBuilder_setDataCallback",
                    )?),
                    set_error_callback: mem::transmute::<*mut c_void, SetErrorCallback>(find(
                        c"AAudioStreamBuilder_setErrorCallback",
                    )?),
                    open_stream: mem::transmute::<*mut c_void, OpenStream>(find(
                        c"AAudioStreamBuilder_openStream",
                    )?),
                    delete_builder: mem::transmute::<*mut c_void, DeleteBuilder>(find(
                        c"AAudioStreamBuilder_delete",
                    )?),
                    request_start: mem::transmute::<*mut c_void, StreamCall>(find(
                        c"AAudioStream_requestStart",
                    )?),
                    request_stop: mem::transmute::<*mut c_void, StreamCall>(find(
                        c"AAudioStream_requestStop",
                    )?),
                    wait_for_state_change: mem::transmute::<*mut c_void, WaitForStateChange>(find(
                        c"AAudioStream_waitForStateChange",
                    )?),
                    close: mem::transmute::<*mut c_void, StreamCall>(find(c"AAudioStream_close")?),
                    sample_rate: mem::transmute::<*mut c_void, StreamCall>(find(
                        c"AAudioStream_getSampleRate",
                    )?),
                    format: mem::transmute::<*mut c_void, StreamCall>(find(
                        c"AAudioStream_getFormat",
                    )?),
                    channel_count: mem::transmute::<*mut c_void, StreamCall>(find(
                        c"AAudioStream_getChannelCount",
                    )?),
                })
            }
        }

        /// A started stream at the rate of the device, its callback mixing
        /// the voices with the layout of `slot`, or None.
        fn open(&self, slot: usize) -> Option<Open> {
            // Cleared before the stream exists: its own loss is never erased.
            LOST.store(false, Ordering::Release);
            let mut builder = ptr::null_mut();
            if unsafe { (self.create_builder)(&mut builder) } != AAUDIO_OK || builder.is_null() {
                return None;
            }
            let mut stream = ptr::null_mut();
            let opened = unsafe {
                (self.set_direction)(builder, AAUDIO_DIRECTION_OUTPUT);
                (self.set_format)(builder, AAUDIO_FORMAT_PCM_FLOAT);
                (self.set_channel_count)(builder, 1);
                (self.set_sharing_mode)(builder, AAUDIO_SHARING_MODE_SHARED);
                (self.set_performance_mode)(builder, AAUDIO_PERFORMANCE_MODE_LOW_LATENCY);
                // The slot of its layout, handed back to the callback.
                (self.set_data_callback)(builder, Some(render), slot as *mut c_void);
                (self.set_error_callback)(builder, Some(lost), ptr::null_mut());
                let opened = (self.open_stream)(builder, &mut stream);
                (self.delete_builder)(builder);
                opened
            };
            if opened != AAUDIO_OK || stream.is_null() {
                return None;
            }
            CURRENT.store(stream, Ordering::Release);
            let rate = unsafe { (self.sample_rate)(stream) };
            let format = unsafe { (self.format)(stream) };
            let channels = unsafe { (self.channel_count)(stream) };
            let usable = (8_000..=192_000).contains(&rate)
                && (1..=8).contains(&channels)
                && (format == AAUDIO_FORMAT_PCM_FLOAT || format == AAUDIO_FORMAT_PCM_I16);
            // Written before the callback can run: it starts with the stream.
            let short = if format == AAUDIO_FORMAT_PCM_I16 {
                SHORT
            } else {
                0
            };
            LAYOUT[slot].store(channels as u32 | short, Ordering::Release);
            if !usable || unsafe { (self.request_start)(stream) } != AAUDIO_OK {
                CURRENT.store(ptr::null_mut(), Ordering::Release);
                unsafe { (self.close)(stream) };
                return None;
            }
            Some(Open {
                stream,
                rate: rate as u32,
            })
        }

        /// Stops the stream, waits until it has stopped and a moment more,
        /// closes it, and gives every voice back.
        fn shut(&self, open: Open) {
            CURRENT.store(ptr::null_mut(), Ordering::Release);
            unsafe {
                // requestStop only asks: the stream is stopping, then stopped.
                if (self.request_stop)(open.stream) == AAUDIO_OK {
                    let mut next = AAUDIO_STREAM_STATE_UNINITIALIZED;
                    (self.wait_for_state_change)(
                        open.stream,
                        AAUDIO_STREAM_STATE_STOPPING,
                        &mut next,
                        STOPPING_NANOS,
                    );
                }
            }
            thread::sleep(BEFORE_CLOSE);
            unsafe { (self.close)(open.stream) };
            for voice in &VOICE {
                voice.stop();
            }
        }
    }

    /// The callback of a stream, on a thread of AAudio: the voices that
    /// play, mixed into the frames asked for, in the layout of its own
    /// stream (`user` is its slot).
    unsafe extern "C" fn render(
        _stream: *mut Stream,
        user: *mut c_void,
        audio: *mut c_void,
        frames: i32,
    ) -> i32 {
        CALLBACKS.fetch_add(1, Ordering::Relaxed);
        if audio.is_null() || frames <= 0 {
            return AAUDIO_CALLBACK_RESULT_CONTINUE;
        }
        let layout = LAYOUT[user as usize % 2].load(Ordering::Acquire);
        let channels = ((layout & 0xff) as usize).clamp(1, 8);
        let total = frames as usize * channels;
        // AAudio hands `frames` frames of its stream's layout.
        let out = if layout & SHORT != 0 {
            Output::Short(unsafe { std::slice::from_raw_parts_mut(audio.cast::<i16>(), total) })
        } else {
            Output::Float(unsafe { std::slice::from_raw_parts_mut(audio.cast::<f32>(), total) })
        };
        fill(&VOICE, channels, out);
        AAUDIO_CALLBACK_RESULT_CONTINUE
    }

    /// Called by AAudio, on a thread of its own, when a stream is lost: the
    /// thread of the sounds closes it, as AAudio asks.
    unsafe extern "C" fn lost(stream: *mut Stream, _user: *mut c_void, _error: i32) {
        if stream == CURRENT.load(Ordering::Acquire) {
            LOST.store(true, Ordering::Release);
        }
    }

    /// Sound `id` ready at `rate`, made once, kept for as long as the process
    /// runs: a few hundred kilobytes, and another set only when the device
    /// changes rate (a headset plugged in).
    fn prepared(
        ready: &mut Vec<(u32, u32, &'static Prepared)>,
        id: u32,
        rate: u32,
    ) -> Option<&'static Prepared> {
        if let Some(&(_, _, sound)) = ready.iter().find(|(r, i, _)| *r == rate && *i == id) {
            return Some(sound);
        }
        // Every sound at eight rates: a guard, never reached; past it a sound
        // is dropped rather than made again.
        if ready.len() >= SOUNDS.len() * 8 {
            return None;
        }
        let samples: &'static [f32] = Vec::leak(ready_at(wav(id)?, rate)?);
        let sound: &'static Prepared = Box::leak(Box::new(Prepared { samples }));
        ready.push((rate, id, sound));
        Some(sound)
    }

    /// The thread of the sounds.
    fn run(aaudio: &'static AAudio) {
        let mut open: Option<Open> = None;
        let mut retry_at: Option<Instant> = None;
        let mut openings = 0usize;
        let mut ready = Vec::new();
        let mut callbacks = 0u64;
        let mut called_back = Instant::now();
        loop {
            let (sounds, last) = {
                let Ok(mut asked) = ASKED.lock() else {
                    return;
                };
                // Closed and nothing asked for: the thread sleeps.
                while asked.sounds.is_empty() && open.is_none() {
                    asked = match WAKE.wait(asked) {
                        Ok(asked) => asked,
                        Err(_) => return,
                    };
                }
                if asked.sounds.is_empty() {
                    asked = match WAKE.wait_timeout(asked, LOOK) {
                        Ok((asked, _)) => asked,
                        Err(_) => return,
                    };
                }
                (mem::take(&mut asked.sounds), asked.last)
            };
            if !sounds.is_empty()
                && open.is_none()
                && retry_at.is_none_or(|at| Instant::now() >= at)
            {
                match aaudio.open(openings % 2) {
                    Some(stream) => {
                        open = Some(stream);
                        openings = openings.wrapping_add(1);
                        retry_at = None;
                        callbacks = CALLBACKS.load(Ordering::Relaxed);
                        called_back = Instant::now();
                    }
                    None => retry_at = Some(Instant::now() + PATIENCE),
                }
            }
            let Some(rate) = open.as_ref().map(|stream| stream.rate) else {
                // No stream: these sounds are lost, not the sounds.
                continue;
            };
            for id in sounds {
                if let Some(sound) = prepared(&mut ready, id, rate) {
                    // Four playing: this one is dropped, and it is no failure.
                    let _ = VOICE.iter().any(|voice| voice.start(sound));
                }
            }
            let now = Instant::now();
            let count = CALLBACKS.load(Ordering::Relaxed);
            if count != callbacks {
                callbacks = count;
                called_back = now;
            }
            let playing = VOICE.iter().any(Voice::playing);
            if closes(
                now,
                last,
                playing,
                LOST.load(Ordering::Acquire),
                called_back,
            ) {
                if let Some(stream) = open.take() {
                    aaudio.shut(stream);
                }
            }
        }
    }

    pub(super) fn play(id: u32) -> bool {
        let Some(aaudio) = LIBRARY.get_or_init(AAudio::load).as_ref() else {
            // No AAudio on this telephone: nothing here plays sounds.
            return false;
        };
        // From here on a sound that does not start is that sound lost, not
        // the end of the sounds: the next one tries again.
        let Ok(mut asked) = ASKED.lock() else {
            return true;
        };
        if !asked.running {
            // AAudio's own code runs on this thread: a stack of its own size.
            asked.running = thread::Builder::new()
                .name("color-sound".to_owned())
                .stack_size(256 * 1024)
                .spawn(move || run(aaudio))
                .is_ok();
            if !asked.running {
                return true;
            }
        }
        if asked.sounds.len() < VOICES {
            asked.sounds.push(id);
        }
        asked.last = Some(Instant::now());
        drop(asked);
        WAKE.notify_one();
        true
    }
}

#[cfg(test)]
mod tests;
