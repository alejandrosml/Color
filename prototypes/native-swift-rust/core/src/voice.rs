//! « Color parle » (Color 1.5): the voice of the device says a few words —
//! the name of a tool, an advice, the card of an animal — for a child who
//! does not read yet.
//!
//! The voice is the one of the system, never one of Color's, and nothing
//! leaves the device. It is reached from here where the interface has no
//! voice of its own to ask: SAPI on Windows, Speech Dispatcher on Linux
//! (libspeechd.so.2, loaded at run time). Elsewhere (macOS, iOS, Android)
//! the runner of the application speaks, in Swift or in Kotlin.
//!
//! One thread owns the voice from the first request to the end of the
//! process: opening it can take a second, and the caller never waits for
//! it, save in [`ep_voice_ready`], which is made to be asked from another
//! isolate. What is said last is what matters: a new sentence cuts the one
//! before.
use super::*;

/// Answers of the functions below.
#[cfg_attr(not(any(target_os = "linux", windows)), allow(dead_code))]
const DONE: i32 = 0;
#[cfg_attr(any(target_os = "linux", windows), allow(dead_code))]
const NO_VOICE_HERE: i32 = 1;
#[cfg_attr(not(any(target_os = "linux", windows)), allow(dead_code))]
const NO_VOICE: i32 = 2;

/// Longest text said at once, in bytes of UTF-8: the longest card of the
/// decors is under a quarter of it.
const MAX_TEXT_BYTES: usize = 4096;

/// The languages a voice is asked for, by their number for the interface.
/// Never reordered: a language is appended.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Language {
    /// The code Speech Dispatcher knows.
    #[cfg_attr(not(target_os = "linux"), allow(dead_code))]
    code: &'static CStr,
    /// The numbers Windows gives its variants, in hexadecimal, the first
    /// one preferred.
    #[cfg_attr(not(windows), allow(dead_code))]
    windows: &'static [&'static str],
}

static LANGUAGES: [Language; 13] = [
    Language {
        code: c"fr",
        windows: &["40C", "C0C", "80C", "100C"],
    },
    Language {
        code: c"en",
        windows: &["809", "409", "C09", "1009"],
    },
    Language {
        code: c"es",
        windows: &["C0A", "40A", "80A"],
    },
    Language {
        code: c"pt",
        windows: &["816", "416"],
    },
    Language {
        code: c"de",
        windows: &["407", "C07", "807"],
    },
    Language {
        code: c"it",
        windows: &["410", "810"],
    },
    Language {
        code: c"nl",
        windows: &["413", "813"],
    },
    Language {
        code: c"pt-BR",
        windows: &["416", "816"],
    },
    Language {
        code: c"ru",
        windows: &["419"],
    },
    Language {
        code: c"ja",
        windows: &["411"],
    },
    Language {
        code: c"ko",
        windows: &["412"],
    },
    // Two ways to write one language: the voices of Beijing and of Taipei
    // read both. That of Hong Kong, C04, speaks Cantonese.
    Language {
        code: c"zh",
        windows: &["804", "404", "1004"],
    },
    Language {
        code: c"zh",
        windows: &["404", "804", "1004"],
    },
];

/// Whether the voice of this system can say something in `language` (0
/// French, 1 English, 2 Spanish, 3 Portuguese of Portugal, 4 German, 5
/// Italian, 6 Dutch, 7 Portuguese of Brazil, 8 Russian, 9 Japanese, 10
/// Korean, 11 and 12 Chinese, in simplified and traditional characters): 0
/// it can, 1 the core has
/// no voice on this system (the caller asks the application's runner), 2
/// there is none in that language, -1 unknown language. Opens the voice the
/// first time, which can take a second: never from the thread of the
/// interface.
#[no_mangle]
pub extern "C" fn ep_voice_ready(language: u32) -> i32 {
    let Some(language) = LANGUAGES.get(language as usize) else {
        return INVALID;
    };
    system::ready(language)
}

