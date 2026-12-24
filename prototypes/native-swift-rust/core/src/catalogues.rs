//! The pictures of the interface and the colouring pages, as the interface
//! asks for them: read before the build from their SVG files (art.rs and
//! pages.rs, with the `svg` feature) and compiled in as they were written,
//! in `catalogues/` (R-01 of the retrospective of October 2026). The first
//! use takes no time, and the cores of the stores, built without the `svg`
//! feature, carry neither usvg nor the readers: the library is a third
//! lighter.
//!
//! - `interface.txt`: the descriptions of the pictures of the interface, the
//!   text of `ep_art_catalog`;
//! - `pages.txt`: the catalogue of the pages, the text of `ep_page_catalog`;
//! - `pages.bin`: the project (version 5) of the document of every page, in
//!   the order of their identifiers, each one after its length as four
//!   bytes, little-endian, the number of pages first, the same way;
//! - `tampons.txt`: the stamps (Color 1.5: 123 of them), the text of
//!   `ep_stamp_catalog`, which stamps.rs describes and
//!   tools/make_stamp_catalog.py writes from their files;
//! - `univers.txt`: the universes of the studio (Color 1.2), one after the
//!   other, as universes.rs describes them; `ep_universe` hands over one,
//!   `ep_universe_heads` the first two lines of all of them (Color 1.4);
//!
//! A core with the `deflate` feature — those of the stores — carries them
//! packed:
//!
//! - `univers.txt.packed` for `univers.txt`, two megabytes brought to a
//!   quarter, the first two lines of every universe apart from the rest of
//!   each one, so that Color starts without unpacking them all
//!   (`packed_universe_part`), `pages.bin.packed` for `pages.bin`, brought to two fifths,
//!   `tampons.txt.packed` for `tampons.txt`, to a third,
//!   and `interface.txt.packed` for `interface.txt` (Color 1.3: the hands
//!   of the logo and of the companion made it twice as large), and
//!   `pages.txt.packed` for `pages.txt` (Color 1.5: nineteen pages): the length
//!   of the file as four bytes, little-endian, then the file in raw DEFLATE
//!   (RFC 1951).
//!
//! That core unpacks each one once, at the first demand, and keeps it — the
//! universes, one at a time, are not kept; a core without the feature, which has no dependency, carries the files as
//! they are. The files that are read and reviewed stay the first four; a
//! test holds each packed one to its file.
//!
//! A test writes them again from the files and compares them to the byte;
//! after a change of a picture or of a page, or of how they are read:
//!
//! ```text
//! COLOR_REGENERATE_CATALOGUES=1 cargo test --offline catalogues
//! ```
use super::*;
use std::borrow::Cow;
use std::sync::OnceLock;

/// Largest SVG text accepted from a caller.
pub const MAX_SVG_BYTES: usize = 1024 * 1024;

#[cfg(not(feature = "deflate"))]
const INTERFACE: &str = include_str!("catalogues/interface.txt");
#[cfg(feature = "deflate")]
const PACKED_INTERFACE: &[u8] = include_bytes!("catalogues/interface.txt.packed");
#[cfg(not(feature = "deflate"))]
const PAGE_CATALOGUE: &str = include_str!("catalogues/pages.txt");
#[cfg(feature = "deflate")]
const PACKED_PAGE_CATALOGUE: &[u8] = include_bytes!("catalogues/pages.txt.packed");
#[cfg(not(feature = "deflate"))]
const PAGE_PROJECTS: &[u8] = include_bytes!("catalogues/pages.bin");
#[cfg(feature = "deflate")]
const PACKED_PAGE_PROJECTS: &[u8] = include_bytes!("catalogues/pages.bin.packed");
#[cfg(not(feature = "deflate"))]
const UNIVERSES: &str = include_str!("catalogues/univers.txt");
#[cfg(feature = "deflate")]
const PACKED_UNIVERSES: &[u8] = include_bytes!("catalogues/univers.txt.packed");

#[cfg(not(feature = "deflate"))]
const STAMPS: &str = include_str!("catalogues/tampons.txt");
#[cfg(feature = "deflate")]
const PACKED_STAMPS: &[u8] = include_bytes!("catalogues/tampons.txt.packed");

/// Largest catalogue a packed one may say it holds: what is compiled in is
/// known, and this bound keeps the reader from borrowing more for any
/// other bytes.
#[cfg(feature = "deflate")]
const MAX_PACKED_CATALOGUE_BYTES: usize = 16 * 1024 * 1024;

