import 'package:any_treemap/any_treemap.dart';
import 'package:material_ui/material_ui.dart';

import '../recipes/cupertino.dart';
import '../recipes/material.dart';
import 'data.dart';
import 'settings.dart';

TreemapColorScale categoryScale() =>
    TreemapColorScale.exact(const {}, fallback: const Color(0xFF8392B7));

TreemapBreadcrumbs<String> breadcrumbs(Appearance a) => TreemapBreadcrumbs(
  config: TreemapBreadcrumbsConfig(
    overflow: TreemapOverflowMode.wrap,
    itemBuilder: (context, entry, current, onPressed) =>
        a.design == Design.material
        ? MaterialTreemapBreadcrumbItem(
            label: entry.label ?? entry.key.sourceKey ?? 'Other',
            isCurrent: current,
            onPressed: onPressed,
            buttonStyle: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 8),
              minimumSize: const Size(0, 40),
            ),
          )
        : CupertinoTreemapBreadcrumbItem(
            label: entry.label ?? entry.key.sourceKey ?? 'Other',
            isCurrent: current,
            onPressed: onPressed,
            padding: const EdgeInsets.symmetric(vertical: 8),
          ),
    wrapperBuilder: (context, child) =>
        Align(alignment: AlignmentDirectional.centerStart, child: child),
  ),
);

