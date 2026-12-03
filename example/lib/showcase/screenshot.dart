import 'package:any_treemap/any_treemap.dart';
import 'package:material_ui/material_ui.dart';

import '../recipes/cupertino.dart';
import '../recipes/material.dart';
import 'chart_parts.dart';
import 'data.dart';
import 'settings.dart';

/// A compact reproduction of the original screenshot, without dashboard chrome.
Widget screenshotChart(
  TreemapData<String> data,
  TreemapController<String> controller,
  Appearance a, {
  Key? chartKey,
  bool animate = true,
}) {
  final material = a.design == Design.material;
  final scale = categoryScale();
  final appearance = TreemapAppearanceResolver<String>(
    colorScale: scale,
    style: TreemapStyle(
      tileAppearance: TreemapAppearance(
        borderRadius: BorderRadius.circular(a.radius),
      ),
    ),
    nodeStyleResolver: (context, details, states) {
      if (details.isAggregate) {
        final memberColor = details.aggregateMembers.first.color! as Color;
        return TreemapAppearance(
          color: memberColor.withValues(alpha: 1),
          opacity: .2,
        );
      }
      // Containers remain transparent; only leaves carry the opacity palette.
      if (details.hasChildren) return const TreemapAppearance(opacity: 0);
      final color = details.color! as Color;
      return TreemapAppearance(
        color: color.withValues(alpha: 1),
        opacity: color.a,
      );
    },
  );
  Widget legend(int group) {
    final color = screenshotColors[group];
    final bar = TreemapLegendView<String>(
      scale: TreemapColorScale.interpolated(
        minimum: 0,
        maximum: 1,
        colors: [color, color.withValues(alpha: .2)],
        fallback: color,
        labelFormatter: (value) => '${(100 - value * 80).round()}%',
      ),
      config: TreemapLegendConfig.bar(
        horizontalBarSize: const Size(120, 8),
        wrapperBuilder: (context, child) => child,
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
    return material
        ? MaterialTreemapScaleLegend(
            title: group == 0 ? 'Blue' : 'Pink',
            child: bar,
          )
        : CupertinoTreemapScaleLegend(
            title: group == 0 ? 'Blue' : 'Pink',
            child: bar,
          );
  }

  return LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth < 480;
      return TreemapChart<String>(
        key: chartKey,
        data: data,
        controller: controller,
        transition: animate ? TreemapTransitions.standard : null,
        sizing: const TreemapSizing.viewport(aspectRatio: 1.12),
        layout: TreemapLayoutConfig(
          outerPadding: TreemapInsets.all(a.padding),
          innerSpacing: a.gap,
          minimumWidth: narrow ? 48 : 108,
          minimumHeight: narrow ? 24 : 48,
          nodeStrategy: const TreemapNodeStrategy.readable(),
          policy: TreemapLayoutPolicy(
            rootRule: TreemapLayoutRule(
              strategy: narrow
                  ? const TreemapLayoutStrategy.slice()
                  : const TreemapLayoutStrategy.dice(),
            ),
            byParentKey: const {
              'screenshot-blue': TreemapLayoutRule(
                strategy: TreemapLayoutStrategy.squarified(),
              ),
              'screenshot-pink': TreemapLayoutRule(
                strategy: TreemapLayoutStrategy.squarified(),
              ),
            },
          ),
        ),
        tiles: TreemapTiles(appearance: appearance),
        labels: a.labels
            ? TreemapCanvasLabels<String>(
                config: TreemapLabelConfig(
                  padding: EdgeInsets.all(a.labelPadding),
                  showValue: false,
                  titleStyle: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: a.labelSize,
                    height: 1.2,
                    decoration: TextDecoration.none,
                  ),
                  titleFormatter: (details) =>
                      details.isAggregate ? 'Other...' : details.label ?? '',
                  colorResolver: (_) => a.dark
                      ? const Color(0xFFFFFFFF)
                      : const Color(0xCC000000),
                ),
              )
            : null,
        interaction: const TreemapInteractionConfig(zoomOnNodeTap: true),
        semantics: const TreemapSemantics<String>(),
        surrounding: TreemapSurroundingGrid(
          top: TreemapSurroundingContent.builder(
            builder: (context, visual) => data.issues.isNotEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 24,
                      runSpacing: 12,
                      children: [
                        // Let the wrapping header measure the natural breadcrumb width.
                        IntrinsicWidth(
                          child: breadcrumbs(a).build(context, visual),
                        ),
                        Wrap(
                          spacing: 20,
                          runSpacing: 12,
                          children: [legend(0), legend(1)],
                        ),
                      ],
                    ),
                  ),
          ),
        ),
        nonSevereIssueBuilder: demoNonSevereIssue,
        severeIssueBuilder: (context, issues) => const IssueMessage(
          title: 'We couldn’t display this data',
          message: 'Review the issue details in Checks, or clear the check to try again.',
          error: true,
        ),
      );
    },
  );
}
