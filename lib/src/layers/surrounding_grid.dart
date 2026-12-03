import 'package:flutter/widgets.dart';

import '../appearance/overlay.dart';
import '../presentation/context.dart';
import '../presentation/contracts.dart';
import '../presentation/sizing.dart';
import 'surrounding_layout.dart';

/// Places presentation-aware content in directional slots around the treemap.
///
/// Top and bottom rows use three equal-width logical cells and take their
/// natural content height. Allocated sizing gives tiles the remaining space;
/// viewport sizing adds content around the requested tile dimensions. Full-width
/// top/bottom slots are alternatives to the directional cells.
/// Callers own the sizing and overflow behavior of the supplied content.
final class TreemapSurroundingGrid<K> implements TreemapSurroundingLayer<K> {
  const TreemapSurroundingGrid({
    this.top,
    this.bottom,
    this.middleStartExtent,
    this.middleEndExtent,
    this.topStart,
    this.topCenter,
    this.topEnd,
    this.middleStart,
    this.middleEnd,
    this.bottomStart,
    this.bottomCenter,
    this.bottomEnd,
    this.padding = EdgeInsets.zero,
    this.rowGap = 0,
    this.columnGap = 0,
    this.clipBehavior = Clip.none,
  }) : assert(
         top == null ||
             (topStart == null && topCenter == null && topEnd == null),
       ),
       assert(
         bottom == null ||
             (bottomStart == null && bottomCenter == null && bottomEnd == null),
       ),
       assert(rowGap >= 0 && rowGap < double.infinity),
       assert(columnGap >= 0 && columnGap < double.infinity);

  /// Creates a grid from dynamically selected directional cells.
  ///
  /// The supplied map is read immediately and is not retained.
  factory TreemapSurroundingGrid.fromMap(
    Map<TreemapOverlayPosition, TreemapSurroundingContent<K>> content, {
    TreemapSurroundingContent<K>? top,
    TreemapSurroundingContent<K>? bottom,
    double? middleStartExtent,
    double? middleEndExtent,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    double rowGap = 0,
    double columnGap = 0,
    Clip clipBehavior = Clip.none,
  }) => TreemapSurroundingGrid<K>(
    top: top,
    bottom: bottom,
    middleStartExtent: middleStartExtent,
    middleEndExtent: middleEndExtent,
    topStart: content[TreemapOverlayPosition.topStart],
    topCenter: content[TreemapOverlayPosition.topCenter],
    topEnd: content[TreemapOverlayPosition.topEnd],
    middleStart: content[TreemapOverlayPosition.middleStart],
    middleEnd: content[TreemapOverlayPosition.middleEnd],
    bottomStart: content[TreemapOverlayPosition.bottomStart],
    bottomCenter: content[TreemapOverlayPosition.bottomCenter],
    bottomEnd: content[TreemapOverlayPosition.bottomEnd],
    padding: padding,
    rowGap: rowGap,
    columnGap: columnGap,
    clipBehavior: clipBehavior,
  );

  final TreemapSurroundingContent<K>? top;
  final TreemapSurroundingContent<K>? bottom;
  final double? middleStartExtent;
  final double? middleEndExtent;
  final TreemapSurroundingContent<K>? topStart;
  final TreemapSurroundingContent<K>? topCenter;
  final TreemapSurroundingContent<K>? topEnd;
  final TreemapSurroundingContent<K>? middleStart;
  final TreemapSurroundingContent<K>? middleEnd;
  final TreemapSurroundingContent<K>? bottomStart;
  final TreemapSurroundingContent<K>? bottomCenter;
  final TreemapSurroundingContent<K>? bottomEnd;

  final EdgeInsetsGeometry padding;
  final double rowGap;
  final double columnGap;
  final Clip clipBehavior;

  @override
  Widget wrap(
    BuildContext context,
    Widget treemap,
    TreemapVisualContext<K> visual, {
    required TreemapSizing sizing,
  }) {
    Widget? build(
      TreemapSurroundingContent<K>? content, {
      bool side = false,
      double? extent,
    }) => resolveSurroundingContent(
      content,
      context,
      visual,
      sizing,
      side: side,
      sideExtent: extent,
    );
    return TreemapSurroundingLayout(
      treemap: treemap,
      sizing: sizing,
      top: build(top),
      bottom: build(bottom),
      topStart: build(topStart),
      topCenter: build(topCenter),
      topEnd: build(topEnd),
      bottomStart: build(bottomStart),
      bottomCenter: build(bottomCenter),
      bottomEnd: build(bottomEnd),
      middleStart: build(middleStart, side: true, extent: middleStartExtent),
      middleEnd: build(middleEnd, side: true, extent: middleEndExtent),
      middleStartExtent: middleStartExtent,
      middleEndExtent: middleEndExtent,
      padding: padding,
      rowGap: rowGap,
      columnGap: columnGap,
      clipBehavior: clipBehavior,
    );
  }
}
