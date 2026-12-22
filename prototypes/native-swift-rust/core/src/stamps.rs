//! Stamp objects: a reference to one catalogue drawing, a box and a colour.
//!
//! The catalogue is the single source of every stamp's vector artwork. The
//! interface reads it once as text and paints the same paths that this core
//! writes into SVG exports; a project stores only the identifier, never a copy
//! of the artwork. Identifiers are positions in the catalogue: stamps may be
//! appended, never reordered or removed.
//!
//! Color 1.5 brings the stamps from 24 to 123: the animals, planets,
//! monuments and things of the universes, each in its own colours, and
//! eighteen more that take the colour in hand. The catalogue is then a text, `catalogues/tampons.txt`,
//! written from `art/tampons/` by tools/make_stamp_catalog.py and packed in
//! the cores of the stores: it is read once, at the first demand. A drawing
//! with one of the new stamps is written as version 8 of the project, which
//! says to an older Color that the drawing is newer (see project_v6.rs).
//!
//! A stamp of the child's own (« Mes tampons », Color 1.5) is not in the
//! catalogue: the object carries its drawing, in the words of the catalogue
//! (`fill,stroke,width,path;…`), under the identifier OWN_STAMP. A drawing
//! that has one therefore opens on any device, and is of version 8 too.
use super::*;
use std::sync::OnceLock;

/// The identifier of a stamp that carries its own drawing.
pub(crate) const OWN_STAMP: u32 = u32::MAX;
/// The longest drawing of a stamp of the child's own: half the window of
/// DEFLATE, so that the same stamp posed ten times is written once; and
/// sixty-four of the longest on a sheet (MAX_TOTAL_TEXT_BYTES).
pub(crate) const MAX_DRAWING_BYTES: usize = 16 * 1024;
const MAX_DRAWING_LAYERS: usize = 128;

/// How many stamps the catalogue holds: valid identifiers are below it. A
/// test holds it to the text.
pub(crate) const STAMP_COUNT: usize = 123;
/// The stamps that Color 1.4 and before know.
pub(crate) const FIRST_STAMPS: usize = 24;

/// Colour of one painted layer: the object's own colour, a darker shade or a
/// lighter tint derived from it with integer arithmetic, or a fixed colour.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) enum Paint {
    None,
    Primary,
    Dark,
    Light,
    Fixed(u32),
}

pub(crate) struct StampLayer<'a> {
    pub fill: Paint,
    pub stroke: Paint,
    /// Outline width on the 100 x 100 design grid; scaled with the stamp.
    pub width: f32,
    /// Absolute M, L, C, Q and Z commands, numbers separated by spaces.
    pub path: &'a str,
}

pub(crate) struct Stamp {
    /// Stable ASCII name, for interface labels and catalogue checks: only the
    /// tests ask for it here.
    #[cfg_attr(not(test), allow(dead_code))]
    pub key: &'static str,
    pub layers: Vec<StampLayer<'static>>,
}

/// The stamps, read from the catalogue at the first demand and kept for the
/// life of the process. None only when the memory for them is missing: the
/// next demand tries again.
pub(crate) fn stamps() -> Option<&'static [Stamp]> {
    static READ: OnceLock<Vec<Stamp>> = OnceLock::new();
    if let Some(stamps) = READ.get() {
        return Some(stamps);
    }
    let read = read_stamps(catalogues::stamp_text()?)?;
    Some(READ.get_or_init(|| read))
}

fn stamp(id: u32) -> Option<&'static Stamp> {
    stamps()?.get(id as usize)
}

// The lines of the catalogue, as the head of this file describes them.
fn read_stamps(text: &'static str) -> Option<Vec<Stamp>> {
    let mut stamps = Vec::new();
    stamps.try_reserve_exact(STAMP_COUNT).ok()?;
    for line in text.lines() {
        let mut fields = line.splitn(3, '|');
        let (_, key, layers) = (fields.next()?, fields.next()?, fields.next()?);
        stamps.push(Stamp {
            key,
            layers: read_layers(layers)?,
        });
    }
    Some(stamps)
}

