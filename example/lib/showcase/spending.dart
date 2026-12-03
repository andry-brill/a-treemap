import 'package:any_treemap/any_treemap.dart';
import 'package:material_ui/material_ui.dart';

import 'chart_parts.dart';
import 'data.dart';
import 'settings.dart';

Widget spendingChart(
  TreemapData<String> data,
  TreemapController<String> controller,
  Appearance appearance,
  SpendingOptions options, {
  Key? chartKey,
}) {
  final tree = data.tree;
  final total = tree == null ? 0.0 : tree.totals[tree.root.key]!;
  String share(double weight) =>
      '${(total == 0 ? 0 : weight / total * 100).toStringAsFixed(1)}%';
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      demoChart(
        key: chartKey,
        data: data,
        controller: controller,
        appearance: appearance,
        layout: TreemapLayoutConfig(
          outerPadding: TreemapInsets.all(appearance.padding),
          innerSpacing: appearance.gap,
          levelPadding: const TreemapInsets.all(6),
          maxVisibleDepth: options.visibleDepth,
        ),
        scale: categoryScale(),
        formatValue: money,
        selection: true,
        navigation: true,
        animate: options.animate,
        parents: true,
        surrounding: TreemapSurroundingGrid(top: breadcrumbs(appearance)),
        centered: options.centered,
        labelValue: (details) => switch (options.values) {
          ValueDisplay.amount => money(details.weight),
          ValueDisplay.percentage => share(details.weight),
          ValueDisplay.both =>
            '${money(details.weight)} · ${share(details.weight)}',
        },
        tooltipValue: (details) =>
            '${money(details.weight)} · ${share(details.weight)} of monthly spending',
      ),
      if (options.selectionDetails && data.issues.isEmpty)
        ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final key = controller.selectedKeys.firstOrNull;
            final node = tree?.nodes[key];
            return Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 16),
              child: Text(
                node == null
                    ? 'Select a group or category to explore it. Select an expense to see its share.'
                    : '${node.label}  ·  ${money(tree!.totals[key]!)}  ·  ${share(tree.totals[key]!)} of total',
                key: const ValueKey('selection-details'),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            );
          },
        ),
    ],
  );
}
