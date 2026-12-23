// SPDX-License-Identifier: MIT
// What the studio lends to « Pour toutes les mains » (Color 1.5): the sheet,
// and the pointer that the keyboard already leads on it, for the switches
// and for a pointer at rest (hands_free.dart).
part of 'main.dart';

class _StudioPilot implements SheetPilot {
  _StudioPilot(this._studio);
  final _StudioKeyboard _studio;

  @override
  RenderBox? get surface {
    final box = _studio._surfaceKey.currentContext?.findRenderObject();
    return box is RenderBox && box.hasSize ? box : null;
  }

  /// The sheet in the frame that hears the pointer, no larger than it.
  Rect? get _paper {
    final viewport = _studio._keyViewport;
    final box = surface;
    if (viewport == null || box == null) return null;
    final paper = Rect.fromLTWH(
      viewport.left,
      viewport.top,
      viewport.width,
      viewport.height,
    ).intersect(Offset.zero & box.size);
    return paper.width < 1 || paper.height < 1 ? null : paper;
  }

  @override
  Rect? get sheet {
    if (_studio._busy || _studio._confirmationOpen) return null;
    final paper = _paper;
    final box = surface;
    if (paper == null || box == null) return null;
    return MatrixUtils.transformRect(box.getTransformTo(null), paper);
  }

  Offset get _place => _studio._keyPointerAt ?? _paper?.center ?? Offset.zero;

  @override
  Offset get at => surface?.localToGlobal(_place) ?? Offset.zero;

  @override
  bool get down => _studio._keyDown;

  @override
  bool get carries => _studio._latch != null;

  @override
  bool get draws =>
      !_studio._picking &&
      switch (_studio._tool) {
        StudioTool.stamp || StudioTool.fill || StudioTool.text => false,
        _ => true,
      };

  @override
  void press() {
    if (_studio._busy || _studio._confirmationOpen) return;
    // The first press is where the rose is shown: in the middle of the
    // sheet, whatever part of the frame it fills.
    _studio
      .._keyPointerAt ??= _place
      .._keyPress();
  }

  @override
  void lead(Offset by) {
    final box = surface;
    final paper = _paper;
    if (box == null || paper == null) return;
    if (_studio._busy || _studio._confirmationOpen) return;
    final next = box.globalToLocal(at + by);
    _studio._keyLead(
      Offset(
        next.dx.clamp(paper.left, paper.right),
        next.dy.clamp(paper.top, paper.bottom),
      ),
    );
  }
}
