import 'package:any_treemap/any_treemap.dart';
import 'package:flutter_test/flutter_test.dart';

const _viewport = TreemapBounds.fromLTWH(0, 0, 100, 100);
const _tolerance = 1e-9;

TreemapNormalizedTree<String> _tree(List<double> weights) =>
    TreemapNormalizer.normalize(
      TreemapNode(
        key: 'root',
        children: [
          for (final entry in weights.indexed)
            TreemapNode(key: 'n${entry.$1}', weight: entry.$2),
        ],
      ),
    );

TreemapLayoutConfig<String> _config({
  TreemapLayoutStrategy<String> strategy = const TreemapLayoutStrategy<String>.dice(),
  double width = 0,
  double height = 0,
  double area = 0,
}) => TreemapLayoutConfig(
  outerPadding: TreemapInsets.zero,
  levelPadding: TreemapInsets.zero,
  innerSpacing: 0,
  minimumWidth: width,
  minimumHeight: height,
  minimumArea: area,
  nodeStrategy: const TreemapNodeStrategy.readable(),
  policy: TreemapLayoutPolicy(
    rootRule: TreemapLayoutRule(
      strategy: strategy,
      sort: TreemapSortPolicy.sourceOrder,
    ),
  ),
);

void _expectMinimums(
  TreemapGeometrySnapshot<String> snapshot,
  TreemapLayoutConfig<String> config,
) {
  expect(snapshot.visibleNodes, isNotEmpty);
  for (final node in snapshot.visibleNodes) {
    expect(
      node.bounds.width,
      greaterThanOrEqualTo(config.minimumWidth - _tolerance),
      reason: '${node.key} width',
    );
    expect(
      node.bounds.height,
      greaterThanOrEqualTo(config.minimumHeight - _tolerance),
      reason: '${node.key} height',
    );
    expect(
      node.bounds.area,
      greaterThanOrEqualTo(config.minimumArea - _tolerance),
      reason: '${node.key} area',
    );
  }
}

void _expectProportional(
  TreemapGeometrySnapshot<String> snapshot, {
  double total = 100,
}) {
  expect(TreemapGeometryDiagnostics.validate(snapshot), isEmpty);
  expect(snapshot.nodes.fold<double>(0, (sum, n) => sum + n.weight), total);
  expect(
    snapshot.nodes.fold<double>(0, (sum, n) => sum + n.bounds.area),
    closeTo(_viewport.area, _tolerance),
  );
  for (final node in snapshot.nodes) {
    expect(
      node.bounds.area,
      closeTo(node.weight / total * _viewport.area, _tolerance),
    );
    expect(node.bounds.left, greaterThanOrEqualTo(0));
    expect(node.bounds.top, greaterThanOrEqualTo(0));
    expect(node.bounds.right, lessThanOrEqualTo(100));
    expect(node.bounds.bottom, lessThanOrEqualTo(100));
  }
}

