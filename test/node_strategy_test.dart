import 'package:any_treemap/any_treemap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/layout_strategies.dart';
import 'package:any_treemap/src/layout.dart' show TreemapLayoutRequest;

TreemapNormalizedTree<String> tree(List<double> weights) =>
    TreemapNormalizer.normalize(
      TreemapNode(
        key: 'root',
        children: [
          for (final entry in weights.indexed)
            TreemapNode(key: 'n${entry.$1}', weight: entry.$2),
        ],
      ),
    );

class CallbackNodes implements TreemapNodeStrategy<String> {
  CallbackNodes(this.callback);
  final Map<TreemapKey<String>, TreemapNodeDisposition> Function(
    TreemapNodeStrategyContext<String>,
  )
  callback;
  @override
  Map<TreemapKey<String>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<String> context,
  ) => callback(context);
}

class EqualColumns implements TreemapLayoutStrategy<String> {
  int calls = 0;
  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) {
    calls++;
    return {
      for (final entry in input.items.indexed)
        entry.$2.key: TreemapBounds.fromLTWH(
          input.bounds.left +
              entry.$1 * input.bounds.width / input.items.length,
          input.bounds.top,
          input.bounds.width / input.items.length,
          input.bounds.height,
        ),
    };
  }
}

class InvalidGeometry implements TreemapLayoutStrategy<String> {
  const InvalidGeometry();
  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) => {
    for (final item in input.items)
      item.key: const TreemapBounds.fromLTWH(-100, 0, 200, 100),
  };
}

TreemapGeometrySnapshot<String> layout(
  List<double> weights, {
  TreemapNodeStrategy<String> strategy = const TreemapNodeStrategy.readable(),
  double width = 20,
  double height = 0,
  double spacing = 0,
  TreemapBounds viewport = const TreemapBounds.fromLTWH(0, 0, 100, 100),
  TreemapLayoutRule<String> rule = const TreemapLayoutRule(
    strategy: TreemapLayoutStrategy<String>.dice(),
  ),
}) => TreemapLayoutEngine<String>().layout(
  tree: tree(weights),
  viewport: viewport,
  config: TreemapLayoutConfig(
    nodeStrategy: strategy,
    minimumWidth: width,
    minimumHeight: height,
    innerSpacing: spacing,
    policy: TreemapLayoutPolicy(rootRule: rule),
  ),
);

