import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/* *****************************************
 *
 * Tells [onChange] how big its child is laid out, whenever that changes,
 * so content behind a floating bar can leave room for it.
 *
 */
class MeasureSize extends SingleChildRenderObjectWidget {
  ///
  /// Creates the measurer around [child].
  ///
  const MeasureSize({super.key, required this.onChange, super.child});

  /// Called after layout with the child's new size.
  final ValueChanged<Size> onChange;

  ///
  /// Creates the render object that measures.
  ///
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  ///
  /// Passes a new callback on.
  ///
  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderMeasureSize).onChange = onChange;
}

/* *****************************************
 *
 * Lays out like its child and reports a changed size after the frame.
 *
 */
class _RenderMeasureSize extends RenderProxyBox {
  ///
  /// Creates the render object.
  ///
  _RenderMeasureSize(this.onChange);

  ValueChanged<Size> onChange;
  Size? _last;

  ///
  /// Lays out the child and reports its size when it changed.
  ///
  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final now = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(now));
  }
}