/// Says `length` bytes of UTF-8 at `text` in `language`, in place of what
/// was being said, and returns at once: 0 handed to the voice, 1 no voice in
/// the core on this system, -1 for an unknown language, a NULL, empty, too
/// long or damaged text.
///
/// # Safety
/// `text` points to `length` readable bytes, or is NULL.
#[no_mangle]
pub unsafe extern "C" fn ep_voice_say(language: u32, text: *const u8, length: usize) -> i32 {
    let Some(language) = LANGUAGES.get(language as usize) else {
        return INVALID;
    };
    if text.is_null() || length == 0 || length > MAX_TEXT_BYTES {
        return INVALID;
    }
    // The caller promises these bytes.
    let bytes = unsafe { slice::from_raw_parts(text, length) };
    let Ok(text) = std::str::from_utf8(bytes) else {
        return INVALID;
    };
    system::say(language, spoken(text))
}

/// Stops the sentence being said, if there is one.
#[no_mangle]
pub extern "C" fn ep_voice_stop() {
    system::stop();
}

/// The text a voice is given: on one line, without what no voice says.
fn spoken(text: &str) -> String {
    let mut out = String::with_capacity(text.len());
    for word in text.split(|c: char| c.is_whitespace() || c.is_control()) {
        if word.is_empty() {
            continue;
        }
        if !out.is_empty() {
            out.push(' ');
        }
        out.push_str(word);
    }
    out
}

/// macOS, iOS, Android: the runner speaks.
#[cfg(not(any(target_os = "linux", windows)))]
mod system {
    use super::{Language, NO_VOICE_HERE};
    pub(super) fn ready(_language: &'static Language) -> i32 {
        NO_VOICE_HERE
    }
    pub(super) fn say(_language: &'static Language, _text: String) -> i32 {
        NO_VOICE_HERE
    }
    pub(super) fn stop() {}
}

#[cfg(any(target_os = "linux", windows))]
mod system {
    use super::{Language, DONE, NO_VOICE};
    use std::sync::atomic::{AtomicBool, Ordering};
    use std::sync::mpsc::{channel, Receiver, Sender};
    use std::sync::{Mutex, OnceLock};
    use std::thread;
    use std::time::Duration;

    #[cfg(target_os = "linux")]
    use super::dispatcher::Voice;
    #[cfg(windows)]
    use super::sapi::Voice;

    /// The caller of [`ready`] waits no longer than this for a voice that
    /// does not open.
    const PATIENCE: Duration = Duration::from_secs(6);
    const STACK_BYTES: usize = 512 * 1024;

    enum Order {
        Ready(&'static Language, Sender<bool>),
        Say(&'static Language, String),
        Stop,
    }

    /// The thread of the voice; None when it could not start.
    static SPEAKER: OnceLock<Option<Mutex<Sender<Order>>>> = OnceLock::new();
    /// Nothing was ever said: nothing to stop, and no thread to start for it.
    static SPOKE: AtomicBool = AtomicBool::new(false);

    fn send(order: Order) -> bool {
        let speaker = SPEAKER.get_or_init(|| {
            let (sender, orders) = channel();
            thread::Builder::new()
                .name("color-voix".to_owned())
                .stack_size(STACK_BYTES)
                .spawn(move || serve(&orders))
                .ok()
                .map(|_| Mutex::new(sender))
        });
        let Some(Ok(speaker)) = speaker.as_ref().map(Mutex::lock) else {
            return false;
        };
        speaker.send(order).is_ok()
    }

    fn serve(orders: &Receiver<Order>) {
        let mut voice = Voice::open();
        while let Ok(first) = orders.recv() {
            // Only the last sentence of those that wait is said: a child who
            // presses five buttons in a second hears the fifth.
            let mut last = None;
            for order in std::iter::once(first).chain(orders.try_iter()) {
                match order {
                    Order::Ready(language, answer) => {
                        // A voice installed since, or a service that was
                        // not there yet.
                        if voice.is_none() {
                            voice = Voice::open();
                        }
                        let can = voice.as_ref().is_some_and(|voice| voice.speaks(language));
                        // The caller may have stopped waiting.
                        let _ = answer.send(can);
                    }
                    other => last = Some(other),
                }
            }
            let Some(voice) = &voice else { continue };
            match last {
                Some(Order::Say(language, text)) => voice.say(language, &text),
                Some(Order::Stop) => voice.stop(),
                _ => {}
            }
        }
    }

    pub(super) fn ready(language: &'static Language) -> i32 {
        let (sender, answer) = channel();
        if send(Order::Ready(language, sender)) && answer.recv_timeout(PATIENCE) == Ok(true) {
            DONE
        } else {
            NO_VOICE
        }
    }

    pub(super) fn say(language: &'static Language, text: String) -> i32 {
        SPOKE.store(true, Ordering::Relaxed);
        if text.is_empty() || send(Order::Say(language, text)) {
            DONE
        } else {
            NO_VOICE
        }
    }

    pub(super) fn stop() {
        if SPOKE.load(Ordering::Relaxed) {
            send(Order::Stop);
        }
    }
}

/// Speech Dispatcher, the voice of Linux desktops: a small library that
/// talks to a service of the session, which it starts when it is not there.
#[cfg(target_os = "linux")]
mod dispatcher {
    use super::Language;
    use std::cell::RefCell;
    use std::ffi::{c_char, c_int, c_void, CStr, CString};
    use std::{mem, ptr};

