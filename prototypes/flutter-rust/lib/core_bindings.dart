// SPDX-License-Identifier: MIT
// The border with the core: the structures of include/edupaint_core.h, the
// functions that Dart looks up in the library, and the check that a library
// is the core of this Color. Nothing here knows what a drawing is.
part of 'rust_document.dart';

final class _EpDocument extends Opaque {}

final class _EpExportSnapshot extends Opaque {}

final class _EpLiveStroke extends Opaque {}

final class _EpPoint extends Struct {
  @Float()
  external double x;
  @Float()
  external double y;
}

/// One hole of the eraser of Color 1.3, as ep_copy_holes gives it.
final class _EpHole extends Struct {
  @Float()
  external double radius;
  @Uint32()
  external int order;
  @Uint32()
  external int pointCount;
}

final class _EpStrokeInfo extends Struct {
  @Uint32()
  external int rgb;
  @Float()
  external double width;
  @Size()
  external int pointCount;
}

final class _EpObjectStyle extends Struct {
  @Uint32()
  external int kind;
  @Uint32()
  external int fillEnabled;
  @Uint32()
  external int fillRgb;
}

final class _EpBackgroundInfo extends Struct {
  @Uint32()
  external int width;
  @Uint32()
  external int height;
  @Size()
  external int byteCount;
}

final class _EpLayerInfo extends Struct {
  @Uint32()
  external int id;
  @Uint32()
  external int visible;
  @Size()
  external int objectCount;
}

final class _EpObjectExtra extends Struct {
  @Uint32()
  external int layer;
  @Uint32()
  external int param;
  @Size()
  external int textBytes;
}

final class _EpObjectLook extends Struct {
  @Float()
  external double rotation;
  @Uint32()
  external int mirror;
  @Uint32()
  external int tool;
  @Uint32()
  external int seed;
  @Uint32()
  external int gradient;
  @Uint32()
  external int gradientRgb;
  @Array(4)
  external Array<Float> gradientPoints;
}

final class _EpNewObject extends Struct {
  external Pointer<_EpPoint> points;
  @Size()
  external int count;
  external _EpObjectStyle style;
  @Uint32()
  external int rgb;
  @Float()
  external double width;
  @Uint32()
  external int param;
  external Pointer<Uint8> text;
  @Size()
  external int textLength;
  external _EpObjectLook look;
  external Pointer<Uint8> pressures;
  external Pointer<Uint32> rings;
  @Size()
  external int ringCount;
  @Uint32()
  external int quant;
  @Uint32()
  external int placement;
  @Size()
  external int above;
}

final class _EpMark extends Struct {
  @Uint32()
  external int shape;
  @Uint32()
  external int rgb;
  @Uint32()
  external int alpha;
  @Uint32()
  external int group;
  @Uint32()
  external int first;
  @Uint32()
  external int count;
  @Float()
  external double radius;
}

/// The core's tool number of a zone poured by the paint pot.
const _zoneTool = 32;

void _writeLook(_EpObjectLook target, ObjectLook look) {
  target.rotation = look.rotation;
  target.mirror = look.mirrorBits;
  target.tool = look.zone ? _zoneTool : look.tool.code;
  target.seed = look.seed;
  target.gradient = look.gradient.index;
  target.gradientRgb = look.gradientRgb;
  for (var i = 0; i < 4; i++) {
    target.gradientPoints[i] = look.gradientPoints.length == 4
        ? look.gradientPoints[i]
        : 0;
  }
}

ObjectLook? _readLook(_EpObjectLook source) {
  final zone = source.tool == _zoneTool;
  final tool = zone ? BrushTool.round : BrushTool.fromCode(source.tool);
  if (tool == null ||
      source.mirror < 0 ||
      source.mirror > 3 ||
      source.gradient < 0 ||
      source.gradient >= GradientKind.values.length ||
      !source.rotation.isFinite) {
    return null;
  }
  return ObjectLook(
    rotation: source.rotation,
    mirrorX: source.mirror & 1 != 0,
    mirrorY: source.mirror & 2 != 0,
    tool: tool,
    zone: zone,
    seed: source.seed,
    gradient: GradientKind.values[source.gradient],
    gradientRgb: source.gradientRgb,
    gradientPoints: List<double>.unmodifiable([
      for (var i = 0; i < 4; i++) source.gradientPoints[i],
    ]),
  );
}