// `fill,stroke,width,path;…`.
fn read_layers(layers: &str) -> Option<Vec<StampLayer<'_>>> {
    let mut read = Vec::new();
    read.try_reserve_exact(layers.bytes().filter(|&b| b == b';').count() + 1)
        .ok()?;
    for layer in layers.split(';') {
        let mut parts = layer.splitn(4, ',');
        read.push(StampLayer {
            fill: Paint::read(parts.next()?)?,
            stroke: Paint::read(parts.next()?)?,
            width: parts.next()?.parse().ok()?,
            path: parts.next()?,
        });
    }
    Some(read)
}

/// Whether `bytes` are the drawing of a stamp of the child's own: ASCII, as
/// the catalogue writes it, a few layers whose paths begin with M, have the
/// numbers their commands ask for, and stay around the grid of 100 units.
pub(crate) fn valid_drawing(bytes: &[u8]) -> bool {
    if bytes.is_empty()
        || bytes.len() > MAX_DRAWING_BYTES
        || bytes.iter().filter(|&&b| b == b';').count() >= MAX_DRAWING_LAYERS
    {
        return false;
    }
    if !bytes
        .iter()
        .all(|b| b.is_ascii_alphanumeric() || b" ,.;#-".contains(b))
    {
        return false;
    }
    let Some(layers) = std::str::from_utf8(bytes).ok().and_then(read_layers) else {
        return false;
    };
    layers.iter().all(|layer| {
        (0.0..=24.0).contains(&layer.width)
            && (layer.fill != Paint::None || layer.stroke != Paint::None)
            && valid_path(layer.path)
    })
}

fn valid_path(path: &str) -> bool {
    let mut tokens = path.split(' ');
    let mut commands = 0;
    while let Some(command) = tokens.next() {
        let numbers = match command {
            "M" | "L" => 2,
            "Q" => 4,
            "C" => 6,
            "Z" => 0,
            _ => return false,
        };
        if (commands == 0) != (command == "M" && commands == 0) {
            return false;
        }
        for _ in 0..numbers {
            let fits = tokens.next().is_some_and(|token| {
                // Digits, a point, a sign: neither « inf » nor « 1e9 ».
                token
                    .bytes()
                    .all(|b| b.is_ascii_digit() || b == b'.' || b == b'-')
                    && token
                        .parse::<f32>()
                        .is_ok_and(|value| (-50.0..=150.0).contains(&value))
            });
            if !fits {
                return false;
            }
        }
        commands += 1;
    }
    commands > 1
}

/// The drawing at `bytes`, checked.
///
/// # Safety
/// Non-null `bytes` must address `length` initialized bytes that stay
/// unchanged for `'a`.
pub(crate) unsafe fn checked_drawing<'a>(bytes: *const u8, length: usize) -> Option<&'a [u8]> {
    if bytes.is_null() || !(1..=MAX_DRAWING_BYTES).contains(&length) {
        return None;
    }
    let bytes = unsafe { slice::from_raw_parts(bytes, length) };
    valid_drawing(bytes).then_some(bytes)
}

/// What a stamp object shows: an entry of the catalogue, or its own drawing.
#[derive(Clone, Copy)]
pub(super) struct StampDrawing<'a> {
    pub id: u32,
    pub own: &'a [u8],
}

impl Paint {
    // Exact integer shades shared with the interface: dark = 7/10 of each
    // channel, light = the channel plus 6/10 of its distance to white.
    fn rgb(self, primary: u32) -> Option<u32> {
        let channels = |map: fn(u32) -> u32| {
            (map((primary >> 16) & 0xff) << 16)
                | (map((primary >> 8) & 0xff) << 8)
                | map(primary & 0xff)
        };
        match self {
            Paint::None => None,
            Paint::Primary => Some(primary),
            Paint::Dark => Some(channels(|c| c * 7 / 10)),
            Paint::Light => Some(channels(|c| c + (255 - c) * 6 / 10)),
            Paint::Fixed(rgb) => Some(rgb),
        }
    }

    fn read(code: &str) -> Option<Self> {
        Some(match code {
            "-" => Paint::None,
            "P" => Paint::Primary,
            "D" => Paint::Dark,
            "L" => Paint::Light,
            _ => Paint::Fixed(u32::from_str_radix(code.strip_prefix('#')?, 16).ok()?),
        })
    }
}