    extern "C" {
        fn dlopen(filename: *const c_char, flags: c_int) -> *mut c_void;
        fn dlsym(handle: *mut c_void, symbol: *const c_char) -> *mut c_void;
    }
    const RTLD_NOW: c_int = 2;

    // `<speech-dispatcher/libspeechd.h>`.
    type Connection = c_void;
    type Open =
        unsafe extern "C" fn(*const c_char, *const c_char, *const c_char, c_int) -> *mut Connection;
    type Say = unsafe extern "C" fn(*mut Connection, c_int, *const c_char) -> c_int;
    type SetText = unsafe extern "C" fn(*mut Connection, *const c_char) -> c_int;
    type SetNumber = unsafe extern "C" fn(*mut Connection, c_int) -> c_int;
    type Plain = unsafe extern "C" fn(*mut Connection) -> c_int;
    type List = unsafe extern "C" fn(*mut Connection) -> *mut *mut Described;
    type Free = unsafe extern "C" fn(*mut *mut Described);

    /// `SPDVoice`: three texts, that of the language in the middle.
    #[repr(C)]
    struct Described {
        _name: *const c_char,
        language: *const c_char,
        _variant: *const c_char,
    }
    /// More voices than any service has: a list without its end is not read
    /// for ever. espeak-ng gives 13 000 of them, one for each of its tones.
    const MOST_VOICES: usize = 200_000;

    const SPD_MODE_SINGLE: c_int = 0;
    /// Cut by the next one: a sentence that answers a gesture.
    const SPD_TEXT: c_int = 3;
    /// From -100 to 100: a little slower than the service's own.
    const RATE: c_int = -15;

    pub(super) struct Voice {
        connection: *mut Connection,
        say: Say,
        language: SetText,
        cancel: Plain,
        list: List,
        free: Option<Free>,
        /// The languages of the voices, as the service names them.
        languages: RefCell<Vec<CString>>,
    }

    impl Voice {
        pub(super) fn open() -> Option<Self> {
            // Never closed: the voice serves until the process ends.
            let library = unsafe { dlopen(c"libspeechd.so.2".as_ptr(), RTLD_NOW) };
            if library.is_null() {
                return None;
            }
            let find = |name: &CStr| {
                let symbol = unsafe { dlsym(library, name.as_ptr()) };
                (!symbol.is_null()).then_some(symbol)
            };
            // The addresses are those of functions with these C signatures.
            let (open, rate, voice) = unsafe {
                (
                    mem::transmute::<*mut c_void, Open>(find(c"spd_open")?),
                    mem::transmute::<*mut c_void, SetNumber>(find(c"spd_set_voice_rate")?),
                    Self {
                        connection: ptr::null_mut(),
                        say: mem::transmute::<*mut c_void, Say>(find(c"spd_say")?),
                        language: mem::transmute::<*mut c_void, SetText>(find(
                            c"spd_set_language",
                        )?),
                        cancel: mem::transmute::<*mut c_void, Plain>(find(c"spd_cancel")?),
                        list: mem::transmute::<*mut c_void, List>(find(
                            c"spd_list_synthesis_voices",
                        )?),
                        // Not there in the older ones.
                        free: find(c"free_spd_voices")
                            .map(|free| mem::transmute::<*mut c_void, Free>(free)),
                        languages: RefCell::default(),
                    },
                )
            };
            let connection = unsafe {
                open(
                    c"color".as_ptr(),
                    c"main".as_ptr(),
                    ptr::null(),
                    SPD_MODE_SINGLE,
                )
            };
            if connection.is_null() {
                return None;
            }
            unsafe { rate(connection, RATE) };
            Some(Self {
                connection,
                ..voice
            })
        }