class RustCoreException implements Exception {
  const RustCoreException(this.operation, this.code);
  final String operation;
  final int code;
  @override
  String toString() => code == -2
      ? 'Mémoire insuffisante pour $operation. Le dessin précédent est conservé.'
      : 'Le cœur a refusé $operation (code $code) : une limite du dessin est atteinte, ou la demande n’est pas valide. Le dessin précédent est conservé.';
}

/// The characters of a text exactly as the core holds them. The decoder
/// drops a byte-order mark at the very beginning; the core counts it as a
/// character like any other, and what is cached here must be what it stores.
String _decodeText(Uint8List bytes) {
  final text = utf8.decode(bytes);
  final marked =
      bytes.length >= 3 &&
      bytes[0] == 0xef &&
      bytes[1] == 0xbb &&
      bytes[2] == 0xbf;
  return marked ? '\ufeff$text' : text;
}

class _Bindings {
  _Bindings(this.library, this.path);
  final DynamicLibrary library;
  final String path;
  late final create = library
      .lookupFunction<
        Pointer<_EpDocument> Function(Uint32, Uint32),
        Pointer<_EpDocument> Function(int, int)
      >('ep_document_new');
  late final snapshotNew = library
      .lookupFunction<
        Pointer<_EpExportSnapshot> Function(
          Pointer<_EpDocument>,
          Pointer<Int32>,
        ),
        Pointer<_EpExportSnapshot> Function(
          Pointer<_EpDocument>,
          Pointer<Int32>,
        )
      >('ep_export_snapshot_new');
  late final snapshotFree = library
      .lookupFunction<
        Void Function(Pointer<_EpExportSnapshot>),
        void Function(Pointer<_EpExportSnapshot>)
      >('ep_export_snapshot_free');
  late final snapshotSvg = library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<_EpExportSnapshot>),
        Pointer<Utf8> Function(Pointer<_EpExportSnapshot>)
      >('ep_export_snapshot_export_svg');
  late final free = library
      .lookupFunction<
        Void Function(Pointer<_EpDocument>),
        void Function(Pointer<_EpDocument>)
      >('ep_document_free');
  late final width = library
      .lookupFunction<
        Uint32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_document_width');
  late final height = library
      .lookupFunction<
        Uint32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_document_height');
  late final count = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_stroke_count');
  late final objectRevision = library
      .lookupFunction<
        Uint64 Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_object_revision');
  late final undoCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_undo_count');
  late final moveObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Float, Float),
        int Function(Pointer<_EpDocument>, int, double, double)
      >('ep_move_object');
  late final constrainObjectMovement = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Float,
          Float,
          Pointer<_EpPoint>,
        ),
        int Function(
          Pointer<_EpDocument>,
          int,
          double,
          double,
          Pointer<_EpPoint>,
        )
      >('ep_constrain_object_movement');
  late final reorderObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Size),
        int Function(Pointer<_EpDocument>, int, int)
      >('ep_reorder_object');
  late final removeObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_remove_object');
  late final duplicateObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Float, Float),
        int Function(Pointer<_EpDocument>, int, double, double)
      >('ep_duplicate_object');
  late final setObjectStyle = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Uint32,
          Float,
          Uint32,
          Uint32,
        ),
        int Function(Pointer<_EpDocument>, int, int, double, int, int)
      >('ep_set_object_style');
  late final redoCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_redo_count');
  late final add = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Size,
          Uint32,
          Float,
        ),
        int Function(Pointer<_EpDocument>, Pointer<_EpPoint>, int, int, double)
      >('ep_add_stroke');
  late final addShape = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Pointer<_EpObjectStyle>,
          Uint32,
          Float,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Pointer<_EpObjectStyle>,
          int,
          double,
        )
      >('ep_add_shape');
  late final style = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Pointer<_EpObjectStyle>),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpObjectStyle>)
      >('ep_object_style');
  late final undo = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_undo');
  late final redo = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_redo');
  late final info = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Pointer<_EpStrokeInfo>),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpStrokeInfo>)
      >('ep_stroke_info');
  late final copyPoints = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<_EpPoint>, Size),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpPoint>, int)
      >('ep_copy_points');
  late final export = library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<_EpDocument>),
        Pointer<Utf8> Function(Pointer<_EpDocument>)
      >('ep_export_svg');
  late final freeString = library
      .lookupFunction<
        Void Function(Pointer<Utf8>),
        void Function(Pointer<Utf8>)
      >('ep_string_free');
  late final projectSize = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_project_size');
  late final copyProject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<Uint8>, Size),
        int Function(Pointer<_EpDocument>, Pointer<Uint8>, int)
      >('ep_copy_project');
  late final fromProject = library
      .lookupFunction<
        Pointer<_EpDocument> Function(Pointer<Uint8>, Size, Pointer<Int32>),
        Pointer<_EpDocument> Function(Pointer<Uint8>, int, Pointer<Int32>)
      >('ep_document_from_project');
  late final loadProject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<Uint8>, Size),
        int Function(Pointer<_EpDocument>, Pointer<Uint8>, int)
      >('ep_document_load_project');
  late final fromBackgroundPng = library
      .lookupFunction<
        Pointer<_EpDocument> Function(Pointer<Uint8>, Size, Pointer<Int32>),
        Pointer<_EpDocument> Function(Pointer<Uint8>, int, Pointer<Int32>)
      >('ep_document_from_background_png');
  late final backgroundInfo = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<_EpBackgroundInfo>),
        int Function(Pointer<_EpDocument>, Pointer<_EpBackgroundInfo>)
      >('ep_background_info');
  late final copyBackgroundPng = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Pointer<Uint8>, Size),
        int Function(Pointer<_EpDocument>, Pointer<Uint8>, int)
      >('ep_copy_background_png');
  late final addText = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Uint32,
          Float,
          Uint32,
          Pointer<Uint8>,
          Size,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          int,
          double,
          int,
          Pointer<Uint8>,
          int,
        )
      >('ep_add_text');
  late final setText = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Pointer<_EpPoint>,
          Uint32,
          Float,
          Uint32,
          Pointer<Uint8>,
          Size,
        ),
        int Function(
          Pointer<_EpDocument>,
          int,
          Pointer<_EpPoint>,
          int,
          double,
          int,
          Pointer<Uint8>,
          int,
        )
      >('ep_set_text');
  late final copyObjectText = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<Uint8>, Size),
        int Function(Pointer<_EpDocument>, int, Pointer<Uint8>, int)
      >('ep_copy_object_text');
  late final objectExtra = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Pointer<_EpObjectExtra>),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpObjectExtra>)
      >('ep_object_extra');
  late final stampCount = library
      .lookupFunction<Uint32 Function(), int Function()>('ep_stamp_count');
  late final stampCatalog = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_stamp_catalog',
      );
  late final addStamp = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<_EpPoint>, Uint32, Uint32),
        int Function(Pointer<_EpDocument>, Pointer<_EpPoint>, int, int)
      >('ep_add_stamp');
  late final layerCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_layer_count');
  late final layerInfo = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Pointer<_EpLayerInfo>),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpLayerInfo>)
      >('ep_layer_info');
  late final layerLocked = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_layer_locked');
  late final activeLayer = library
      .lookupFunction<
        Uint32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_active_layer');
  late final setActiveLayer = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Uint32),
        int Function(Pointer<_EpDocument>, int)
      >('ep_set_active_layer');
  late final addLayer = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_add_layer');
  late final removeLayer = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_remove_layer');
  late final reorderLayer = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Size),
        int Function(Pointer<_EpDocument>, int, int)
      >('ep_reorder_layer');
  late final setLayerVisible = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Uint32),
        int Function(Pointer<_EpDocument>, int, int)
      >('ep_set_layer_visible');
  late final setObjectLayer = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Uint32),
        int Function(Pointer<_EpDocument>, int, int)
      >('ep_set_object_layer');
  late final paperColor = library
      .lookupFunction<
        Uint32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_paper_color');
  late final setPaperColor = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Uint32),
        int Function(Pointer<_EpDocument>, int)
      >('ep_set_paper_color');
  late final scaleObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Float, Float),
        int Function(Pointer<_EpDocument>, int, double, double)
      >('ep_scale_object');
  late final artCount = library
      .lookupFunction<Uint32 Function(), int Function()>('ep_art_count');
  late final artCatalog = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_art_catalog',
      );
  late final universeCount = library
      .lookupFunction<Uint32 Function(), int Function()>('ep_universe_count');
  late final universe = library
      .lookupFunction<
        Pointer<Utf8> Function(Uint32),
        Pointer<Utf8> Function(int)
      >('ep_universe');
  late final universeHeads = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_universe_heads',
      );
  late final pictureFromSvg = library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Uint8>, Size),
        Pointer<Utf8> Function(Pointer<Uint8>, int)
      >('ep_picture_from_svg');
  late final pageCount = library
      .lookupFunction<Uint32 Function(), int Function()>('ep_page_count');
  late final pageCatalog = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_page_catalog',
      );
  late final fromPage = library
      .lookupFunction<
        Pointer<_EpDocument> Function(Uint32),
        Pointer<_EpDocument> Function(int)
      >('ep_document_from_page');
  late final fromPicture = library
      .lookupFunction<
        Pointer<_EpDocument> Function(
          Pointer<Uint8>,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Pointer<Int32>,
        ),
        Pointer<_EpDocument> Function(
          Pointer<Uint8>,
          int,
          int,
          int,
          int,
          int,
          Pointer<Int32>,
        )
      >('ep_document_from_picture');
  late final stampFromPicture = library
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Uint8>, Uint32, Uint32, Pointer<Int32>),
        Pointer<Utf8> Function(Pointer<Uint8>, int, int, Pointer<Int32>)
      >('ep_stamp_from_picture');
  late final onPaper = library
      .lookupFunction<
        Pointer<_EpDocument> Function(Uint32, Uint32, Uint32, Uint32),
        Pointer<_EpDocument> Function(int, int, int, int)
      >('ep_document_on_paper');
  late final soundCount = library
      .lookupFunction<Uint32 Function(), int Function()>('ep_sound_count');
  late final soundNames = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_sound_names',
      );
  late final soundWavSize = library
      .lookupFunction<Size Function(Uint32), int Function(int)>(
        'ep_sound_wav_size',
      );
  late final copySoundWav = library
      .lookupFunction<
        Size Function(Uint32, Pointer<Uint8>, Size),
        int Function(int, Pointer<Uint8>, int)
      >('ep_copy_sound_wav');
  late final soundPlay = library
      .lookupFunction<Int32 Function(Uint32), int Function(int)>(
        'ep_sound_play',
      );
  late final filmNew = library
      .lookupFunction<
        Pointer<Void> Function(Uint32, Uint32),
        Pointer<Void> Function(int, int)
      >('ep_film_new');
  late final filmLearn = library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Uint8>, Size),
        int Function(Pointer<Void>, Pointer<Uint8>, int)
      >('ep_film_learn');
  late final filmAdd = library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Pointer<Uint8>, Size, Uint32),
        int Function(Pointer<Void>, Pointer<Uint8>, int, int)
      >('ep_film_add');
  late final filmFinish = library
      .lookupFunction<
        Size Function(Pointer<Void>),
        int Function(Pointer<Void>)
      >('ep_film_finish');
  late final filmCopy = library
      .lookupFunction<
        Size Function(Pointer<Void>, Pointer<Uint8>, Size),
        int Function(Pointer<Void>, Pointer<Uint8>, int)
      >('ep_film_copy');
  late final filmFree = library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('ep_film_free');
  late final voiceReady = library
      .lookupFunction<Int32 Function(Uint32), int Function(int)>(
        'ep_voice_ready',
      );
  late final voiceSay = library
      .lookupFunction<
        Int32 Function(Uint32, Pointer<Uint8>, Size),
        int Function(int, Pointer<Uint8>, int)
      >('ep_voice_say');
  late final voiceStop = library
      .lookupFunction<Void Function(), void Function()>('ep_voice_stop');
  late final printStart = library
      .lookupFunction<
        Int32 Function(Pointer<Uint8>, Uint32, Uint32, Pointer<Utf8>),
        int Function(Pointer<Uint8>, int, int, Pointer<Utf8>)
      >('ep_print_start');
  late final printResult = library
      .lookupFunction<
        Int32 Function(Pointer<Uint32>),
        int Function(Pointer<Uint32>)
      >('ep_print_result');
  late final thirdPartyNotices = library
      .lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>(
        'ep_third_party_notices',
      );
  late final syncPath = library
      .lookupFunction<
        Int32 Function(Pointer<Utf8>, Uint32),
        int Function(Pointer<Utf8>, int)
      >('ep_sync_path');

  // Color 1.1.
  late final projectBound = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_project_bound');
  late final writeProject = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<Uint8>,
          Size,
          Uint32,
          Pointer<Size>,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<Uint8>,
          int,
          int,
          Pointer<Size>,
        )
      >('ep_write_project');
  late final snapshotProjectBound = library
      .lookupFunction<
        Size Function(Pointer<_EpExportSnapshot>),
        int Function(Pointer<_EpExportSnapshot>)
      >('ep_export_snapshot_project_bound');
  late final snapshotWriteProject = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpExportSnapshot>,
          Pointer<Uint8>,
          Size,
          Uint32,
          Pointer<Size>,
        ),
        int Function(
          Pointer<_EpExportSnapshot>,
          Pointer<Uint8>,
          int,
          int,
          Pointer<Size>,
        )
      >('ep_export_snapshot_write_project');
  late final fromDamagedProject = library
      .lookupFunction<
        Pointer<_EpDocument> Function(
          Pointer<Uint8>,
          Size,
          Pointer<Uint32>,
          Pointer<Int32>,
        ),
        Pointer<_EpDocument> Function(
          Pointer<Uint8>,
          int,
          Pointer<Uint32>,
          Pointer<Int32>,
        )
      >('ep_document_from_damaged_project');
  late final addObject = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<_EpNewObject>),
        int Function(Pointer<_EpDocument>, Pointer<_EpNewObject>)
      >('ep_add_object');
  late final addObjects = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Pointer<_EpNewObject>, Size),
        int Function(Pointer<_EpDocument>, Pointer<_EpNewObject>, int)
      >('ep_add_objects');
  late final objectLook = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>, Size, Pointer<_EpObjectLook>),
        int Function(Pointer<_EpDocument>, int, Pointer<_EpObjectLook>)
      >('ep_object_look');
  late final setObjectPaint = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Pointer<_EpObjectStyle>,
          Pointer<_EpObjectLook>,
        ),
        int Function(
          Pointer<_EpDocument>,
          int,
          Pointer<_EpObjectStyle>,
          Pointer<_EpObjectLook>,
        )
      >('ep_set_object_paint');
  late final objectPressureCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_object_pressure_count');
  late final copyPressures = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<Uint8>, Size),
        int Function(Pointer<_EpDocument>, int, Pointer<Uint8>, int)
      >('ep_copy_pressures');
  late final objectRingCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size),
        int Function(Pointer<_EpDocument>, int)
      >('ep_object_ring_count');
  late final copyRings = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<Uint32>, Size),
        int Function(Pointer<_EpDocument>, int, Pointer<Uint32>, int)
      >('ep_copy_rings');
  late final objectMarkCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<Size>),
        int Function(Pointer<_EpDocument>, int, Pointer<Size>)
      >('ep_object_mark_count');
  late final copyObjectMarks = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Pointer<_EpMark>,
          Size,
          Pointer<_EpPoint>,
          Size,
        ),
        int Function(
          Pointer<_EpDocument>,
          int,
          Pointer<_EpMark>,
          int,
          Pointer<_EpPoint>,
          int,
        )
      >('ep_copy_object_marks');
  late final liveStrokeNew = library
      .lookupFunction<
        Pointer<_EpLiveStroke> Function(Float, Uint32, Uint32, Uint32, Uint32),
        Pointer<_EpLiveStroke> Function(double, int, int, int, int)
      >('ep_live_stroke_new');
  late final liveStrokeFree = library
      .lookupFunction<
        Void Function(Pointer<_EpLiveStroke>),
        void Function(Pointer<_EpLiveStroke>)
      >('ep_live_stroke_free');
  late final liveStrokeAdd = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpLiveStroke>,
          Pointer<_EpPoint>,
          Pointer<Uint8>,
          Size,
        ),
        int Function(
          Pointer<_EpLiveStroke>,
          Pointer<_EpPoint>,
          Pointer<Uint8>,
          int,
        )
      >('ep_live_stroke_add');
  late final liveStrokeMarks = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpLiveStroke>,
          Size,
          Pointer<_EpMark>,
          Size,
          Pointer<_EpPoint>,
          Size,
          Pointer<Size>,
          Pointer<Size>,
        ),
        int Function(
          Pointer<_EpLiveStroke>,
          int,
          Pointer<_EpMark>,
          int,
          Pointer<_EpPoint>,
          int,
          Pointer<Size>,
          Pointer<Size>,
        )
      >('ep_live_stroke_marks');
  late final strokeMarks = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpPoint>,
          Size,
          Pointer<Uint8>,
          Float,
          Uint32,
          Uint32,
          Uint32,
          Size,
          Pointer<_EpMark>,
          Size,
          Pointer<_EpPoint>,
          Size,
          Pointer<Size>,
          Pointer<Size>,
        ),
        int Function(
          Pointer<_EpPoint>,
          int,
          Pointer<Uint8>,
          double,
          int,
          int,
          int,
          int,
          Pointer<_EpMark>,
          int,
          Pointer<_EpPoint>,
          int,
          Pointer<Size>,
          Pointer<Size>,
        )
      >('ep_stroke_marks');
  late final mixColours = library
      .lookupFunction<
        Uint32 Function(Uint32, Uint32, Float),
        int Function(int, int, double)
      >('ep_mix_colours');
  late final gradientColours = library
      .lookupFunction<
        Int32 Function(Uint32, Uint32, Uint32, Pointer<Uint32>),
        int Function(int, int, int, Pointer<Uint32>)
      >('ep_gradient_colours');
  late final erase = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Size,
          Float,
          Pointer<Size>,
          Size,
          Pointer<Size>,
          Size,
          Uint32,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          int,
          double,
          Pointer<Size>,
          int,
          Pointer<Size>,
          int,
          int,
        )
      >('ep_erase');
  late final rub = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Size,
          Float,
          Pointer<Size>,
          Size,
          Uint32,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          int,
          double,
          Pointer<Size>,
          int,
          int,
        )
      >('ep_rub');
  late final rubEnd = library
      .lookupFunction<
        Int32 Function(Pointer<_EpDocument>),
        int Function(Pointer<_EpDocument>)
      >('ep_rub_end');
  late final objectHoleCount = library
      .lookupFunction<
        Size Function(Pointer<_EpDocument>, Size, Pointer<Size>),
        int Function(Pointer<_EpDocument>, int, Pointer<Size>)
      >('ep_object_hole_count');
  late final copyHoles = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Size,
          Pointer<_EpHole>,
          Size,
          Pointer<_EpPoint>,
          Size,
        ),
        int Function(
          Pointer<_EpDocument>,
          int,
          Pointer<_EpHole>,
          int,
          Pointer<_EpPoint>,
          int,
        )
      >('ep_copy_holes');
  late final fillZone = library
      .lookupFunction<
        Int32 Function(
          Pointer<Uint8>,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Uint32,
          Pointer<_EpPoint>,
          Size,
          Pointer<Uint32>,
          Size,
          Pointer<Size>,
          Pointer<Size>,
        ),
        int Function(
          Pointer<Uint8>,
          int,
          int,
          int,
          int,
          int,
          Pointer<_EpPoint>,
          int,
          Pointer<Uint32>,
          int,
          Pointer<Size>,
          Pointer<Size>,
        )
      >('ep_fill_zone');
  late final shapeOutline = library
      .lookupFunction<
        Int32 Function(
          Uint32,
          _EpPoint,
          _EpPoint,
          Pointer<_EpPoint>,
          Size,
          Pointer<Size>,
        ),
        int Function(
          int,
          _EpPoint,
          _EpPoint,
          Pointer<_EpPoint>,
          int,
          Pointer<Size>,
        )
      >('ep_shape_outline');
  late final recogniseShape = library
      .lookupFunction<
        Int32 Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          Size,
          Pointer<Uint32>,
          Pointer<_EpPoint>,
          Size,
          Pointer<Size>,
          Pointer<Float>,
        ),
        int Function(
          Pointer<_EpDocument>,
          Pointer<_EpPoint>,
          int,
          Pointer<Uint32>,
          Pointer<_EpPoint>,
          int,
          Pointer<Size>,
          Pointer<Float>,
        )
      >('ep_recognise_shape');
}

