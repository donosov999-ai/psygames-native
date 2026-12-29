import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Center the board itself between the shell's top and bottom bars when
/// there is room. Keep all three sections reachable in shorter windows.
class SortingCourseField extends StatelessWidget {
  const SortingCourseField({
    super.key,
    required this.height,
    required this.maxWidth,
    required this.header,
    required this.board,
    required this.controls,
  });

  final double height;
  final double maxWidth;
  final Widget header;
  final Widget board;
  final Widget controls;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: _SortingSections(
          minimumHeight: height.isFinite ? height : 0,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: header,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: board,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: controls,
            ),
          ],
        ),
      ),
    ),
  );
}

class _SortingSections extends MultiChildRenderObjectWidget {
  const _SortingSections({
    required this.minimumHeight,
    required super.children,
  });
  final double minimumHeight;

  @override
  _RenderSortingSections createRenderObject(BuildContext context) =>
      _RenderSortingSections(minimumHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSortingSections renderObject,
  ) {
    renderObject.minimumHeight = minimumHeight;
  }
}

class _SortingParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderSortingSections extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _SortingParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _SortingParentData> {
  _RenderSortingSections(this._minimumHeight);

  double _minimumHeight;
  set minimumHeight(double value) {
    if (_minimumHeight == value) return;
    _minimumHeight = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _SortingParentData) {
      child.parentData = _SortingParentData();
    }
  }

  @override
  void performLayout() {
    final header = firstChild!;
    final board = childAfter(header)!;
    final controls = lastChild!;
    final width = constraints.maxWidth;
    for (final child in [header, board, controls]) {
      child.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    }
    final content =
        header.size.height + board.size.height + controls.size.height;
    size = constraints.constrain(Size(width, max(_minimumHeight, content)));
    final spare = max(0.0, size.height - content);
    final idealOffset =
        (size.height - board.size.height) / 2 - header.size.height;
    final boardTop = header.size.height + idealOffset.clamp(0.0, spare);
    (header.parentData! as _SortingParentData).offset = Offset(
      0,
      boardTop - header.size.height,
    );
    (board.parentData! as _SortingParentData).offset = Offset(0, boardTop);
    (controls.parentData! as _SortingParentData).offset = Offset(
      0,
      boardTop + board.size.height,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