        /// Whether one of its voices is of this language. They are looked at
        /// again each time: `spd_set_language` says yes to any text at all.
        pub(super) fn speaks(&self, language: &Language) -> bool {
            self.look();
            best(language.code, &self.languages.borrow()).is_some()
        }

        fn look(&self) {
            let mut languages: Vec<CString> = Vec::new();
            // The service gives a list that ends with NULL, or NULL alone;
            // it is read before it is given back.
            unsafe {
                let voices = (self.list)(self.connection);
                if !voices.is_null() {
                    for index in 0..MOST_VOICES {
                        let voice = *voices.add(index);
                        if voice.is_null() {
                            break;
                        }
                        if (*voice).language.is_null() {
                            continue;
                        }
                        let language = CStr::from_ptr((*voice).language);
                        if !languages.iter().any(|known| known.as_c_str() == language) {
                            languages.push(language.to_owned());
                        }
                    }
                    if let Some(free) = self.free {
                        free(voices);
                    }
                }
            }
            self.languages.replace(languages);
        }

        pub(super) fn say(&self, language: &Language, text: &str) {
            let Ok(text) = CString::new(text) else { return };
            if self.languages.borrow().is_empty() {
                self.look();
            }
            let languages = self.languages.borrow();
            // Nothing rather than French read by an English voice.
            let Some(named) = best(language.code, &languages) else {
                return;
            };
            unsafe {
                (self.cancel)(self.connection);
                (self.language)(self.connection, named.as_ptr());
                (self.say)(self.connection, SPD_TEXT, text.as_ptr());
            }
        }

        pub(super) fn stop(&self) {
            unsafe { (self.cancel)(self.connection) };
        }
    }

    /// Among the languages that the voices `have`, the one to ask for when
    /// Color speaks `wanted`: that very one, else one of its countries, else
    /// the same language of another country. Mandarin is « zh » for some
    /// voices and « cmn » for espeak-ng; Cantonese, « yue », is another
    /// language.
    fn best<'a>(wanted: &CStr, have: &'a [CString]) -> Option<&'a CStr> {
        fn parts(name: &CStr) -> (String, String) {
            let name = name.to_string_lossy().to_lowercase().replace('_', "-");
            let (language, country) = name.split_once('-').unwrap_or((&name, ""));
            let language = if language == "cmn" { "zh" } else { language };
            (language.to_owned(), country.to_owned())
        }
        let (language, country) = parts(wanted);
        let home = if country.is_empty() {
            &language
        } else {
            &country
        };
        have.iter()
            .map(|name| (parts(name), name.as_c_str()))
            .filter(|((offered, _), _)| *offered == language)
            .min_by_key(|((_, offered), _)| match offered {
                offered if *offered == country => 0,
                offered if offered == home => 1,
                _ => 2,
            })
            .map(|(_, name)| name)
    }

    #[cfg(test)]
    mod tests {
        use super::*;

        #[test]
        fn the_voice_of_a_language_is_found_under_its_names() {
            let have: Vec<CString> = ["en-US", "pt-br", "pt", "yue", "cmn", "fr_CA", "fr-FR"]
                .iter()
                .map(|name| CString::new(*name).unwrap())
                .collect();
            let found = |wanted: &CStr| best(wanted, &have).map(|name| name.to_str().unwrap());
            assert_eq!(found(c"fr"), Some("fr-FR"));
            assert_eq!(found(c"en"), Some("en-US"));
            assert_eq!(found(c"pt"), Some("pt"));
            assert_eq!(found(c"pt-BR"), Some("pt-br"));
            assert_eq!(found(c"zh"), Some("cmn"));
            assert_eq!(found(c"ja"), None);
            assert_eq!(best(c"pt-BR", &have[2..3]), Some(c"pt"));
            assert_eq!(best(c"fr", &[]), None);
        }
    }
}

/// SAPI, the voice of Windows since Windows 7, through its COM interfaces.
#[cfg(windows)]
mod sapi {
    use super::Language;
    use std::ffi::c_void;
    use std::{mem, ptr};