/// The name that stands for the program itself, where the core is linked
/// into the application rather than beside it: on iPhone and iPad.
const processCoreLibrary = '<application>';

/// The functions of the core, as include/edupaint_core.h declares them:
/// those that Dart looks up by name. On the iPhone and the iPad the program
/// exports these and nothing else (ios/Runner/core-symbols.txt), and the
/// linker removes what none of them reaches (P-04 of the retrospective of
/// October 2026).
const coreFunctionNames = <String>[
  'ep_active_layer',
  'ep_add_layer',
  'ep_add_object',
  'ep_add_objects',
  'ep_add_shape',
  'ep_add_stamp',
  'ep_add_stroke',
  'ep_add_text',
  'ep_art_catalog',
  'ep_art_count',
  'ep_background_info',
  'ep_constrain_object_movement',
  'ep_copy_background_png',
  'ep_copy_holes',
  'ep_copy_object_marks',
  'ep_copy_object_text',
  'ep_copy_points',
  'ep_copy_pressures',
  'ep_copy_project',
  'ep_copy_rings',
  'ep_copy_sound_wav',
  'ep_document_free',
  'ep_document_from_background_png',
  'ep_document_from_damaged_project',
  'ep_document_from_page',
  'ep_document_from_picture',
  'ep_document_from_project',
  'ep_document_height',
  'ep_document_load_project',
  'ep_document_new',
  'ep_document_on_paper',
  'ep_document_width',
  'ep_duplicate_object',
  'ep_erase',
  'ep_export_snapshot_copy_project',
  'ep_export_snapshot_export_svg',
  'ep_export_snapshot_free',
  'ep_export_snapshot_new',
  'ep_export_snapshot_project_bound',
  'ep_export_snapshot_project_size',
  'ep_export_snapshot_write_project',
  'ep_export_svg',
  'ep_fill_zone',
  'ep_film_add',
  'ep_film_copy',
  'ep_film_finish',
  'ep_film_free',
  'ep_film_learn',
  'ep_film_new',
  'ep_gradient_colours',
  'ep_layer_count',
  'ep_layer_info',
  'ep_layer_locked',
  'ep_live_stroke_add',
  'ep_live_stroke_free',
  'ep_live_stroke_marks',
  'ep_live_stroke_new',
  'ep_mix_colours',
  'ep_move_object',
  'ep_object_extra',
  'ep_object_hole_count',
  'ep_object_look',
  'ep_object_mark_count',
  'ep_object_pressure_count',
  'ep_object_revision',
  'ep_object_ring_count',
  'ep_object_style',
  'ep_page_catalog',
  'ep_page_count',
  'ep_paper_color',
  'ep_picture_from_svg',
  'ep_print_result',
  'ep_print_start',
  'ep_project_bound',
  'ep_project_size',
  'ep_recognise_shape',
  'ep_redo',
  'ep_redo_count',
  'ep_remove_layer',
  'ep_remove_object',
  'ep_reorder_layer',
  'ep_reorder_object',
  'ep_rub',
  'ep_rub_end',
  'ep_scale_object',
  'ep_set_active_layer',
  'ep_set_layer_visible',
  'ep_set_object_layer',
  'ep_set_object_paint',
  'ep_set_object_style',
  'ep_set_paper_color',
  'ep_set_text',
  'ep_shape_outline',
  'ep_sound_count',
  'ep_sound_names',
  'ep_sound_play',
  'ep_sound_wav_size',
  'ep_stamp_catalog',
  'ep_stamp_count',
  'ep_stamp_from_picture',
  'ep_string_free',
  'ep_stroke_count',
  'ep_stroke_info',
  'ep_stroke_marks',
  'ep_sync_path',
  'ep_third_party_notices',
  'ep_undo',
  'ep_undo_count',
  'ep_universe',
  'ep_universe_count',
  'ep_universe_heads',
  'ep_voice_ready',
  'ep_voice_say',
  'ep_voice_stop',
  'ep_write_project',
];

/// Those of [coreFunctionNames] that [library] does not have.
List<String> missingCoreFunctions(DynamicLibrary library) => [
  for (final name in coreFunctionNames)
    if (!library.providesSymbol(name)) name,
];

// The cores already checked, by their path.
final _checkedCores = <String>{};

/// Opens the core named [path]: a library beside the program, or the
/// program itself for [processCoreLibrary]. The first time, every function
/// of the core is looked for in it: a core with one missing is refused at
/// once, rather than when that function is first needed.
DynamicLibrary openCoreLibrary(String path) {
  final library = path == processCoreLibrary
      ? DynamicLibrary.process()
      : DynamicLibrary.open(path);
  if (_checkedCores.add(path)) {
    final missing = missingCoreFunctions(library);
    if (missing.isNotEmpty) {
      _checkedCores.remove(path);
      throw StateError(
        'Le cœur de Color est incomplet : ${missing.join(', ')} manque.',
      );
    }
  }
  return library;
}
