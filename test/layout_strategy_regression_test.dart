import 'dart:convert';
import 'dart:io';

import 'package:any_treemap/any_treemap.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/layout_strategies.dart';

TreemapNormalizedTree<String> _tree({
  bool updated = false,
  bool nested = false,
}) => TreemapNormalizer.normalize(
  TreemapNode<String>(
    key: 'root',
    children: [
      for (final entry
          in (updated ? [65.0, 24.0, 4.0, 3.0, 2.0] : [70.0, 25.0, 3.0, 2.0])
              .indexed)
        if (nested && entry.$1 == 1)
          TreemapNode(
            key: 'n1',
            children: [
              TreemapNode(key: 'a', weight: 15),
              TreemapNode(key: 'b', weight: 10),
            ],
          )
        else
          TreemapNode(key: 'n${entry.$1}', weight: entry.$2),
    ],
  ),
);
Object _encode(TreemapGeometrySnapshot<String> snapshot) => {
  'nodes': [
    for (final node in snapshot.nodes)
      {
        'key': node.isAggregate
            ? node.aggregateMembers.map((n) => n.key).toList()
            : node.key.sourceKey,
        'bounds': [
          node.bounds.left,
          node.bounds.top,
          node.bounds.width,
          node.bounds.height,
        ].map((v) => double.parse(v.toStringAsFixed(8))).toList(),
        'depth': node.depth,
      },
  ],
  'hidden': snapshot.hiddenItems.map((item) => item.node.key).toList(),
};
void main() {
  test('layout strategies preserve captured pre-migration geometry', () {
    final actual = <String, Object>{};
    for (final algorithm in layoutStrategies) {
      for (final axis in TreemapAxis.values) {
        for (final origin in TreemapLayoutDirection.values) {
          for (final sort in [
            TreemapSortPolicy.sourceOrder,
            TreemapSortPolicy.descending,
          ]) {
            final engine = TreemapLayoutEngine<String>();
            final config = TreemapLayoutConfig<String>(
              innerSpacing: 2,
              policy: TreemapLayoutPolicy(
                rootRule: TreemapLayoutRule(
                  strategy: withLayoutAxis(algorithm, axis),
                  direction: origin,
                  sort: sort,
                ),
              ),
            );
            final bounds = origin.index.isEven
                ? const TreemapBounds.fromLTWH(4, 7, 240, 240)
                : const TreemapBounds.fromLTWH(4, 7, 401, 239);
            final first = engine.layout(
              tree: _tree(),
              viewport: bounds,
              config: config,
            );
            final next = engine.layout(
              tree: _tree(updated: true),
              viewport: bounds,
              config: config,
              previous: first,
            );
            final nested = engine.layout(
              tree: _tree(nested: true),
              viewport: bounds,
              config: config,
            );
            final grouped = engine.layout(
              tree: _tree(),
              viewport: bounds,
              config: config.copyWith(
                minimumWidth: 35,
                minimumHeight: 20,
                nodeStrategy: const TreemapNodeStrategy.readable(),
              ),
              previous: first,
            );
            actual['${layoutStrategyNames[layoutStrategies.indexOf(algorithm)]}/${axis == TreemapAxis.horizontal ? 'horizontalFirst' : 'verticalFirst'}/${origin.name}/${sort.name}'] =
                [
                  _encode(first),
                  _encode(next),
                  _encode(nested),
                  _encode(grouped),
                ];
          }
        }
      }
    }
    final fixture = File('test/fixtures/layout_strategy_geometry.json');
    expect(actual, jsonDecode(fixture.readAsStringSync()));
  });
}