/// What a packed catalogue holds: `packed` is its length as four bytes,
/// little-endian, then that many bytes in raw DEFLATE, and nothing else.
/// None for anything else, for a length beyond the bound, and when the
/// memory for it is missing.
#[cfg(feature = "deflate")]
fn unpacked(packed: &[u8]) -> Option<Vec<u8>> {
    let (length, stream) = packed.split_first_chunk::<4>()?;
    let length = u32::from_le_bytes(*length) as usize;
    if length > MAX_PACKED_CATALOGUE_BYTES {
        return None;
    }
    let mut raw = Vec::new();
    raw.try_reserve_exact(length).ok()?;
    project_v6::inflate(stream, length, raw).ok()
}

/// The heads of the universes — their first two lines, one universe after
/// the other — and where each one begins, at its `U` line. All that Color
/// reads of them when it starts: a core with the `deflate` feature unpacks
/// the heads alone (Color 1.5), sixty kilobytes instead of two megabytes.
struct Heads {
    text: String,
    starts: Vec<usize>,
}

impl Heads {
    fn read(text: String) -> Option<Heads> {
        let mut starts = Vec::new();
        for (at, _) in text.match_indices("U ") {
            if at == 0 || text.as_bytes()[at - 1] == b'\n' {
                starts.try_reserve(1).ok()?;
                starts.push(at);
            }
        }
        Some(Heads { text, starts })
    }

    #[cfg(feature = "deflate")]
    fn of(&self, index: usize) -> Option<&str> {
        let start = *self.starts.get(index)?;
        let end = self.starts.get(index + 1).copied();
        self.text.get(start..end.unwrap_or(self.text.len()))
    }
}

/// The part number `part` of `univers.txt.packed`: first the heads, then
/// what follows the head of each universe, in their order. Each part is
/// packed alone, after its length as four bytes, little-endian.
#[cfg(feature = "deflate")]
fn packed_universe_part(part: usize) -> Option<&'static [u8]> {
    let mut rest = PACKED_UNIVERSES;
    let mut skipped = 0;
    loop {
        let (length, after) = rest.split_first_chunk::<4>()?;
        let length = u32::from_le_bytes(*length) as usize;
        if skipped == part {
            return after.get(..length);
        }
        rest = after.get(length..)?;
        skipped += 1;
    }
}

/// The heads, read at the first demand and kept for the life of the
/// process. None only when the memory for them is missing; nothing is
/// kept, and the next demand tries again.
fn universe_heads() -> Option<&'static Heads> {
    static READ: OnceLock<Heads> = OnceLock::new();
    if let Some(heads) = READ.get() {
        return Some(heads);
    }
    #[cfg(feature = "deflate")]
    let text = String::from_utf8(unpacked(packed_universe_part(0)?)?).ok()?;
    #[cfg(not(feature = "deflate"))]
    let text = heads_of(UNIVERSES)?;
    let heads = Heads::read(text)?;
    // Two threads that ask first at the same moment both read; what one of
    // them read is kept, the other released.
    Some(READ.get_or_init(|| heads))
}

/// The heads of the universes of `text`, one after the other.
#[cfg(any(test, not(feature = "deflate")))]
fn heads_of(text: &str) -> Option<String> {
    let mut heads = String::new();
    for universe in universes_in(text) {
        let head = head_of(universe);
        heads.try_reserve(head.len()).ok()?;
        heads.push_str(head);
    }
    Some(heads)
}

/// The universes of `text`, each from its `U` line to the line before the
/// next one.
#[cfg(any(test, not(feature = "deflate")))]
fn universes_in(text: &str) -> impl Iterator<Item = &str> {
    let mut rest = text;
    std::iter::from_fn(move || {
        if rest.is_empty() {
            return None;
        }
        let end = rest.find("\nU ").map_or(rest.len(), |at| at + 1);
        let (universe, after) = rest.split_at(end);
        rest = after;
        Some(universe)
    })
}

/// The text of universe `index` in `univers.txt`: from its `U` line to the
/// line before the next one. Read at each demand, and not kept: the
/// interface asks for the universe that it wears or shows, once.
fn universe_text(index: u32) -> Option<Cow<'static, str>> {
    #[cfg(not(feature = "deflate"))]
    {
        universes_in(UNIVERSES).nth(index as usize).map(Cow::from)
    }
    #[cfg(feature = "deflate")]
    {
        let head = universe_heads()?.of(index as usize)?;
        let body = unpacked(packed_universe_part((index as usize).checked_add(1)?)?)?;
        let mut text = Vec::new();
        text.try_reserve_exact(head.len() + body.len()).ok()?;
        text.extend_from_slice(head.as_bytes());
        text.extend_from_slice(&body);
        String::from_utf8(text).ok().map(Cow::from)
    }
}