    #[repr(C)]
    struct Guid(u32, u16, u16, [u8; 8]);
    const VOICE_CLASS: Guid = Guid(
        0x96749377,
        0x3391,
        0x11d2,
        [0x9e, 0xe3, 0x00, 0xc0, 0x4f, 0x79, 0x73, 0x96],
    );
    const VOICE: Guid = Guid(
        0x6c44df74,
        0x72b9,
        0x4992,
        [0xa1, 0xec, 0xef, 0x99, 0x6e, 0x04, 0x22, 0xd4],
    );
    const CATEGORY_CLASS: Guid = Guid(
        0xa910187f,
        0x0c7a,
        0x45ac,
        [0x92, 0xcc, 0x59, 0xed, 0xaf, 0xb7, 0x7b, 0x53],
    );
    const CATEGORY: Guid = Guid(
        0x2d3d3845,
        0x39af,
        0x4850,
        [0xbb, 0xf9, 0x40, 0xb4, 0x97, 0x80, 0x01, 0x1d],
    );

    #[link(name = "ole32")]
    extern "system" {
        fn CoInitializeEx(reserved: *mut c_void, model: u32) -> i32;
        fn CoCreateInstance(
            class: *const Guid,
            outer: *mut c_void,
            context: u32,
            interface: *const Guid,
            out: *mut *mut c_void,
        ) -> i32;
    }
    const COINIT_MULTITHREADED: u32 = 0;
    const CLSCTX_ALL: u32 = 0x17;

    // Flags of ISpVoice::Speak.
    const ASYNC: u32 = 1;
    const PURGE: u32 = 2;
    const NOT_XML: u32 = 16;
    /// From -10 to 10: a little slower than usual.
    const RATE: i32 = -1;

    /// Where the voices are named: those of SAPI, then those that Windows 10
    /// and 11 keep for their own applications.
    const PLACES: [&str; 2] = [
        "HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Speech\\Voices",
        "HKEY_LOCAL_MACHINE\\SOFTWARE\\Microsoft\\Speech_OneCore\\Voices",
    ];

    fn wide(text: &str) -> Vec<u16> {
        text.encode_utf16().chain([0]).collect()
    }

    /// A COM object, released with its owner.
    struct Object(*mut c_void);

    impl Object {
        fn new(class: &Guid, interface: &Guid) -> Option<Self> {
            let mut made = ptr::null_mut();
            let answer = unsafe {
                CoCreateInstance(class, ptr::null_mut(), CLSCTX_ALL, interface, &mut made)
            };
            (answer >= 0 && !made.is_null()).then_some(Self(made))
        }

        /// The method at `index` of the table of the object, whose signature
        /// is `F`: the caller names the right one (`sapi.h`).
        unsafe fn method<F: Copy>(&self, index: usize) -> F {
            const { assert!(mem::size_of::<F>() == mem::size_of::<*const c_void>()) };
            unsafe {
                let table = *self.0.cast::<*const *const c_void>();
                mem::transmute_copy(&*table.add(index))
            }
        }
    }

    impl Drop for Object {
        fn drop(&mut self) {
            type Release = unsafe extern "system" fn(*mut c_void) -> u32;
            unsafe { self.method::<Release>(2)(self.0) };
        }
    }

    type SetText = unsafe extern "system" fn(*mut c_void, *const u16, i32) -> i32;
    type EnumTokens =
        unsafe extern "system" fn(*mut c_void, *const u16, *const u16, *mut *mut c_void) -> i32;
    type Item = unsafe extern "system" fn(*mut c_void, u32, *mut *mut c_void) -> i32;
    type SetVoice = unsafe extern "system" fn(*mut c_void, *mut c_void) -> i32;
    type SetRate = unsafe extern "system" fn(*mut c_void, i32) -> i32;
    type Speak = unsafe extern "system" fn(*mut c_void, *const u16, u32, *mut u32) -> i32;

    /// The token of the first voice of one of these languages.
    fn token(language: &Language) -> Option<Object> {
        for place in PLACES {
            let category = Object::new(&CATEGORY_CLASS, &CATEGORY)?;
            let place = wide(place);
            // ISpObjectTokenCategory::SetId, without creating it.
            if unsafe { category.method::<SetText>(15)(category.0, place.as_ptr(), 0) } < 0 {
                continue;
            }
            for variant in language.windows {
                let wanted = wide(&format!("Language={variant}"));
                let mut list = ptr::null_mut();
                // ISpObjectTokenCategory::EnumTokens.
                let answer = unsafe {
                    category.method::<EnumTokens>(18)(
                        category.0,
                        wanted.as_ptr(),
                        ptr::null(),
                        &mut list,
                    )
                };
                if answer < 0 || list.is_null() {
                    continue;
                }
                let list = Object(list);
                let mut found = ptr::null_mut();
                // IEnumSpObjectTokens::Item.
                let answer = unsafe { list.method::<Item>(7)(list.0, 0, &mut found) };
                if answer >= 0 && !found.is_null() {
                    return Some(Object(found));
                }
            }
        }
        None
    }

