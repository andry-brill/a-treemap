import 'package:flutter/widgets.dart';

import '../appearance/color_scale.dart';
import '../appearance/legend.dart';
import '../appearance/overlay.dart';
import '../presentation/context.dart';
import '../presentation/contracts.dart';
import '../presentation/state.dart';
import 'surrounding_grid.dart';
import '../presentation/sizing.dart';

/// Places a color-scale legend around a chart viewport.
final class TreemapLegend<K>
    implements TreemapSurroundingContent<K>, TreemapSurroundingLayer<K> {
  const TreemapLegend({required this.scale, required this.config});

  final TreemapColorScale scale;
  final TreemapLegendConfig config;

  @override
  Widget build(BuildContext context, TreemapVisualContext<K> visual) =>
      TreemapLegendView<K>(
        scale: scale,
        config: config,
        presentation: visual.presentation,
      );

  @override
  Widget wrap(
    BuildContext context,
    Widget treemap,
    TreemapVisualContext<K> visual, {
    required TreemapSizing sizing,
  }) =>
      TreemapSurroundingGrid<K>.fromMap({config.position: this})
          .wrap(context, treemap, visual, sizing: sizing);
}

/// Standalone legend widget for compositions outside a chart.
class TreemapLegendView<K> extends StatelessWidget {
  const TreemapLegendView({
    super.key,
    required this.scale,
    required this.config,
    this.presentation,
  });

  final TreemapColorScale scale;
  final TreemapLegendConfig config;

  /// Chart output for a legend outside its presentation scope. Inside a chart,
  /// the nearest scope is used automatically when this argument is absent.
  /// Without either, automatic scales must first be resolved with resolveDomain.
  final TreemapPresentationState<K>? presentation;

  @override
  Widget build(BuildContext context) {
    final state = presentation ?? TreemapPresentationScope.maybeOf<K>(context);
    if (state?.data.hasSevereIssues == true) return const SizedBox.shrink();
    if (state != null) {
      return _build(
        context,
        state.resolveColorScale(scale),
        state.hoveredColor,
      );
    }
    return _build(context, scale, null);
  }

  Widget _build(
    BuildContext context,
    TreemapColorScale scale,
    Object? hoveredColor,
  ) {
    Widget legend = config.kind == TreemapLegendKind.discrete
        ? _buildDiscrete(context, scale)
        : _buildBar(context, scale, hoveredColor);
    if (config.title case final title?) {
      final titleWidget = config.titleBuilder(context, title);
      legend = config.direction == Axis.horizontal
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                titleWidget,
                SizedBox(width: config.spacing),
                Flexible(child: legend),
              ],
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                titleWidget,
                SizedBox(height: config.spacing),
                Flexible(child: legend),
              ],
            );
    }
    return Semantics(
      label: config.title == null
          ? config.semanticsLabel
          : '${config.semanticsLabel}: ${config.title}',
      child: config.wrapperBuilder(context, legend),
    );
  }

  Widget _buildDiscrete(BuildContext context, TreemapColorScale scale) {
    final items = [
      for (final entry in scale.legendEntries)
        Padding(
          padding: EdgeInsetsDirectional.only(end: config.spacing),
          child: config.itemBuilder(
            context,
            entry,
            config.labelBuilder(context, entry),
          ),
        ),
    ];
    if (config.overflow == TreemapOverflowMode.wrap) {
      return Wrap(
        direction: config.direction,
        spacing: config.spacing,
        runSpacing: config.runSpacing,
        children: items,
      );
    }
    return SingleChildScrollView(
      scrollDirection: config.direction,
      child: config.direction == Axis.horizontal
          ? Row(mainAxisSize: MainAxisSize.min, children: items)
          : Column(mainAxisSize: MainAxisSize.min, children: items),
    );
  }

  Widget _buildBar(
    BuildContext context,
    TreemapColorScale scale,
    Object? hoveredColor,
  ) {
    final entries = scale.legendEntries;
    final colors = <Color>[], stops = <double>[];
    void band(double start, double end, Color color) {
      colors.addAll([color, color]);
      stops.addAll([start, end]);
    }

    if (config.segmented &&
        scale is TreemapNumericRangeColorScale &&
        scale.maximum != scale.minimum) {
      var start = 0.0;
      for (final range in scale.ranges) {
        final low = treemapColorFraction(scale, range.minimum);
        final high = treemapColorFraction(scale, range.maximum);
        if (start < low) band(start, low, scale.fallback);
        band(low, high, range.color);
        start = high;
      }
    } else if (config.segmented) {
      for (final e in entries.indexed) {
        band(e.$1 / entries.length, (e.$1 + 1) / entries.length, e.$2.color);
      }
    } else {
      colors.addAll(treemapSampleScale(scale, count: config.sampleCount));
      if (colors.length == 1) colors.add(colors.single);
      for (var i = 0; i < colors.length; i++) {
        stops.add(i / (colors.length - 1));
      }
    }
    final barSize = config.direction == Axis.horizontal
        ? config.horizontalBarSize
        : config.verticalBarSize;
    if (colors.isEmpty) {
      return scale.isContinuous
          ? SizedBox.fromSize(size: barSize)
          : const SizedBox.shrink();
    }
    final bar = config.barBuilder(
      context,
      TreemapLegendBarData(
        colors: colors,
        stops: stops,
        direction: config.direction,
        textDirection: Directionality.of(context),
      ),
    );
    Widget withPointer(Object? value) {
      var fraction = treemapColorFraction(scale, value);
      if (config.segmented &&
          scale.minimum == null &&
          entries.isNotEmpty &&
          value != null) {
        final index = entries.indexWhere((e) => e.value == value);
        final byColor = index >= 0
            ? index
            : entries.indexWhere((e) => e.color == scale.colorFor(value));
        if (byColor >= 0) fraction = (byColor + .5) / entries.length;
      }
      final pointer =
          value == null ||
              (scale.isContinuous && (value is! num || !value.isFinite))
          ? null
          : config.pointerBuilder(context, scale.colorFor(value), fraction);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: bar),
          if (pointer != null)
            config.direction == Axis.horizontal
                ? PositionedDirectional(
                    start: fraction * barSize.width - config.pointerExtent / 2,
                    top: -config.horizontalPointerOffset,
                    child: pointer,
                  )
                : Positioned(
                    left: -config.verticalPointerOffset,
                    bottom:
                        fraction * barSize.height - config.pointerExtent / 2,
                    child: RotatedBox(quarterTurns: 1, child: pointer),
                  ),
        ],
      );
    }

    final content = withPointer(hoveredColor);
    final labels = scale.legendEntries;
    return config.direction == Axis.horizontal
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: barSize.width,
                height: barSize.height,
                child: content,
              ),
              if (config.showLabels && labels.isNotEmpty)
                SizedBox(
                  width: barSize.width,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      config.labelBuilder(context, labels.first),
                      if (labels.length > 1)
                        config.labelBuilder(context, labels.last),
                    ],
                  ),
                ),
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: barSize.width,
                height: barSize.height,
                child: content,
              ),
              if (config.showLabels && labels.isNotEmpty)
                SizedBox(
                  height: barSize.height,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      config.labelBuilder(context, labels.last),
                      if (labels.length > 1)
                        config.labelBuilder(context, labels.first),
                    ],
                  ),
                ),
            ],
          );
  }
}