void main() {
  test('strategy copying and value equality preserve neutral defaults', () {
    final defaults = TreemapLayoutConfig<String>();
    expect(
      defaults,
      TreemapLayoutConfig<String>(
        nodeStrategy: const TreemapNodeStrategy.showAll(),
      ),
    );
    final readable = defaults.copyWith(
      nodeStrategy: const TreemapNodeStrategy.readable(),
    );
    expect(readable, readable.copyWith());
    expect(readable.hashCode, readable.copyWith().hashCode);
    expect(readable.nodeStrategy, const TreemapNodeStrategy<String>.readable());
  });

  test('invalid custom geometry is rejected before clipping can hide it', () {
    expect(
      () => layout([
        70,
        30,
      ], rule: const TreemapLayoutRule(strategy: InvalidGeometry())),
      throwsA(isA<TreemapLayoutException>()),
    );
  });

  test(
    'exhausted parent headers report children without hiding the parent',
    () {
      final source = TreemapNormalizer.normalize(
        TreemapNode<String>(
          key: 'root',
          children: [
            TreemapNode(
              key: 'parent',
              children: [
                TreemapNode(key: 'a', weight: 1),
                TreemapNode(key: 'b', weight: 1),
              ],
            ),
          ],
        ),
      );
      final snapshot = TreemapLayoutRequest<String>(
        tree: source,
        viewport: const TreemapBounds.fromLTWH(0, 0, 100, 100),
        parentHeaderHeight: 100,
        config: const TreemapLayoutConfig(
          nodeStrategy: TreemapNodeStrategy.readable(),
        ),
      ).execute(TreemapLayoutEngine<String>());
      expect(snapshot.nodes.single.key.sourceKey, 'parent');
      expect(snapshot.nodes.single.headerBounds!.height, 100);
      expect(snapshot.hiddenItems.map((item) => item.node.key), ['a', 'b']);
    },
  );

  test(
    'extreme weights remain valid for every built-in rectangle algorithm',
    () {
      for (final algorithm in layoutStrategies) {
        final snapshot = layout(
          [9999999999, .001],
          width: 24,
          height: 24,
          viewport: const TreemapBounds.fromLTWH(0, 0, 600, 400),
          rule: TreemapLayoutRule(strategy: algorithm),
        );
        expect(snapshot.nodes.single.key.sourceKey, 'n0');
        expect(snapshot.hiddenItems.single.node.key, 'n1');
      }
    },
  );

  test('extreme ratios hide tiny items without an encompassing Other', () {
    final result = layout([99999999, .00001], width: 24, height: 24);
    expect(result.nodes.single.key.sourceKey, 'n0');
    expect(result.hiddenItems.single.node.key, 'n1');
    expect(result.hiddenItems.single.weight, .00001);
    expect(result.hiddenItems.single.path.map((entry) => entry.key.sourceKey), [
      'root',
      'n1',
    ]);
  });

  test('first valid prefix absorbs a fitting sibling and preserves order', () {
    final result = layout([70, 25, 3, 2]);
    expect(result.nodes.first.key.sourceKey, 'n0');
    expect(result.nodes.last.aggregateMembers.map((node) => node.key), [
      'n1',
      'n2',
      'n3',
    ]);
    expect(result.nodes.last.weight, 30);
    expect(result.hiddenItems, isEmpty);
  });

  test('area can pass while exact width fails', () {
    final result = layout(
      [97, 1, 2],
      width: 24,
      height: 24,
      viewport: const TreemapBounds.fromLTWH(0, 0, 600, 400),
    );
    // 3% has ample area, but the dice column is only 18 px wide.
    expect(result.nodes.single.key.sourceKey, 'n0');
    expect(result.hiddenItems, hasLength(2));
  });

  test('zero weights and no space report immediate sources once', () {
    for (final strategy in [
      const TreemapNodeStrategy<String>.readable(),
      const TreemapNodeStrategy<String>.hideSmall(),
    ]) {
      expect(layout([0, 0], strategy: strategy).hiddenItems, hasLength(2));
      final noSpace = layout(
        [1, 2],
        strategy: strategy,
        viewport: const TreemapBounds.zero(),
      );
      expect(noSpace.nodes, isEmpty);
      expect(noSpace.hiddenItems, hasLength(2));
      expect(
        layout([1], strategy: strategy, width: 101).hiddenItems.single.node.key,
        'n0',
      );
    }
    expect(
      layout([0, 0], strategy: const TreemapNodeStrategy.showAll()).nodes,
      isEmpty,
    );
    expect(
      layout([], strategy: const TreemapNodeStrategy.readable()).hiddenItems,
      isEmpty,
    );
  });

  test('minimum equality passes and spacing is included', () {
    expect(
      layout([
        80,
        20,
      ], strategy: const TreemapNodeStrategy.hideSmall()).hiddenItems,
      isEmpty,
    );
    final spaced = layout(
      [80, 20],
      strategy: const TreemapNodeStrategy.hideSmall(),
      spacing: 4,
    );
    expect(spaced.hiddenItems.single.node.key, 'n1');
    expect(spaced.nodes.single.bounds.width, 100);
  });

  test('all-small groups do not swallow the last individual', () {
    final result = layout([50, 50], width: 60);
    expect(result.nodes, isEmpty);
    expect(result.hiddenItems, hasLength(2));
  });

  test(
    'previews are cached, immutable, and do not recursively invoke strategy',
    () {
      var calls = 0;
      final geometry = EqualColumns();
      final strategy = CallbackNodes((context) {
        calls++;
        final show = {
          for (final item in context.items)
            item.key: TreemapNodeDisposition.show,
        };
        final initial = context.preview(show);
        expect(context.preview(Map.of(show)), same(initial));
        expect(() => initial.tiles.clear(), throwsUnsupportedError);
        return show;
      });
      layout(
        [70, 25, 3, 2],
        strategy: strategy,
        rule: TreemapLayoutRule(strategy: geometry),
      );
      expect(calls, 1);
      expect(geometry.calls, 1);
    },
  );

  test(
    'mixed source decisions preserve hidden data and aggregate membership',
    () {
      final result = layout(
        [70, 25, 3, 2],
        strategy: CallbackNodes(
          (context) => {
            for (final item in context.items)
              item.key: switch (item.node!.key) {
                'n0' => TreemapNodeDisposition.show,
                'n3' => TreemapNodeDisposition.hide,
                _ => TreemapNodeDisposition.aggregate,
              },
          },
        ),
      );
      expect(result.hiddenItems.single.node.key, 'n3');
      expect(result.nodes.last.aggregateMembers.map((node) => node.key), [
        'n1',
        'n2',
      ]);
      expect(() => result.hiddenItems.clear(), throwsUnsupportedError);
    },
  );

  test('invalid source maps, singleton groups and custom errors propagate', () {
    for (final callback
        in <
          Map<TreemapKey<String>, TreemapNodeDisposition> Function(
            TreemapNodeStrategyContext<String>,
          )
        >[
          (_) => {},
          (_) => {
            const TreemapKey.source('wrong'): TreemapNodeDisposition.show,
          },
          (c) => {
            for (final item in c.items)
              item.key: item.node!.key == 'n0'
                  ? TreemapNodeDisposition.aggregate
                  : TreemapNodeDisposition.show,
          },
          (_) => throw const TreemapLayoutException('custom failure'),
        ]) {
      expect(
        () => layout([70, 30], strategy: CallbackNodes(callback)),
        throwsA(isA<TreemapLayoutException>()),
      );
    }
  });

  test('custom geometry bypasses proportional area rejection and trials are bounded', () {
    final geometry = EqualColumns();
    final result = layout(
      [99999999, .00001, .00002],
      width: 40,
      rule: TreemapLayoutRule(strategy: geometry),
    );
    expect(result.nodes, hasLength(2));
    expect(result.nodes.last.isAggregate, isTrue);
    expect(geometry.calls, 2);
    final impossible = EqualColumns();
    expect(
      layout(
        [70, 25, 3, 2],
        width: 101,
        rule: TreemapLayoutRule(strategy: impossible),
      ).hiddenItems,
      hasLength(4),
    );
    expect(impossible.calls, lessThanOrEqualTo(4));
  });

  test(
    'nested hidden branches and depth limits do not duplicate descendants',
    () {
      final source = TreemapNormalizer.normalize(
        TreemapNode<String>(
          key: 'root',
          children: [
            TreemapNode(key: 'a', weight: 1000),
            TreemapNode(
              key: 'branch',
              children: [
                TreemapNode(key: 'b', weight: 1),
                TreemapNode(key: 'c', weight: 1),
              ],
            ),
          ],
        ),
      );
      final engine = TreemapLayoutEngine<String>();
      final hidden = engine.layout(
        tree: source,
        viewport: const TreemapBounds.fromLTWH(0, 0, 100, 100),
        config: const TreemapLayoutConfig(
          nodeStrategy: TreemapNodeStrategy.hideSmall(),
          minimumWidth: 20,
        ),
      );
      expect(hidden.hiddenItems.single.node.key, 'branch');
      expect(hidden.hiddenItems.single.weight, 2);
      final limited = engine.layout(
        tree: source,
        viewport: const TreemapBounds.fromLTWH(0, 0, 100, 100),
        config: const TreemapLayoutConfig(maxVisibleDepth: 1),
      );
      expect(limited.hiddenItems, isEmpty);
      expect(limited.index, isNot(contains(const TreemapKey.source('b'))));
    },
  );

  test('aggregate reveal cannot recreate full membership', () {
    final source = tree([70, 25, 3, 2]);
    final all = CallbackNodes(
      (c) => {
        for (final item in c.items) item.key: TreemapNodeDisposition.aggregate,
      },
    );
    final engine = TreemapLayoutEngine<String>();
    final first = engine.layout(
      tree: source,
      viewport: const TreemapBounds.fromLTWH(0, 0, 100, 100),
      config: TreemapLayoutConfig(nodeStrategy: all),
    );
    final aggregate = first.nodes.single;
    expect(
      () => engine.layout(
        tree: source,
        viewport: first.viewport,
        config: TreemapLayoutConfig(nodeStrategy: all),
        focus: TreemapFocus.aggregate(
          key: aggregate.key,
          members: aggregate.aggregateMembers,
          path: first.path,
        ),
      ),
      throwsA(isA<TreemapLayoutException>()),
    );
  });

  for (final algorithm in layoutStrategies) {
    test(
      '$algorithm respects minimums and preserves accounting across ordering',
      () {
        for (final sort in TreemapSortPolicy.values) {
          for (final direction in TreemapLayoutDirection.values) {
            for (final axis in TreemapAxis.values) {
              final result = layout(
                [70, 25, 3, 2],
                rule: TreemapLayoutRule(
                  strategy: withLayoutAxis(algorithm, axis),
                  sort: sort,
                  direction: direction,
                  comparator: sort == TreemapSortPolicy.custom
                      ? (a, b) => b.key.compareTo(a.key)
                      : null,
                ),
              );
              expect(TreemapGeometryDiagnostics.validate(result), isEmpty);
              expect(
                result.nodes.every((node) => node.bounds.width + 1e-9 >= 20),
                isTrue,
              );
              expect(
                result.nodes.fold<double>(0, (sum, node) => sum + node.weight) +
                    result.hiddenItems.fold<double>(
                      0,
                      (sum, item) => sum + item.weight,
                    ),
                100,
              );
              expect(
                result.nodes.any((node) => !node.isAggregate) ||
                    result.nodes.isEmpty,
                isTrue,
              );
            }
          }
        }
      },
    );
  }

  test(
    'async and sync strategies retain source and hidden membership',
    () async {
      final engine = TreemapLayoutEngine<String>();
      final source = tree([99999999, .00001]);
      const config = TreemapLayoutConfig<String>(
        nodeStrategy: TreemapNodeStrategy.readable(),
        minimumWidth: 24,
        minimumHeight: 24,
      );
      const viewport = TreemapBounds.fromLTWH(0, 0, 600, 400);
      final sync = engine.layout(
        tree: source,
        viewport: viewport,
        config: config,
      );
      final async = await engine.layoutAsync(
        tree: source,
        viewport: viewport,
        config: config,
        fallbackToSynchronous: false,
      );
      expect(
        async.nodes.map((node) => node.key),
        sync.nodes.map((node) => node.key),
      );
      expect(
        async.hiddenItems.map((item) => item.node.key),
        sync.hiddenItems.map((item) => item.node.key),
      );
    },
  );
}