/// The text of `interface.txt`. A core with the `deflate` feature unpacks
/// it at the first demand and keeps it for the life of the process; None
/// only when the memory for it is missing, and the next demand tries again.
fn interface() -> Option<&'static str> {
    #[cfg(not(feature = "deflate"))]
    {
        Some(INTERFACE)
    }
    #[cfg(feature = "deflate")]
    {
        static READ: OnceLock<String> = OnceLock::new();
        if let Some(text) = READ.get() {
            return Some(text);
        }
        let text = String::from_utf8(unpacked(PACKED_INTERFACE)?).ok()?;
        Some(READ.get_or_init(|| text))
    }
}

/// The text of `tampons.txt`, unpacked at the first demand as `interface` is.
pub(crate) fn stamp_text() -> Option<&'static str> {
    #[cfg(not(feature = "deflate"))]
    {
        Some(STAMPS)
    }
    #[cfg(feature = "deflate")]
    {
        static READ: OnceLock<String> = OnceLock::new();
        if let Some(text) = READ.get() {
            return Some(text);
        }
        let text = String::from_utf8(unpacked(PACKED_STAMPS)?).ok()?;
        Some(READ.get_or_init(|| text))
    }
}

/// The text of `pages.txt`, unpacked at the first demand as `interface` is.
fn page_text() -> Option<&'static str> {
    #[cfg(not(feature = "deflate"))]
    {
        Some(PAGE_CATALOGUE)
    }
    #[cfg(feature = "deflate")]
    {
        static READ: OnceLock<String> = OnceLock::new();
        if let Some(text) = READ.get() {
            return Some(text);
        }
        let text = String::from_utf8(unpacked(PACKED_PAGE_CATALOGUE)?).ok()?;
        Some(READ.get_or_init(|| text))
    }
}

/// The bytes of `pages.bin`. A core with the `deflate` feature unpacks them
/// at the first demand and keeps them for the life of the process; None
/// only when the memory for them is missing, and the next demand tries
/// again.
fn page_projects() -> Option<&'static [u8]> {
    #[cfg(not(feature = "deflate"))]
    {
        Some(PAGE_PROJECTS)
    }
    #[cfg(feature = "deflate")]
    {
        static READ: OnceLock<Vec<u8>> = OnceLock::new();
        if let Some(projects) = READ.get() {
            return Some(projects);
        }
        let projects = unpacked(PACKED_PAGE_PROJECTS)?;
        Some(READ.get_or_init(|| projects))
    }
}

/// The project of page `page`, as `pages.bin` holds it.
fn page_project(page: u32) -> Option<&'static [u8]> {
    let projects = page_projects()?;
    let word = |at: usize| -> Option<usize> {
        let bytes = projects.get(at..at.checked_add(4)?)?;
        Some(u32::from_le_bytes(bytes.try_into().ok()?) as usize)
    };
    if page as usize >= word(0)? {
        return None;
    }
    let mut at: usize = 4;
    for _ in 0..page {
        at = at.checked_add(4)?.checked_add(word(at)?)?;
    }
    let length = word(at)?;
    projects.get(at + 4..(at + 4).checked_add(length)?)
}

/// Owned, NUL-terminated copy of [text], or NULL when memory is short.
pub(crate) fn owned_text(text: &str) -> *mut c_char {
    let mut bytes = Vec::new();
    if bytes.try_reserve_exact(text.len() + 1).is_err() {
        return ptr::null_mut();
    }
    bytes.extend_from_slice(text.as_bytes());
    bytes.push(0);
    // A description is made of numbers, letters and punctuation: no NUL.
    CString::from_vec_with_nul(bytes).map_or(ptr::null_mut(), CString::into_raw)
}

/// Number of pictures of the interface compiled into this core; 0 when the
/// memory to read them is missing.
#[no_mangle]
pub extern "C" fn ep_art_count() -> u32 {
    interface().map_or(0, |text| {
        text.lines().filter(|line| line.starts_with("P ")).count() as u32
    })
}

/// Returns the pictures of the interface as owned, NUL-terminated ASCII text,
/// or NULL on allocation failure. One description per picture, in the order
/// of their keys; the format is documented at `art::describe`. Release with
/// ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_art_catalog() -> *mut c_char {
    interface().map_or(ptr::null_mut(), owned_text)
}

/// Reads SVG text and returns its description, as ep_art_catalog does for
/// one picture, with the key `-`. NULL for a NULL pointer, more than
/// MAX_SVG_BYTES, text that is not UTF-8, an SVG that cannot be read, one
/// that uses what this version does not draw (masks, filters, patterns, blend
/// modes, embedded images, text), or exhausted memory; always NULL in a core
/// built without the `svg` feature, which reads no SVG: those of the stores.
/// No file is opened and nothing is fetched, whatever the SVG refers to.
/// Release with ep_string_free only.
///
/// # Safety
/// Non-null `svg` must address `len` initialized bytes that stay unchanged
/// for the whole call; they are only read.
#[no_mangle]
pub unsafe extern "C" fn ep_picture_from_svg(svg: *const u8, len: usize) -> *mut c_char {
    #[cfg(feature = "svg")]
    {
        unsafe { art::picture_from_svg(svg, len) }
    }
    #[cfg(not(feature = "svg"))]
    {
        let _ = (svg, len);
        ptr::null_mut()
    }
}

