import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../presentation/sizing.dart';

/// Shared layout for built-in and custom surrounding compositions.
/// In viewport mode content may overflow; parents own scrolling and clipping.
final class TreemapSurroundingLayout extends StatelessWidget {
  const TreemapSurroundingLayout({
    super.key,
    required this.treemap,
    required this.sizing,
    this.top,
    this.bottom,
    this.topStart,
    this.topCenter,
    this.topEnd,
    this.middleStart,
    this.middleEnd,
    this.bottomStart,
    this.bottomCenter,
    this.bottomEnd,
    this.middleStartExtent,
    this.middleEndExtent,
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
       assert(columnGap >= 0 && columnGap < double.infinity),
       assert(
         middleStartExtent == null ||
             (middleStartExtent >= 0 && middleStartExtent < double.infinity),
       ),
       assert(
         middleEndExtent == null ||
             (middleEndExtent >= 0 && middleEndExtent < double.infinity),
       );
  final Widget treemap;
  final TreemapSizing sizing;
  final Widget? top;
  final Widget? bottom;
  final Widget? topStart;
  final Widget? topCenter;
  final Widget? topEnd;
  final Widget? middleStart;
  final Widget? middleEnd;
  final Widget? bottomStart;
  final Widget? bottomCenter;
  final Widget? bottomEnd;
  final double? middleStartExtent;
  final double? middleEndExtent;
  final EdgeInsetsGeometry padding;
  final double rowGap;
  final double columnGap;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final topRow = _SurroundingOuterRow(
      start: topStart,
      center: topCenter,
      end: topEnd,
      crossAxisAlignment: CrossAxisAlignment.start,
      columnGap: columnGap,
    );
    final bottomRow = _SurroundingOuterRow(
      start: bottomStart,
      center: bottomCenter,
      end: bottomEnd,
      crossAxisAlignment: CrossAxisAlignment.end,
      columnGap: columnGap,
    );
    final middleStartWidget = middleStart;
    final middleEndWidget = middleEnd;

    final header = top ?? (topRow.hasContent ? topRow : null);
    final footer = bottom ?? (bottomRow.hasContent ? bottomRow : null);
    if (sizing.isViewport) return _viewportLayout(context, header, footer);
    Widget result = Padding(
      padding: padding,
      child: Column(
        spacing: rowGap,
        children: [
          ?header,
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: columnGap,
              children: [
                if (middleStartWidget != null)
                  _SurroundingMiddleCell(
                    alignment: AlignmentDirectional.centerStart,
                    child: _side(middleStartWidget, middleStartExtent),
                  ),
                Expanded(child: treemap),
                if (middleEndWidget != null)
                  _SurroundingMiddleCell(
                    alignment: AlignmentDirectional.centerEnd,
                    child: _side(middleEndWidget, middleEndExtent),
                  ),
              ],
            ),
          ),
          ?footer,
        ],
      ),
    );
    if (clipBehavior != Clip.none) {
      result = ClipRect(clipBehavior: clipBehavior, child: result);
    }
    final allocated = result;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
          throw FlutterError(
            'TreemapChart allocated sizing requires finite width and height. '
            'Use SizedBox or Expanded, or choose TreemapSizing.viewport for natural height.',
          );
        }
        return allocated;
      },
    );
  }

  Widget _side(Widget child, double? extent) =>
      extent == null ? child : SizedBox(width: extent, child: child);

  Widget _viewportLayout(BuildContext context, Widget? header, Widget? footer) {
    if ((middleStart != null && middleStartExtent == null) ||
        (middleEnd != null && middleEndExtent == null)) {
      throw FlutterError(
        'Viewport sizing requires middleStartExtent / '
        'middleEndExtent for occupied side slots.',
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final insets = padding.resolve(Directionality.of(context));
        final sides =
            (middleStart == null ? 0.0 : middleStartExtent! + columnGap) +
            (middleEnd == null ? 0.0 : middleEndExtent! + columnGap);
        final width =
            sizing.width ??
            (sizing.height != null && sizing.aspectRatio != null
                ? sizing.height! * sizing.aspectRatio!
                : math.max(
                    0.0,
                    constraints.maxWidth - insets.horizontal - sides,
                  ));
        if (!width.isFinite) {
          throw FlutterError(
            'Viewport sizing needs a finite available width, '
            'an explicit width, or height with aspectRatio.',
          );
        }
        final height = sizing.height ?? width / sizing.aspectRatio!;
        if (!height.isFinite || !(width + sides + insets.horizontal).isFinite) {
          throw FlutterError(
            'Viewport dimensions must resolve to finite sizes.',
          );
        }
        final totalWidth = width + sides + insets.horizontal;
        Widget result = _NaturalComposition(
          width: totalWidth,
          child: Padding(
            padding: insets,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: rowGap,
              children: [
                ?header,
                SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: columnGap,
                    children: [
                      if (middleStart != null)
                        SizedBox(width: middleStartExtent, child: middleStart),
                      SizedBox(width: width, height: height, child: treemap),
                      if (middleEnd != null)
                        SizedBox(width: middleEndExtent, child: middleEnd),
                    ],
                  ),
                ),
                ?footer,
              ],
            ),
          ),
        );
        if (clipBehavior != Clip.none) {
          result = ClipRect(clipBehavior: clipBehavior, child: result);
        }
        return result;
      },
    );
  }
}

final class _SurroundingOuterRow extends StatelessWidget {
  const _SurroundingOuterRow({
    required this.start,
    required this.center,
    required this.end,
    required this.crossAxisAlignment,
    required this.columnGap,
  });

  final Widget? start;
  final Widget? center;
  final Widget? end;
  final CrossAxisAlignment crossAxisAlignment;
  final double columnGap;

  bool get hasContent => start != null || center != null || end != null;

  @override
  Widget build(BuildContext context) {
    if (start == null && end == null) {
      return SizedBox(
        width: double.infinity,
        child: Align(alignment: Alignment.center, child: center),
      );
    }
    return Row(
      crossAxisAlignment: crossAxisAlignment,
      spacing: columnGap,
      children: [
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: start,
          ),
        ),
        Expanded(
          child: Align(alignment: Alignment.center, child: center),
        ),
        Expanded(
          child: Align(alignment: AlignmentDirectional.centerEnd, child: end),
        ),
      ],
    );
  }
}

final class _SurroundingMiddleCell extends StatelessWidget {
  const _SurroundingMiddleCell({required this.alignment, required this.child});

  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Align(widthFactor: 1, alignment: alignment, child: child);
}

/// The child gets natural height; only the reported size is parent-constrained.
class _NaturalComposition extends SingleChildRenderObjectWidget {
  const _NaturalComposition({required this.width, required super.child});
  final double width;
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderNaturalComposition(width);
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderNaturalComposition renderObject,
  ) {
    renderObject.width = width;
  }
}

class _RenderNaturalComposition extends RenderProxyBox {
  _RenderNaturalComposition(this._width);
  double _width;
  set width(double value) {
    if (_width == value) return;
    _width = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tightFor(width: _width), parentUsesSize: true);
    size = constraints.constrain(child!.size);
  }
}
