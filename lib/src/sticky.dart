import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Draws the header of the group being read over the top of [list], until the next header pushes it away.
class StickyHeaders extends RenderObjectWidget {
  /// Creates sticky headers over a list.
  const StickyHeaders({super.key, required this.rows, required this.rowOf, required this.header, required this.list});

  /// How many rows there are.
  final int rows;

  /// The group of a row, and its place in the group. A header has place -1.
  final (int, int) Function(int index) rowOf;

  /// Builds the header of a group.
  final Widget Function(int group) header;

  /// The rows, with every header in its own place among them.
  final SliverList list;

  @override
  RenderObjectElement createElement() => _StickyElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSticky(rows, rowOf);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) => (renderObject as _RenderSticky)
    ..rows = rows
    ..rowOf = rowOf;
}

enum _Slot { list, header }

class _StickyElement extends RenderObjectElement {
  _StickyElement(StickyHeaders super.widget);

  Element? _list, _header;
  int? _group;
  bool _stale = false;

  @override
  _RenderSticky get renderObject => super.renderObject as _RenderSticky;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    renderObject.show = _show;
    _list = updateChild(null, (widget as StickyHeaders).list, _Slot.list);
  }

  @override
  void update(StickyHeaders newWidget) {
    super.update(newWidget);
    _stale = true;
    renderObject.markNeedsLayout();
    _list = updateChild(_list, newWidget.list, _Slot.list);
  }

  /// Runs during layout, as only then is it known which rows are where.
  void _show(int? group) {
    if (group == _group && !_stale) return;
    _group = group;
    _stale = false;
    owner!.buildScope(this, () {
      final header = group == null
          ? null
          : KeyedSubtree(
              key: ValueKey(group),
              // The list has the same header for screen readers.
              child: ExcludeSemantics(child: (widget as StickyHeaders).header(group)),
            );
      _header = updateChild(_header, header, _Slot.header);
    });
  }

  @override
  void unmount() {
    renderObject.show = null;
    super.unmount();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_list case final list?) visitor(list);
    if (_header case final header?) visitor(header);
  }

  @override
  void forgetChild(Element child) {
    if (child == _list) _list = null;
    if (child == _header) _header = null;
    super.forgetChild(child);
  }

  @override
  void insertRenderObjectChild(RenderObject child, Object? slot) => _place(child, slot);

  @override
  void moveRenderObjectChild(RenderObject child, Object? oldSlot, Object? newSlot) {}

  @override
  void removeRenderObjectChild(RenderObject child, Object? slot) => _place(null, slot);

  void _place(RenderObject? child, Object? slot) {
    if (slot == _Slot.list) {
      renderObject.list = child as RenderSliverMultiBoxAdaptor?;
    } else {
      renderObject.header = child as RenderBox?;
    }
  }
}

class _RenderSticky extends RenderSliver with RenderSliverHelpers {
  _RenderSticky(this.rows, this.rowOf);

  int rows;
  (int, int) Function(int index) rowOf;
  void Function(int? group)? show;

  RenderSliverMultiBoxAdaptor? _list;
  set list(RenderSliverMultiBoxAdaptor? value) {
    if (_list case final old?) dropChild(old);
    _list = value;
    if (value != null) adoptChild(value);
  }

  RenderBox? _header;
  set header(RenderBox? value) {
    if (_header case final old?) dropChild(old);
    _header = value;
    if (value != null) adoptChild(value);
  }

  /// How far the header is from the top of what is painted.
  double _top = 0;

  @override
  void setupParentData(RenderObject child) {
    if (child.parentData is! SliverPhysicalParentData) child.parentData = SliverPhysicalParentData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    visitChildren((child) => child.attach(owner));
  }

  @override
  void detach() {
    super.detach();
    visitChildren((child) => child.detach());
  }

  @override
  void redepthChildren() => visitChildren(redepthChild);

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    if (_list case final list?) visitor(list);
    if (_header case final header?) visitor(header);
  }

  @override
  void performLayout() {
    assert(
      constraints.axisDirection == AxisDirection.down && constraints.growthDirection == GrowthDirection.forward,
      'Headers can only stick in a list that scrolls down. Set sticky to false for this one.',
    );
    final list = _list!..layout(constraints, parentUsesSize: true);
    geometry = list.geometry;
    if (geometry!.scrollOffsetCorrection != null) return;

    // The first line of the list that is in sight, under any app bar that covers its top.
    final pin = math.max(0.0, constraints.overlap);
    final edge = constraints.scrollOffset + pin;
    int? group;
    var end = double.infinity;
    for (var row = list.firstChild; row != null; row = list.childAfter(row)) {
      final top = list.childScrollOffset(row)!;
      final (g, place) = rowOf(list.indexOf(row));
      if (top <= edge) {
        // A header that is where it belongs does not need to stick.
        group = place < 0 && top == edge ? null : g;
      } else if (place < 0) {
        end = top;
        break;
      }
    }
    // Only exact, and only needed, once the last row is there.
    if (end.isInfinite && list.lastChild != null && list.indexOf(list.lastChild!) == rows - 1) {
      end = geometry!.scrollExtent;
      if (end <= edge) group = null;
    }

    invokeLayoutCallback<SliverConstraints>((_) => show!(group));
    if (_header case final header?) {
      header.layout(constraints.asBoxConstraints(), parentUsesSize: true);
      _top = math.min(pin, end - constraints.scrollOffset - header.size.height);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!geometry!.visible) return;
    context.paintChild(_list!, offset);
    if (_header case final header?) context.paintChild(header, offset.translate(0, _top));
  }

  @override
  double childMainAxisPosition(RenderObject child) => child == _header ? _top : 0;

  @override
  double childScrollOffset(RenderObject child) => 0;

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    if (child == _header) transform.multiply(Matrix4.translationValues(0, _top, 0));
  }

  @override
  bool hitTestChildren(SliverHitTestResult result,
      {required double mainAxisPosition, required double crossAxisPosition}) {
    if (_header case final header?) {
      final y = mainAxisPosition - _top;
      if (y >= 0 && y < header.size.height) {
        hitTestBoxChild(
          BoxHitTestResult.wrap(result),
          header,
          mainAxisPosition: mainAxisPosition,
          crossAxisPosition: crossAxisPosition,
        );
        // The row under the header cannot be seen, so it takes no taps.
        return true;
      }
    }
    return _list!.hitTest(result, mainAxisPosition: mainAxisPosition, crossAxisPosition: crossAxisPosition);
  }
}