fn write_paint(result: &mut String, name: &str, paint: Paint, primary: u32) -> Option<()> {
    match paint.rgb(primary) {
        Some(rgb) => write!(result, " {}=\"#{:06x}\"", name, rgb).ok(),
        None => write!(result, " {}=\"none\"", name).ok(),
    }
}

/// Upper bound of the SVG markup of one stamp, for the export reservation.
pub(super) fn stamp_svg_bytes(id: u32, own: &[u8]) -> usize {
    if id == OWN_STAMP {
        let layers = 1 + own.iter().filter(|&&b| b == b';').count();
        return 256 + own.len() + layers * 192;
    }
    stamp(id).map_or(0, |stamp| {
        256 + stamp
            .layers
            .iter()
            .map(|layer| layer.path.len() + 192)
            .sum::<usize>()
    })
}

/// Writes the paths of a stamp in a group scaled from the 100 x 100 design
/// grid to the object's box. Outlines scale with the stamp, as on the sheet.
pub(super) fn write_stamp_svg(
    result: &mut String,
    drawing: StampDrawing<'_>,
    primary: u32,
    x: f64,
    y: f64,
    width: f64,
    height: f64,
) -> Option<()> {
    let own;
    let layers: &[StampLayer<'_>] = if drawing.id == OWN_STAMP {
        own = read_layers(std::str::from_utf8(drawing.own).ok()?)?;
        &own
    } else {
        &stamp(drawing.id)?.layers
    };
    writeln!(
        result,
        "<g transform=\"translate({} {}) scale({} {})\">",
        x,
        y,
        width / 100.0,
        height / 100.0
    )
    .ok()?;
    for layer in layers {
        write!(result, "<path d=\"{}\"", layer.path).ok()?;
        write_paint(result, "fill", layer.fill, primary)?;
        write_paint(result, "stroke", layer.stroke, primary)?;
        if layer.stroke != Paint::None {
            write!(
                result,
                " stroke-width=\"{}\" stroke-linecap=\"round\" stroke-linejoin=\"round\"",
                layer.width
            )
            .ok()?;
        }
        result.push_str("/>\n");
    }
    result.push_str("</g>\n");
    Some(())
}

// One line per stamp: `id|key|fill,stroke,width,path;fill,stroke,width,path`.
// Paints are `-` none, `P` colour, `D` shade, `L` tint or `#rrggbb`.
fn catalog_text() -> Option<CString> {
    let text = catalogues::stamp_text()?;
    let mut bytes = Vec::new();
    bytes.try_reserve_exact(text.len() + 1).ok()?;
    bytes.extend_from_slice(text.as_bytes());
    bytes.push(0);
    CString::from_vec_with_nul(bytes).ok()
}

/// Number of stamps of this core; valid identifiers are 0..count.
#[no_mangle]
pub extern "C" fn ep_stamp_count() -> u32 {
    STAMP_COUNT as u32
}

/// Returns the whole catalogue as owned, NUL-terminated ASCII text, or NULL
/// on allocation failure. One line per stamp, in identifier order:
/// `id|key|fill,stroke,width,path;...`. Release with ep_string_free only.
#[no_mangle]
pub extern "C" fn ep_stamp_catalog() -> *mut c_char {
    catalog_text().map_or(ptr::null_mut(), CString::into_raw)
}

/// Adds a stamp on the active layer. `box_points` are two opposite corners,
/// inside the page, with a non-zero width and height: the artwork is scaled
/// to that box. `stamp` must be below ep_stamp_count; `rgb` is its colour.
/// Returns 0 on success, -1 invalid input/limits, -2 allocation failure;
/// failure leaves drawing and history unchanged, success clears redo.
///
/// # Safety
/// Same exclusive document rules as ep_add_stroke. Non-null `box_points`
/// must address two initialized, stable EpPoint values disjoint from the
/// document; they are copied.
#[no_mangle]
pub unsafe extern "C" fn ep_add_stamp(
    document: *mut EpDocument,
    box_points: *const EpPoint,
    stamp: u32,
    rgb: u32,
) -> i32 {
    let style = EpObjectStyle {
        kind: KIND_STAMP,
        fill_enabled: 0,
        fill_rgb: 0,
    };
    unsafe { add_object(document, box_points, 2, rgb, 1.0, style, stamp, &[]) }
}

#[cfg(test)]
mod tests;