/// Number of universes of the studio compiled into this core (Color 1.2);
/// their indices are 0..count, in the order the child is shown them. A
/// universe may have no decor, and then no picture; the interface chooses
/// among them the universe of a studio that was told none. 0 when the
/// memory to read them is missing.
#[no_mangle]
pub extern "C" fn ep_universe_count() -> u32 {
    universe_heads().map_or(0, |heads| heads.starts.len() as u32)
}

/// Returns universe `index` as owned, NUL-terminated ASCII text, or NULL for
/// an unknown index or when memory is short:
///
/// ```text
/// U <key>
/// M <its description, JSON on one line; beyond ASCII as \uXXXX>
/// ```
///
/// then each of its pictures, described as ep_art_catalog describes one,
/// from `P <name> <width> <height>` to `X`, in the order of their names. The
/// description says the name of the universe, its colours and shapes, the
/// pieces of its decor with the picture each one shows, how they move, and
/// what a child may ask the name of; the interface reads it, the core does
/// not. Release with ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_universe(index: u32) -> *mut c_char {
    universe_text(index).map_or(ptr::null_mut(), |text| owned_text(&text))
}

/// Returns the first two lines of every universe, its `U` line and its `M`
/// line as ep_universe gives them, one universe after the other in their
/// order, as owned, NUL-terminated ASCII text; NULL when memory is short.
/// What the interface reads of all of them when it starts (Color 1.4):
/// about a twentieth of their text. The pictures of a universe come with
/// ep_universe, once it is worn or shown. Release with ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_universe_heads() -> *mut c_char {
    universe_heads().map_or(ptr::null_mut(), |heads| owned_text(&heads.text))
}

/// The `U` line and the `M` line that begin the text of a universe, with
/// their line feeds: all of it, were there no second line.
#[cfg(any(test, not(feature = "deflate")))]
fn head_of(text: &str) -> &str {
    let mut lines = text.match_indices('\n').map(|(at, _)| at + 1);
    match (lines.next(), lines.next()) {
        (Some(_), Some(end)) => &text[..end],
        _ => text,
    }
}

/// Number of colouring pages of this core; identifiers are 0..count. 0 when
/// the memory to read them is missing.
#[no_mangle]
pub extern "C" fn ep_page_count() -> u32 {
    page_projects()
        .and_then(|projects| projects.first_chunk::<4>())
        .map_or(0, |count| u32::from_le_bytes(*count))
}

/// Returns the colouring pages as owned, NUL-terminated ASCII text, or NULL
/// when memory is short. For each page, in identifier order, one line
///
/// ```text
/// T <id> <key> <regions> <details> <title>
/// ```
///
/// then its thumbnail, described as ep_art_catalog describes a picture, from
/// `P <key> <width> <height>` to `X`; the width and the height are those of
/// the sheet that the page needs. `<regions>` counts its filled elements,
/// the zones that the paint pot colours, `<details>` its other elements:
/// lines, polylines, open paths and unfilled shapes; both count elements of
/// the file, not the lines of its document. `<title>`, the rest of
/// the line, is the UTF-8 of the French title with every byte outside
/// printable ASCII, and `%`, written `%XX`. Release with ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_page_catalog() -> *mut c_char {
    page_text().map_or(std::ptr::null_mut(), owned_text)
}

/// Creates a NEW document for colouring page `page`, of the size of the
/// page, or NULL for an unknown page or when memory is short. Its layers,
/// bottom to top: identifier 1, locked, the zones of the page, every filled
/// element filled with white inside a white outline of width 0.1;
/// identifier 0, active and empty, where the child draws; identifier 2,
/// locked, the lines of the page, no fill: the outline of every element as
/// its file draws it, without the parts that a filled element drawn after
/// it hides; an outline of which something is hidden becomes the freehand
/// pieces left. Paint goes under the lines and over the zones; the paint
/// pot colours a zone through ep_set_object_style, the one change a locked
/// layer accepts. Nothing of the page is in the history: the document
/// starts with no undo step. Released with ep_document_free.
#[no_mangle]
pub extern "C" fn ep_document_from_page(page: u32) -> *mut EpDocument {
    // The project that the page's document wrote when this core was built,
    // read as any project is: its checks hold for it too.
    match page_project(page).map(load_project) {
        Some(Ok(document)) => owned_document(document),
        _ => ptr::null_mut(),
    }
}

#[cfg(test)]
mod tests;
