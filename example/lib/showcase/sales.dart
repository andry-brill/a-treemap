import 'dart:math' as math;

import 'package:any_treemap/any_treemap.dart';
import 'package:material_ui/material_ui.dart';

import '../recipes/material.dart';
import '../recipes/cupertino.dart';
import 'chart_parts.dart';
import 'data.dart';
import 'settings.dart';

const growthColors = [
  Color(0xFFB44751),
  Color(0xFFDCA49D),
  Color(0xFFE8EAE5),
  Color(0xFF8BC3AC),
  Color(0xFF217D68),
];

TreemapColorScale salesScale(
  TreemapData<String> data,
  TreemapController<String> controller,
  SalesOptions o,
) {
  final fixed = o.domain == GrowthDomain.fixed;
  if (!o.banded) {
    return TreemapColorScale.interpolated(
      minimum: fixed ? -25 : double.negativeInfinity,
      maximum: fixed ? 25 : double.infinity,
      domainScope: o.domain == GrowthDomain.visible
          ? TreemapColorDomainScope.visible
          : TreemapColorDomainScope.global,
      colors: growthColors,
      fallback: growthColors[2],
      labelFormatter: percent,
    );
  }
  var low = -25.0, high = 25.0;
  final tree = data.tree;
  if (!fixed && tree != null) {
    final focus = controller.focusKey?.sourceKey ?? tree.root.key;
    final focusDepth = tree.depths[focus] ?? 0;
    final values = tree.nodes.values
        .where(
          (n) =>
              n.key != tree.root.key &&
              (o.domain != GrowthDomain.visible ||
                  (n.key != focus &&
                      tree.depths[n.key]! <= focusDepth + o.depth &&
                      tree.pathTo(n.key).any((p) => p.key == focus))),
        )
        .map((n) => n.color)
        .whereType<num>()
        .map((n) => n.toDouble())
        .toList();
    if (values.isNotEmpty) {
      low = values.reduce(math.min);
      high = values.reduce(math.max);
    }
    if (low == high) {
      low -= 1;
      high += 1;
    }
  }
  final step = (high - low) / growthColors.length;
  return TreemapColorScale.numericRange([
    for (var i = 0; i < growthColors.length; i++)
      TreemapNumericColorRange(
        minimum: low + step * i,
        maximum: low + step * (i + 1),
        color: growthColors[i],
        label: '${percent(low + step * i)} to ${percent(low + step * (i + 1))}',
      ),
  ], fallback: growthColors[2]);
}

Widget salesChart(
  TreemapData<String> data,
  TreemapController<String> controller,
  Appearance a,
  SalesOptions options, {
  Key? chartKey,
}) => ListenableBuilder(
  listenable: controller,
  builder: (context, _) {
    final scale = salesScale(data, controller, options);
    final material = a.design == Design.material;
    final legend = TreemapLegend<String>(
      scale: scale,
      config: options.banded
          ? TreemapLegendConfig.discrete(
              wrapperBuilder: (context, child) => child,
              titleBuilder: material
                  ? materialTreemapLegendTitle
                  : cupertinoTreemapLegendTitle,
              labelBuilder: material
                  ? materialTreemapLegendLabel
                  : cupertinoTreemapLegendLabel,
            )
          : TreemapLegendConfig.bar(
              wrapperBuilder: (context, child) => child,
              horizontalBarSize: const Size(180, 8),
              titleBuilder: material
                  ? materialTreemapLegendTitle
                  : cupertinoTreemapLegendTitle,
              labelBuilder: material
                  ? materialTreemapLegendLabel
                  : cupertinoTreemapLegendLabel,
              pointerBuilder: material
                  ? materialTreemapLegendPointer
                  : cupertinoTreemapLegendPointer,
            ),
    );
    return demoChart(
      key: chartKey,
      data: data,
      controller: controller,
      appearance: a,
      scale: scale,
      layout: TreemapLayoutConfig(
        outerPadding: TreemapInsets.all(a.padding),
        innerSpacing: a.gap,
        levelPadding: const TreemapInsets.all(6),
        maxVisibleDepth: options.depth,
      ),
      parents: true,
      animate: options.animate,
      formatValue: money,
      tooltipValue: (details) =>
          '${money(details.weight)} revenue\n${details.color is num ? percent((details.color as num).toDouble()) : '—'} growth',
      surrounding: TreemapSurroundingGrid(
        top: TreemapSurroundingContent.column(
          children: [
            breadcrumbs(a),
            TreemapSurroundingContent.builder(
              builder: (context, visual) {
                if (data.hasSevereIssues || data.issues.isNotEmpty) {
                  return const SizedBox.shrink();
                }
                final child = legend.build(context, visual);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: material
                        ? MaterialTreemapScaleLegend(
                            title: 'Revenue growth',
                            child: child,
                          )
                        : CupertinoTreemapScaleLegend(
                            title: 'Revenue growth',
                            child: child,
                          ),
                  ),
                );
              },
            ),
          ],
          spacing: 8,
        ),
      ),
    );
  },
);