void main() {
  for (final strategy in [
    const TreemapLayoutStrategy<String>.dice(),
    const TreemapLayoutStrategy<String>.slice(),
  ]) {
    test('$strategy enforces minimum size on Other after regrouping', () {
      final config = _config(
        strategy: strategy,
        width: strategy == const TreemapLayoutStrategy<String>.dice() ? 20 : 0,
        height: strategy == const TreemapLayoutStrategy<String>.slice() ? 20 : 0,
      );
      final snapshot = TreemapLayoutEngine<String>().layout(
        tree: _tree([70, 25, 3, 2]),
        viewport: _viewport,
        config: config,
      );

      _expectMinimums(snapshot, config);
      expect(snapshot.nodes, hasLength(2));
      expect(snapshot.nodes.singleWhere((n) => !n.isAggregate).weight, 70);
      final other = snapshot.nodes.singleWhere((n) => n.isAggregate);
      expect(other.weight, 30);
      expect(other.aggregateMembers.map((n) => n.key), ['n1', 'n2', 'n3']);
      expect(other.aggregateMembers.map((n) => n.weight), [25, 3, 2]);
      _expectProportional(snapshot);
    });
  }

  for (final config in [
    _config(width: 20, height: 80),
    _config(strategy: const TreemapLayoutStrategy<String>.slice(), width: 80, height: 20),
    _config(area: 2000),
  ]) {
    test('enforces combined dimensions or area: $config', () {
      final snapshot = TreemapLayoutEngine<String>().layout(
        tree: _tree([70, 25, 3, 2]),
        viewport: _viewport,
        config: config,
      );
      _expectMinimums(snapshot, config);
      _expectProportional(snapshot);
      expect(
        snapshot.nodes
            .singleWhere((n) => n.isAggregate)
            .aggregateMembers
            .map((n) => n.weight),
        [25, 3, 2],
      );
    });
  }

  test('an undersized single-member Other absorbs the next sibling', () {
    final config = _config(width: 20);
    final snapshot = TreemapLayoutEngine<String>().layout(
      tree: _tree([70, 25, 5]),
      viewport: _viewport,
      config: config,
    );
    _expectMinimums(snapshot, config);
    _expectProportional(snapshot);
    expect(
      snapshot.nodes
          .singleWhere((n) => n.isAggregate)
          .aggregateMembers
          .map((n) => n.weight),
      [25, 5],
    );
  });

  test('rechecks fitting siblings even when the new Other fits', () {
    final tree = _tree([26, 39, 5, 8, 11, 39]);
    final config = _config(
      strategy: const TreemapLayoutStrategy<String>.squarified(),
      width: 20,
      height: 20,
    );
    final engine = TreemapLayoutEngine<String>();
    final initial = engine.layout(
      tree: tree,
      viewport: _viewport,
      config: config.copyWith(
        nodeStrategy: const TreemapNodeStrategy.showAll(),
      ),
    );
    final fitting = initial.index[const TreemapKey.source('n3')]!;
    expect(fitting.bounds.width, greaterThan(20));
    expect(fitting.bounds.height, greaterThan(20));
    // Grouping n2 + n4 gives Other 25.4 px height, but shrinks n3 to 12.7.
    final snapshot = engine.layout(
      tree: tree,
      viewport: _viewport,
      config: config,
    );
    _expectMinimums(snapshot, config);
    _expectProportional(snapshot, total: 128);
    expect(
      snapshot.nodes
          .singleWhere((n) => n.isAggregate)
          .aggregateMembers
          .map((n) => n.key),
      ['n2', 'n3', 'n4'],
    );
  });

  test(
    'equal-weight absorption is deterministic and retains source objects',
    () {
      final tree = _tree([60, 15, 15, 6, 4]);
      final engine = TreemapLayoutEngine<String>();
      final config = _config(width: 12);
      TreemapGeometrySnapshot<String> run() =>
          engine.layout(tree: tree, viewport: _viewport, config: config);
      final first = run();
      final other = first.nodes.singleWhere((n) => n.isAggregate);
      expect(other.aggregateMembers, [
        tree.nodes['n1'],
        tree.nodes['n3'],
        tree.nodes['n4'],
      ]);
      expect(other.key.aggregateParent, const TreemapKey.source('root'));
      expect(run().nodes.singleWhere((n) => n.isAggregate).key, other.key);
      _expectMinimums(first, config);
      _expectProportional(first);
    },
  );

  test('minimums apply to final rectangles after spacing', () {
    final config = _config(width: 20).copyWith(innerSpacing: 4);
    final snapshot = TreemapLayoutEngine<String>().layout(
      tree: _tree([60, 20, 20]),
      viewport: _viewport,
      config: config,
    );
    _expectMinimums(snapshot, config);
    expect(snapshot.nodes.map((n) => n.weight), [60, 40]);
    expect(TreemapGeometryDiagnostics.validate(snapshot), isEmpty);
  });

  test('impossible minimums hide every source, including a singleton', () {
    for (final weights in <List<double>>[
      [70, 25, 3, 2],
      [100],
    ]) {
      final snapshot = TreemapLayoutEngine<String>().layout(
        tree: _tree(weights),
        viewport: _viewport,
        config: _config(width: 101),
      );
      expect(snapshot.nodes, isEmpty);
      expect(snapshot.hiddenItems.map((item) => item.node.key), [
        for (var i = 0; i < weights.length; i++) 'n$i',
      ]);
    }
  });

  test('reveal preserves individual categories and terminates', () {
    final tree = _tree([70, 25, 3, 2]);
    final config = _config(width: 20);
    final engine = TreemapLayoutEngine<String>();
    final controller = TreemapController<String>()..synchronize(tree);
    addTearDown(controller.dispose);
    TreemapGeometrySnapshot<String> run() => engine.layout(
      tree: tree,
      viewport: _viewport,
      config: config,
      focus: controller.layoutFocus,
    );
    final other = run().nodes.singleWhere((node) => node.isAggregate);
    controller.revealAggregate(
      other.key,
      memberKeys: other.aggregateMembers.map((node) => node.key),
    );
    final revealed = run();
    expect(revealed.nodes.map((node) => node.key.sourceKey), ['n1']);
    expect(revealed.hiddenItems.map((item) => item.node.key), ['n2', 'n3']);
    controller.zoomOut();
    expect(run().nodes.singleWhere((node) => node.isAggregate).key, other.key);
  });
}
