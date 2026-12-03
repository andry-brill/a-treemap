import 'package:any_treemap/any_treemap.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

import 'support/pump_app.dart';

import 'node_strategy_test.dart' show CallbackNodes, tree;
import 'support/layout_strategies.dart';

class _Columns implements TreemapLayoutStrategy<String> {
  const _Columns();
  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) => const TreemapLayoutStrategy<String>.dice().layout(input);
}

class _ProportionalColumns extends _Columns
    implements TreemapProportionalLayoutStrategy<String> {
  const _ProportionalColumns();
}

class _InvalidProportional extends _Columns
    implements TreemapProportionalLayoutStrategy<String> {
  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) => {
    for (final item in input.items)
      item.key: const TreemapBounds.fromLTWH(-50, 0, 100, 100),
  };
}

class _Ordering extends _Columns implements TreemapLayoutOrdering<String> {
  _Ordering(this.order);
  final List<TreemapLayoutItem<String>> Function(TreemapStrategyInput<String>)
  order;
  int preparations = 0;
  final previousInputs = <TreemapGeometrySnapshot<String>?>[];
  final candidateKeys = <List<TreemapKey<String>>>[];
  @override
  List<TreemapLayoutItem<String>> orderItems(
    TreemapStrategyInput<String> input,
  ) {
    preparations++;
    previousInputs.add(input.previous);
    expect(input.items.every((item) => item.node != null), isTrue);
    return order(input);
  }

  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) {
    previousInputs.add(input.previous);
    candidateKeys.add(input.items.map((item) => item.key).toList());
    return super.layout(input);
  }
}

TreemapLayoutConfig<String> _config(TreemapLayoutStrategy<String> strategy) =>
    TreemapLayoutConfig(
      policy: TreemapLayoutPolicy(
        rootRule: TreemapLayoutRule(strategy: strategy),
      ),
    );
const _square = TreemapBounds.fromLTWH(0, 0, 100, 100);