    pub(super) struct Voice(Object);

    impl Voice {
        pub(super) fn open() -> Option<Self> {
            // Already initialised another way is as good.
            unsafe { CoInitializeEx(ptr::null_mut(), COINIT_MULTITHREADED) };
            let voice = Object::new(&VOICE_CLASS, &VOICE)?;
            // ISpVoice::SetRate.
            unsafe { voice.method::<SetRate>(28)(voice.0, RATE) };
            Some(Self(voice))
        }

        pub(super) fn speaks(&self, language: &Language) -> bool {
            token(language).is_some()
        }

        pub(super) fn say(&self, language: &Language, text: &str) {
            let Some(token) = token(language) else { return };
            let text = wide(text);
            unsafe {
                // The sentence before is cut first: a voice changes only
                // when it is silent.
                self.speak(ptr::null());
                // ISpVoice::SetVoice; the voice keeps the token itself.
                self.0.method::<SetVoice>(18)(self.0 .0, token.0);
                self.speak(text.as_ptr());
            }
        }

        pub(super) fn stop(&self) {
            unsafe { self.speak(ptr::null()) };
        }

        /// ISpVoice::Speak, which copies the text before it returns.
        unsafe fn speak(&self, text: *const u16) -> i32 {
            unsafe {
                self.0.method::<Speak>(20)(
                    self.0 .0,
                    text,
                    ASYNC | PURGE | NOT_XML,
                    ptr::null_mut(),
                )
            }
        }
    }

    #[cfg(test)]
    mod tests {
        /// On the machines of GitHub: SAPI opens, has an English voice, and
        /// takes a sentence; the machine has no loudspeaker, and an answer
        /// that says so is an answer.
        #[test]
        fn the_voice_of_windows_answers() {
            let voice = super::Voice::open().expect("SAPI");
            let english = &super::super::LANGUAGES[1];
            assert!(voice.speaks(english));
            let text = super::wide("Color");
            let answer = unsafe { voice.speak(text.as_ptr()) } as u32;
            println!("ISpVoice::Speak: {answer:#010x}");
            // S_OK, or one of the refusals of SAPI (facility 4, 0x8004xxxx):
            // no audio device.
            assert!(answer == 0 || answer >> 16 == 0x8004, "{answer:#010x}");
            voice.say(english, "Color");
            voice.stop();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn what_cannot_be_said_is_refused_and_nothing_else() {
        let say =
            |language, text: &str| unsafe { ep_voice_say(language, text.as_ptr(), text.len()) };
        assert_eq!(say(LANGUAGES.len() as u32, "Bonjour"), INVALID);
        assert_eq!(say(0, ""), INVALID);
        assert_eq!(say(0, &"a".repeat(MAX_TEXT_BYTES + 1)), INVALID);
        assert_eq!(unsafe { ep_voice_say(0, std::ptr::null(), 4) }, INVALID);
        assert_eq!(
            unsafe { ep_voice_say(0, [0xff, 0xfe].as_ptr(), 2) },
            INVALID
        );
        assert_eq!(ep_voice_ready(LANGUAGES.len() as u32), INVALID);
        // Nothing was said: nothing to stop, on any system.
        ep_voice_stop();
    }

    #[test]
    fn a_text_is_said_on_one_line() {
        assert_eq!(spoken(" Le lion\n\tdort. \u{7}"), "Le lion dort.");
        assert_eq!(spoken("\n"), "");
    }

    /// A machine without a voice says so, and is asked again without harm.
    #[test]
    fn the_answer_comes_whatever_the_machine_has() {
        for language in 0..LANGUAGES.len() as u32 {
            assert!([DONE, NO_VOICE_HERE, NO_VOICE].contains(&ep_voice_ready(language)));
        }
        let text = "Bonjour";
        let answer = unsafe { ep_voice_say(0, text.as_ptr(), text.len()) };
        assert!([DONE, NO_VOICE_HERE].contains(&answer));
        ep_voice_stop();
    }
}
