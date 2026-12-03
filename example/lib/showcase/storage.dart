import 'package:any_treemap/any_treemap.dart';
import 'package:material_ui/material_ui.dart';

import 'chart_parts.dart';
import 'data.dart';
import 'settings.dart';

TreemapLayoutStrategy<String> storageStrategy(StorageOptions o) {
  final axis = o.vertical ? TreemapAxis.vertical : TreemapAxis.horizontal;
  return switch (o.algorithm) {
    LayoutAlgorithm.squarified => const TreemapLayoutStrategy.squarified(),
    LayoutAlgorithm.resquarified => const TreemapLayoutStrategy.resquarified(),
    LayoutAlgorithm.slice => const TreemapLayoutStrategy.slice(),
    LayoutAlgorithm.dice => const TreemapLayoutStrategy.dice(),
    LayoutAlgorithm.alternating => TreemapLayoutStrategy.alternatingSliceDice(
      oddDepthAxis: axis,
    ),
    LayoutAlgorithm.strip => TreemapLayoutStrategy.strip(flowAxis: axis),
    LayoutAlgorithm.binaryWeight => TreemapLayoutStrategy.binaryByWeight(
      squareSplitAxis: axis,
    ),
    LayoutAlgorithm.binaryCount => TreemapLayoutStrategy.binaryByCount(
      squareSplitAxis: axis,
    ),
  };
}

Widget storageChart(
  TreemapData<String> data,
  TreemapController<String> controller,
  Appearance a,
  StorageOptions o, {
  Key? chartKey,
}) {
  final allocated = o.sizing == ChartSizing.allocated;
  final chart = demoChart(
    key: chartKey,
    data: data,
    controller: controller,
    appearance: a,
    scale: categoryScale(),
    formatValue: bytes,
    parents: true,
    animate: o.animate,
    layout: TreemapLayoutConfig(
      policy: TreemapLayoutPolicy(
        rootRule: TreemapLayoutRule(
          strategy: storageStrategy(o),
          sort: switch (o.sort) {
            SortOrder.ascending => TreemapSortPolicy.ascending,
            SortOrder.descending => TreemapSortPolicy.descending,
            SortOrder.source => TreemapSortPolicy.sourceOrder,
          },
        ),
      ),
      outerPadding: TreemapInsets.all(a.padding),
      innerSpacing: a.gap,
      levelPadding: const TreemapInsets.all(6),
      maxVisibleDepth: 2,
      minimumWidth: o.minWidth,
      minimumHeight: o.minHeight,
      nodeStrategy: switch (o.smallItems) {
        SmallItems.aggregate => const TreemapNodeStrategy.readable(),
        SmallItems.hide => const TreemapNodeStrategy.hideSmall(),
        SmallItems.show => const TreemapNodeStrategy.showAll(),
      },
    ),
    sizing: switch (o.sizing) {
      ChartSizing.allocated => const TreemapSizing.allocated(),
      ChartSizing.square => const TreemapSizing.viewport(aspectRatio: 1),
      ChartSizing.fixedHeight => TreemapSizing.viewport(height: o.height),
    },
    surrounding: TreemapSurroundingGrid(
      top: breadcrumbs(a),
      bottom: o.separateHidden
          ? null
          : TreemapSurroundingContent.hiddenItems(
              allocatedExtent: 64,
              builder: (context, state) => allocated
                  ? SingleChildScrollView(child: hiddenFiles(context, state))
                  : hiddenFiles(context, state),
            ),
    ),
  );
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (allocated) SizedBox(height: o.height, child: chart) else chart,
      if (o.separateHidden)
        TreemapHiddenItems(
          controller: controller,
          builder: (context, state) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  'Files outside the chart',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              hiddenFiles(context, state),
            ],
          ),
        ),
    ],
  );
}