void main() {
  testWidgets(
    'changing only strategy options invalidates geometry while equal options reuse it',
    (tester) async {
      var axis = TreemapAxis.horizontal;
      late StateSetter rebuild;
      TreemapGeometrySnapshot<String>? target;
      final source = tree([1, 1]);
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: TreemapChart<String>(
                  data: TreemapData.fromTree(source),
                  tiles: testTreemapTiles<String>(),
                  layout: _config(
                    TreemapLayoutStrategy.binaryByWeight(squareSplitAxis: axis),
                  ),
                  onPresentationChanged: (state) =>
                      target = state.targetSnapshot,
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final first = target!;
      expect(first.nodes.first.bounds.width, 100);
      rebuild(() {});
      await tester.pumpAndSettle();
      expect(target, same(first));
      rebuild(() => axis = TreemapAxis.vertical);
      await tester.pumpAndSettle();
      expect(target, isNot(same(first)));
      expect(target!.nodes.first.bounds.width, 200);
      expect(target!.nodes.first.bounds.height, 100);
    },
  );

  test(
    'resquarified ordering handles removed keys, newcomers and coordinate ties',
    () {
      final previous = TreemapLayoutEngine<String>().layout(
        tree: tree([1, 1, 1]),
        viewport: _square,
        config: _config(const TreemapLayoutStrategy.dice()),
      );
      final ordering =
          const TreemapLayoutStrategy<String>.resquarified()
              as TreemapLayoutOrdering<String>;
      final items = [
        for (final entry in ['new', 'n2', 'n1'].indexed)
          TreemapLayoutItem<String>(
            key: TreemapKey.source(entry.$2),
            weight: 1,
            sourceIndex: entry.$1,
          ),
      ];
      final ordered = ordering.orderItems(
        TreemapStrategyInput(
          items: items,
          bounds: _square,
          childDepth: 1,
          previous: previous,
        ),
      );
      expect(ordered.map((item) => item.key.sourceKey), ['n1', 'n2', 'new']);
      final tied = TreemapGeometrySnapshot<String>(
        viewport: _square,
        nodes: previous.nodes.map(
          (node) => node.copyWith(bounds: const TreemapBounds.zero()),
        ),
        path: const [],
        focusKey: null,
      );
      expect(
        ordering
            .orderItems(
              TreemapStrategyInput(
                items: items,
                bounds: _square,
                childDepth: 1,
                previous: tied,
              ),
            )
            .map((item) => item.key.sourceKey),
        ['n2', 'n1', 'new'],
      );
      expect(
        ordering.orderItems(
          TreemapStrategyInput(items: items, bounds: _square, childDepth: 1),
        ),
        items,
      );
    },
  );

  test('const factories, defaults, value equality and rule hashing', () {
    expect(
      const TreemapLayoutRule<String>().resolve().strategy,
      const TreemapLayoutStrategy<String>.squarified(),
    );
    expect(
      identical(
        const TreemapLayoutStrategy<String>.strip(),
        const TreemapLayoutStrategy<String>.strip(
          flowAxis: TreemapAxis.horizontal,
        ),
      ),
      isTrue,
    );
    for (final strategy in layoutStrategies) {
      expect(strategy, isA<TreemapProportionalLayoutStrategy<String>>());
      final a = TreemapLayoutRule<String>(strategy: strategy);
      final b = TreemapLayoutRule<String>(strategy: strategy);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    }
    final horizontal = _config(const TreemapLayoutStrategy.strip());
    final vertical = _config(
      const TreemapLayoutStrategy.strip(flowAxis: TreemapAxis.vertical),
    );
    expect(horizontal, isNot(vertical));
    expect(horizontal.copyWith(), horizontal);
  });

  test(
    'strategy replacement is atomic through depth, parent and callback rules',
    () {
      const root = TreemapLayoutRule<String>(
        strategy: _Columns(),
        sort: TreemapSortPolicy.sourceOrder,
      );
      final input = TreemapLayoutContext<String>(
        parent: TreemapNode(key: 'branch'),
        children: const [],
        childDepth: 2,
        bounds: _square,
        focusKey: null,
        inheritedRule: root.resolve(),
      );
      final policy = TreemapLayoutPolicy<String>(
        rootRule: root,
        byChildDepth: const {
          2: TreemapLayoutRule(
            strategy: TreemapLayoutStrategy.strip(
              flowAxis: TreemapAxis.vertical,
            ),
          ),
        },
        byParentKey: const {
          'branch': TreemapLayoutRule(strategy: TreemapLayoutStrategy.strip()),
        },
      );
      expect(
        policy.resolve(input).strategy,
        const TreemapLayoutStrategy<String>.strip(),
      );
      expect(policy.resolve(input).sort, TreemapSortPolicy.sourceOrder);
      final withCallback = TreemapLayoutPolicy<String>(
        rootRule: root,
        byChildDepth: policy.byChildDepth,
        byParentKey: policy.byParentKey,
        resolver: (_) =>
            const TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
      );
      expect(
        withCallback.resolve(input).strategy,
        const TreemapLayoutStrategy<String>.dice(),
      );
      expect(
        const TreemapLayoutRule<String>().resolve(root.resolve()).strategy,
        same(root.strategy),
      );
      final reset = TreemapLayoutPolicy<String>(
        rootRule: const TreemapLayoutRule(
          strategy: TreemapLayoutStrategy.slice(),
        ),
        inheritResolvedRule: false,
      );
      expect(
        reset.resolve(input).strategy,
        const TreemapLayoutStrategy<String>.slice(),
      );
    },
  );

  test('binary orientation changes only for square regions', () {
    for (final base in [
      const TreemapLayoutStrategy<String>.binaryByWeight(),
      const TreemapLayoutStrategy<String>.binaryByCount(),
    ]) {
      TreemapGeometrySnapshot<String> run(
        TreemapAxis axis,
        TreemapBounds bounds,
      ) => TreemapLayoutEngine<String>().layout(
        tree: tree([1, 1]),
        viewport: bounds,
        config: _config(withLayoutAxis(base, axis)),
      );
      expect(run(TreemapAxis.horizontal, _square).nodes.first.bounds.width, 50);
      expect(run(TreemapAxis.vertical, _square).nodes.first.bounds.height, 50);
      const rectangle = TreemapBounds.fromLTWH(0, 0, 200, 100);
      expect(
        run(TreemapAxis.horizontal, rectangle).nodes.first.bounds,
        run(TreemapAxis.vertical, rectangle).nodes.first.bounds,
      );
    }
  });

  test('alternating axes follow absolute depth after drill-down', () {
    final source = TreemapNormalizer.normalize(
      TreemapNode<String>(
        key: 'root',
        children: [
          TreemapNode(
            key: 'branch',
            children: [
              TreemapNode(key: 'a', weight: 1),
              TreemapNode(key: 'b', weight: 1),
            ],
          ),
          TreemapNode(key: 'peer', weight: 2),
        ],
      ),
    );
    for (final axis in TreemapAxis.values) {
      final config = _config(
        TreemapLayoutStrategy.alternatingSliceDice(oddDepthAxis: axis),
      );
      final engine = TreemapLayoutEngine<String>();
      final initial = engine.layout(
        tree: source,
        viewport: _square,
        config: config,
      );
      final focused = engine.layout(
        tree: source,
        viewport: _square,
        config: config,
        focus: TreemapFocus.source('branch'),
      );
      final child = focused.nodes.first;
      expect(child.depth, 2);
      expect(
        axis == TreemapAxis.horizontal
            ? child.bounds.height
            : child.bounds.width,
        50,
      );
      final before = initial.index[const TreemapKey.source('a')]!;
      final peer = initial.index[const TreemapKey.source('b')]!;
      expect(
        axis == TreemapAxis.horizontal
            ? before.bounds.left == peer.bounds.left
            : before.bounds.top == peer.bounds.top,
        isTrue,
      );
    }
  });

  test(
    'ordering runs once before previews and previous input stays committed',
    () {
      final source = tree([70, 25, 3, 2]);
      final engine = TreemapLayoutEngine<String>();
      final previous = engine.layout(tree: source, viewport: _square);
      final strategy = _Ordering((input) => input.items.reversed.toList());
      final result = engine.layout(
        tree: source,
        viewport: _square,
        previous: previous,
        config: _config(strategy).copyWith(
          nodeStrategy: const TreemapNodeStrategy.readable(),
          minimumWidth: 20,
        ),
      );
      expect(strategy.preparations, 1);
      expect(strategy.candidateKeys.length, greaterThan(1));
      expect(
        strategy.previousInputs.every((input) => identical(input, previous)),
        isTrue,
      );
      expect(strategy.candidateKeys.last.last.isAggregate, isTrue);
      expect(result.nodes.last.isAggregate, isTrue);
    },
  );

  test('ordering rejects omitted, duplicated and replaced instances', () {
    for (final order
        in <
          List<TreemapLayoutItem<String>> Function(TreemapStrategyInput<String>)
        >[
          (input) => input.items.take(1).toList(),
          (input) => [input.items.first, input.items.first],
          (input) => [
            TreemapLayoutItem(
              key: input.items.first.key,
              node: input.items.first.node,
              weight: 99,
              sourceIndex: 0,
            ),
            input.items.last,
          ],
        ]) {
      expect(
        () => TreemapLayoutEngine<String>().layout(
          tree: tree([1, 2]),
          viewport: _square,
          config: _config(_Ordering(order)),
        ),
        throwsA(isA<TreemapLayoutException>()),
      );
    }
  });

  test(
    'proportional capability enables area bounds without relaxing validation',
    () {
      for (final entry in [
        (const _Columns(), true),
        (const _ProportionalColumns(), false),
      ]) {
        final check = CallbackNodes((context) {
          expect(
            context.aggregatePassesAreaBound({
              const TreemapKey.source('n1'),
              const TreemapKey.source('n2'),
            }),
            entry.$2,
          );
          return {
            for (final item in context.items)
              item.key: TreemapNodeDisposition.show,
          };
        });
        TreemapLayoutEngine<String>().layout(
          tree: tree([1000000, 1, 1]),
          viewport: _square,
          config: _config(
            entry.$1,
          ).copyWith(nodeStrategy: check, minimumWidth: 24, minimumHeight: 24),
        );
      }
      expect(
        () => TreemapLayoutEngine<String>().layout(
          tree: tree([1, 2]),
          viewport: _square,
          config: _config(_InvalidProportional()),
        ),
        throwsA(isA<TreemapLayoutException>()),
      );
    },
  );

  test(
    'all configurable built-ins work in isolates without fallback',
    () async {
      for (final strategy in layoutStrategies) {
        final configured = withLayoutAxis(strategy, TreemapAxis.vertical);
        final engine = TreemapLayoutEngine<String>();
        final source = tree([70, 25, 3, 2]);
        final previous = engine.layout(
          tree: source,
          viewport: _square,
          config: _config(configured),
        );
        final sync = engine.layout(
          tree: source,
          viewport: _square,
          config: _config(configured),
          previous: previous,
        );
        final async = await engine.layoutAsync(
          tree: source,
          viewport: _square,
          config: _config(configured),
          previous: previous,
          fallbackToSynchronous: false,
        );
        expect(
          async.nodes.map((node) => node.bounds),
          sync.nodes.map((node) => node.bounds),
        );
      }
    },
  );
}