/// Shared presentation, with each demo supplying its domain choices explicitly.
TreemapChart<String> demoChart({
  Key? key,
  required TreemapData<String> data,
  required TreemapController<String> controller,
  required Appearance appearance,
  required TreemapLayoutConfig<String> layout,
  required TreemapColorScale scale,
  required String Function(double) formatValue,
  TreemapSizing sizing = const TreemapSizing.viewport(height: 420),
  TreemapSurroundingLayer<String>? surrounding,
  String Function(TreemapNodeDetails<String>)? labelValue,
  String Function(TreemapNodeDetails<String>)? tooltipValue,
  bool centered = false,
  bool parents = false,
  bool selection = false,
  bool? navigation,
  bool animate = false,
}) {
  final a = appearance;
  final resolver = TreemapAppearanceResolver<String>(
    colorScale: scale,
    nodeStyleResolver: (context, details, states) {
      // Style the visible container, not every source branch: a collapsed
      // branch is still a colored, data-bearing tile at the depth limit.
      final presentation = TreemapPresentationScope.of<String>(context);
      final expanded =
          details.headerBounds != null ||
          (presentation.displayedSnapshot?.visibleNodes.any(
                (node) => node.parentKey == details.key,
              ) ??
              false);
      if (!expanded) return null;
      final dark = Theme.of(context).brightness == Brightness.dark;
      return TreemapAppearance(
        color: dark
            ? (details.depth.isOdd
                  ? const Color(0xFF272D3B)
                  : const Color(0xFF353D4D))
            : (details.depth.isOdd
                  ? const Color(0xFFE7EAF2)
                  : const Color(0xFFF3F5FA)),
        border: states.isEmpty
            ? BorderSide(
                width: 1,
                color: dark ? const Color(0xFF4B566A) : const Color(0xFFCCD2E0),
              )
            : BorderSide.none,
      );
    },
    style: TreemapStyle(
      tileAppearance: TreemapAppearance(
        borderRadius: BorderRadius.circular(a.radius),
      ),
      selectedAppearance: const TreemapAppearance(
        border: BorderSide(color: Color(0xFFFFD36B), width: 3),
      ),
      focusedAppearance: const TreemapAppearance(
        border: BorderSide(color: Color(0xFFFFFFFF), width: 2),
      ),
    ),
  );
  Widget label(
    BuildContext context,
    TreemapNodeDetails<String> details,
    Set<TreemapVisualState> states, {
    bool header = false,
  }) {
    final color = resolver
        .resolve(
          context,
          details,
          states,
          resolvedScale: TreemapPresentationScope.of<String>(context)
              .resolveColorScale(scale),
        )
        .color!;
    final foreground = treemapContrastingTextColor(color);
    final titleStyle = TextStyle(
      inherit: false,
      fontFamily: 'Inter',
      fontSize: a.labelSize,
      height: 1.25,
      fontWeight: FontWeight.w600,
      color: foreground,
      decoration: TextDecoration.none,
    );
    final valueStyle = titleStyle.copyWith(
      fontSize: a.labelSize - 1,
      fontWeight: FontWeight.w400,
      color: foreground.withValues(alpha: .85),
    );
    return Padding(
      padding: EdgeInsets.all(a.labelPadding),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final name = details.label ?? 'Other';
          final value =
              labelValue?.call(details) ?? formatValue(details.weight);
          double lineHeight(String text, TextStyle style) {
            final painter = TextPainter(
              text: TextSpan(text: text, style: style),
              textDirection: Directionality.of(context),
              textScaler: MediaQuery.textScalerOf(context),
              maxLines: 1,
              ellipsis: '…',
            )..layout(maxWidth: bounds.maxWidth);
            final height = painter.height;
            painter.dispose();
            return height;
          }

          if (bounds.maxWidth < 16 ||
              bounds.maxHeight < lineHeight(name, titleStyle)) {
            return const SizedBox.shrink();
          }
          final valuePainter = TextPainter(
            text: TextSpan(text: value, style: valueStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1,
          )..layout();
          final valueFitsWidth = valuePainter.width <= bounds.maxWidth;
          valuePainter.dispose();
          final showValue =
              !header &&
              valueFitsWidth &&
              bounds.maxHeight >=
                  lineHeight(name, titleStyle) +
                      5 +
                      lineHeight(value, valueStyle);
          return Align(
            alignment: centered
                ? Alignment.center
                : AlignmentDirectional.topStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: centered
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: titleStyle,
                ),
                if (showValue) ...[
                  const SizedBox(height: 5),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: valueStyle,
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  return TreemapChart<String>(
    key: key,
    data: data,
    controller: controller,
    layout: layout,
    sizing: sizing,
    surrounding: surrounding,
    tiles: TreemapTiles(appearance: resolver),
    labels: !a.labels
        ? null
        : TreemapWidgetLabels<String>(
            config: TreemapLabelConfig(
              padding: EdgeInsets.all(a.labelPadding),
              titleStyle: TextStyle(
                inherit: false,
                fontFamily: 'Inter',
                fontSize: a.labelSize,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            parentLabels: parents
                ? const TreemapParentLabelConfig(showValue: false)
                : null,
            builder: label,
            parentBuilder: (context, details, states) =>
                label(context, details, states, header: true),
          ),
    interaction: TreemapInteractionConfig(
      selectOnNodeTap: selection,
      zoomOnNodeTap: navigation ?? !selection,
      onNodeTap: (_) {},
    ),
    tooltip: TreemapTooltip(
      builder: (context, details) => Text(
        '${details.label ?? 'Other'}\n${tooltipValue?.call(details) ?? formatValue(details.weight)}',
      ),
      config: TreemapTooltipConfig(
        containerBuilder: a.design == Design.material
            ? materialTreemapTooltip
            : cupertinoTreemapTooltip,
      ),
    ),
    semantics: TreemapSemantics(
      valueResolver: (details) => formatValue(details.weight),
    ),
    transition: animate ? TreemapTransitions.standard : null,
    nonSevereIssueBuilder: demoNonSevereIssue,
    severeIssueBuilder: (context, issues) => const IssueMessage(
      title: 'We couldn’t display this data',
      message: 'Review the issue details in Checks, or clear the check to try again.',
      error: true,
    ),
  );
}

Widget demoNonSevereIssue(
  BuildContext context,
  List<TreemapValidationIssue<String>> issues,
) {
  if (issues.any(
    (issue) => issue.code == TreemapValidationCode.allItemsHidden,
  )) {
    return Text(
      issues.map((issue) => issue.code.name).toSet().join(', '),
      textAlign: TextAlign.center,
      style: const TextStyle(decoration: TextDecoration.none),
    );
  }
  return IssueMessage(
    title: issues.first.code == TreemapValidationCode.empty
        ? 'No data to display'
        : 'All values are zero',
    message: 'Clear the data check to return to this demo.',
  );
}

class IssueMessage extends StatelessWidget {
  const IssueMessage({
    super.key,
    required this.title,
    required this.message,
    this.error = false,
  });
  final String title, message;
  final bool error;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            error ? Icons.error_outline : Icons.inbox_outlined,
            size: 32,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

Widget hiddenFiles(
  BuildContext context,
  TreemapHiddenItemsState<String> state,
) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 8),
  child: Text(
    '${state.items.length} files below the minimum tile size · ${bytes(state.totalWeight)}\n'
    '${state.items.map((item) => item.node.label ?? item.node.key).join(' · ')}',
    style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.6),
  ),
);
