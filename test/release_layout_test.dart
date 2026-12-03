import 'dart:isolate';
import 'dart:math';

import 'package:any_treemap/treemap_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../benchmark/baseline.dart' show percentile;
import 'support/layout_strategies.dart';

const viewport = TreemapBounds.fromLTWH(5, 7, 400, 200);
TreemapNormalizedTree<String> flat(Iterable<double> weights) =>
    TreemapNormalizer.normalize(
      TreemapNode(
        key: 'root',
        children: [
          for (final e in weights.indexed)
            TreemapNode(key: 'n${e.$1}', weight: e.$2),
        ],
      ),
    );

class _Collision {
  @override
  bool operator ==(Object other) => identical(this, other);
  @override
  int get hashCode => 7;
}

class _Partition<K> implements TreemapNodeStrategy<K> {
  _Partition(this.decide);
  final Map<TreemapKey<K>, TreemapNodeDisposition> Function(
    TreemapNodeStrategyContext<K>,
  )
  decide;
  @override
  Map<TreemapKey<K>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<K> c,
  ) => decide(c);
}

class _EqualColumns implements TreemapLayoutStrategy<String> {
  const _EqualColumns();
  @override
  Map<TreemapKey<String>, TreemapBounds> layout(
    TreemapStrategyInput<String> input,
  ) {
    final bounds = input.bounds, width = bounds.width / input.items.length;
    return {
      for (final e in input.items.indexed)
        e.$2.key: TreemapBounds.fromLTWH(
          bounds.left + width * e.$1,
          bounds.top,
          width,
          bounds.height,
        ),
    };
  }
}

// Independent exhaustive reference, including every possible ascending prefix.
Map<TreemapKey<String>, TreemapNodeDisposition> exhaustive(
  TreemapNodeStrategyContext<String> c,
) {
  final sorted = c.items.where((i) => i.weight > 0).toList()
    ..sort((a, b) {
      final order = a.weight.compareTo(b.weight);
      return order == 0 ? a.sourceIndex.compareTo(b.sourceIndex) : order;
    });
  final show = {
    for (final i in c.items)
      i.key: i.weight > 0
          ? TreemapNodeDisposition.show
          : TreemapNodeDisposition.hide,
  };
  bool fits(Map<TreemapKey<String>, TreemapNodeDisposition> proposal) {
    final preview = c.preview(proposal);
    return preview.makesNavigationProgress &&
        preview.tiles.every((n) => c.fitsMinimum(n.bounds));
  }

  if (fits(show)) return show;
  final grouped = Map.of(show);
  for (var i = 0; i < sorted.length - 1; i++) {
    grouped[sorted[i].key] = TreemapNodeDisposition.aggregate;
    if (i >= 1 && fits(grouped)) return grouped;
  }
  while (true) {
    final small = c
        .preview(show)
        .tiles
        .where((n) => !c.fitsMinimum(n.bounds))
        .toList();
    if (small.isEmpty) return show;
    for (final n in small) {
      show[n.key] = TreemapNodeDisposition.hide;
    }
  }
}

void main() {
  test(
    'all strategies allocate raw area for huge, tiny, mixed and nested weights',
    () {
      for (final strategy in layoutStrategies) {
        for (final weights in <List<double>>[
          [1e307, 1e307],
          [1e-308, 1e-308],
          [1, 1e-20],
          [1e-25, 1, 2e-25],
          [0, 1e-306, 2e-306, 0],
        ]) {
          final tree = flat(weights);
          final config = TreemapLayoutConfig<String>(
            policy: TreemapLayoutPolicy(
              rootRule: TreemapLayoutRule(strategy: strategy),
            ),
          );
          final engine = TreemapLayoutEngine<String>();
          void check(TreemapGeometrySnapshot<String> snapshot) {
            for (final e in weights.indexed) {
              final area =
                  snapshot.index[TreemapKey.source('n${e.$1}')]!.bounds.area;
              expect(
                area / viewport.area,
                closeTo(e.$2 / tree.totals['root']!, 1e-12),
                reason: '$strategy $weights',
              );
              if (e.$2 == 0) expect(area, 0);
            }
          }

          final direct = engine.layout(
            tree: tree,
            viewport: viewport,
            config: config,
          );
          expect(direct.nodes.length, weights.length);
          check(direct);
          final nested = TreemapNormalizer.normalize(
            TreemapNode(key: 'outer', children: [tree.root]),
          );
          check(
            engine.layout(tree: nested, viewport: viewport, config: config),
          );
        }
      }
    },
  );
  test('preparation reports the branch with an unrepresentable sum', () {
    final root = TreemapNode(
      key: 'root',
      children: [
        TreemapNode(
          key: 'branch',
          children: [
            TreemapNode(key: 'a', weight: 1e308),
            TreemapNode(key: 'b', weight: 1e308),
          ],
        ),
      ],
    );
    final data = TreemapNormalizer.prepare(root);
    expect(
      data.severeIssues.map((i) => (i.code, i.key)),
      contains((TreemapValidationCode.weightTotalOverflow, 'branch')),
    );
    expect(
      () => TreemapNormalizer.normalize(root),
      throwsA(isA<TreemapValidationException<String>>()),
    );
  });
  test('sweep reports the same pairs as a brute force oracle', () {
    final random = Random(273);
    for (var trial = 0; trial < 120; trial++) {
      final tolerance = [0.0, 1e-7, 0.5][trial % 3];
      final nodes = [
        for (var i = 0; i < 22; i++)
          TreemapGeometryNode<int>(
            key: TreemapKey.source(i),
            bounds: TreemapBounds.fromLTWH(
              random.nextInt(12).toDouble(),
              random.nextInt(12).toDouble(),
              random.nextInt(5) + (i % 3) * tolerance,
              random.nextInt(5) + (i % 2) * tolerance,
            ),
            weight: 1,
            depth: 1,
            kind: TreemapGeometryKind.source,
            label: null,
            parentKey: null,
            opacity: 1,
          ),
      ];
      final expected = {
        for (var i = 0; i < nodes.length; i++)
          for (var j = i + 1; j < nodes.length; j++)
            if (nodes[i].bounds.overlaps(nodes[j].bounds, tolerance: tolerance))
              '${nodes[i].key} overlaps ${nodes[j].key}.',
      };
      final snapshot = TreemapGeometrySnapshot(
        viewport: const TreemapBounds.fromLTWH(0, 0, 20, 20),
        nodes: nodes,
        path: [],
        focusKey: null,
      );
      final found = TreemapGeometryDiagnostics.validate(
        snapshot,
        tolerance: tolerance,
      );
      expect(found.map((issue) => issue.message).toSet(), expected);
      expect(found.length, expected.length);
      expect(
        TreemapGeometryDiagnostics.firstIssue(
          snapshot,
          tolerance: tolerance,
        )?.message,
        found.firstOrNull?.message,
      );
    }
  });
  test(
    'resquarified feedback retains order and is stationary at every origin',
    () {
      for (final origin in TreemapLayoutDirection.values) {
        final engine = TreemapLayoutEngine<String>();
        final config = TreemapLayoutConfig<String>(
          policy: TreemapLayoutPolicy(
            rootRule: TreemapLayoutRule(
              strategy: const TreemapLayoutStrategy.resquarified(),
              direction: origin,
            ),
          ),
        );
        final root = TreemapNode(
          key: 'outer',
          children: [
            flat([1, 1, 1, 1]).root,
          ],
        );
        final tree = TreemapNormalizer.normalize(root);
        var snapshot = engine.layout(
          tree: tree,
          viewport: viewport,
          config: config,
        );
        for (var i = 0; i < 3; i++) {
          final next = engine.layout(
            tree: tree,
            viewport: viewport,
            config: config,
            previous: snapshot,
          );
          expect(
            next.nodes.map((n) => (n.key, n.bounds)),
            snapshot.nodes.map((n) => (n.key, n.bounds)),
          );
          snapshot = next;
        }
        final branch = root.children.first;
        final updated = TreemapNormalizer.normalize(
          root.copyWith(
            children: [
              branch.copyWith(
                children: [
                  TreemapNode(key: 'new', weight: 1),
                  ...branch.children.skip(1).toList().reversed,
                ],
              ),
            ],
          ),
        );
        final resized = engine.layout(
          tree: updated,
          viewport: const TreemapBounds.fromLTWH(0, 0, 360, 360),
          config: config,
          previous: snapshot,
        );
        expect(resized.nodes.map((n) => n.key.sourceKey), [
          'root',
          'n1',
          'n2',
          'n3',
          'new',
        ]);
        final fallback = TreemapGeometrySnapshot(
          viewport: snapshot.viewport,
          nodes: snapshot.nodes,
          path: snapshot.path,
          focusKey: snapshot.focusKey,
        );
        final result = engine.layout(
          tree: tree,
          config: config,
          viewport: viewport,
          previous: fallback,
        );
        expect(
          result.nodes.map((n) => n.key),
          containsAll(snapshot.index.keys),
        );
      }
    },
  );
  test('caller geometry without ranks or a focus key uses the mirrored reading origin', () {
    final tree = flat([1, 1]);
    final reversed = TreemapNormalizer.normalize(
      tree.root.copyWith(children: tree.root.children.reversed.toList()),
    );
    for (final origin in TreemapLayoutDirection.values) {
      final engine = TreemapLayoutEngine<String>();
      final config = TreemapLayoutConfig<String>(
        policy: TreemapLayoutPolicy(
          rootRule: TreemapLayoutRule(
            strategy: const TreemapLayoutStrategy.resquarified(),
            direction: origin,
          ),
        ),
      );
      final first = engine.layout(
        tree: tree,
        viewport: viewport,
        config: config,
      );
      final external = TreemapGeometrySnapshot<String>(
        viewport: viewport,
        nodes: first.nodes.reversed,
        path: const [],
        focusKey: null,
      );
      final next = engine.layout(
        tree: reversed,
        viewport: viewport,
        config: config,
        previous: external,
      );
      expect(
        next.nodes.map((n) => (n.key, n.bounds)),
        first.nodes.map((n) => (n.key, n.bounds)),
      );
    }
  });

  test(
    'source equality is symmetric and aggregate membership survives collisions',
    () {
      const a = TreemapKey<int>.source(1), b = TreemapKey<num>.source(1);
      expect(a, b);
      expect(b, a);
      expect({a: 2}[b], 2);
      expect({b: 3}[a], 3);
      final p = _Collision(),
          q = _Collision(),
          x = _Collision(),
          y = _Collision(),
          z = _Collision();
      TreemapKey<_Collision> key(_Collision parent, List<_Collision> members) =>
          TreemapKey.aggregate(
            aggregateParent: TreemapKey.source(parent),
            memberKeys: members,
          );
      final members = [x, y];
      final original = key(p, members);
      members.clear();
      expect(original, key(p, [y, x]));
      expect({original}.contains(key(p, [x, z])), isFalse);
      expect(original, isNot(key(q, [x, y])));
      expect(() => original.memberKeys.clear(), throwsUnsupportedError);
    },
  );
  test('optimized readable grouping matches exhaustive search and bounds preview count', () {
    final random = Random(31);
    for (final strategy in [...layoutStrategies, const _EqualColumns()]) {
      for (var i = 0; i < 24; i++) {
        final tree = flat(
          List.generate(8, (_) => random.nextInt(12).toDouble()),
        );
        final engine = TreemapLayoutEngine<String>();
        final config = TreemapLayoutConfig<String>(
          innerSpacing: i % 3.toDouble(),
          minimumWidth: 8 + random.nextDouble() * 105,
          minimumHeight: 8 + random.nextDouble() * 40,
          minimumArea: random.nextDouble() * 2000,
          nodeStrategy: const TreemapNodeStrategy.readable(),
          policy: TreemapLayoutPolicy(
            rootRule: TreemapLayoutRule(strategy: strategy),
          ),
        );
        final fast = engine.layout(
          tree: tree,
          config: config,
          viewport: viewport,
        );
        final reference = engine.layout(
          tree: tree,
          config: config.copyWith(nodeStrategy: _Partition(exhaustive)),
          viewport: viewport,
        );
        expect(fast.index.keys, reference.index.keys);
        expect(
          fast.hiddenItems.map((h) => h.key),
          reference.hiddenItems.map((h) => h.key),
        );
      }
    }
    late TreemapNodeStrategyContext<String> context;
    final counted = _Partition<String>((c) {
      context = c;
      return const TreemapNodeStrategy<String>.readable().resolve(c);
    });
    final snapshot = TreemapLayoutEngine<String>().layout(
      tree: flat(List.filled(500, 1)),
      viewport: viewport,
      config: TreemapLayoutConfig(
        minimumWidth: 12,
        nodeStrategy: counted,
        policy: const TreemapLayoutPolicy(
          rootRule: TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
        ),
      ),
    );
    expect(snapshot.hiddenItems.length, 500);
    expect(context.previewCount, lessThanOrEqualTo(3));
  });
  test(
    'isolate returns original identities and reserves requests in call order',
    () async {
      final keys = List.generate(6, (_) => _Collision()), payload = Object();
      final tree = TreemapNormalizer.normalize(
        TreemapNode(
          key: keys[0],
          children: [
            for (final k in keys.skip(1))
              TreemapNode(key: k, weight: 1, data: payload),
          ],
        ),
      );
      final config = TreemapLayoutConfig<_Collision>(
        nodeStrategy: _Partition(
          (c) => {
            for (final item in c.items)
              item.key: switch (item.sourceIndex) {
                0 => TreemapNodeDisposition.hide,
                1 || 2 => TreemapNodeDisposition.aggregate,
                _ => TreemapNodeDisposition.show,
              },
          },
        ),
      );
      final engine = TreemapLayoutEngine<_Collision>();
      final first = engine.layoutAsync(
        tree: tree,
        viewport: viewport,
        config: config,
        fallbackToSynchronous: false,
      );
      final sync = engine.layout(
        tree: tree,
        viewport: viewport,
        config: config,
      );
      final last = engine.layoutAsync(
        tree: tree,
        viewport: viewport,
        config: config,
        fallbackToSynchronous: false,
      );
      final results = await Future.wait([last, first]);
      expect(
        [results.last.revision, sync.revision, results.first.revision],
        [1, 2, 3],
      );
      for (final snapshot in results) {
        expect(snapshot.path.single.key.sourceKey, same(keys[0]));
        expect(snapshot.index.keys, sync.index.keys);
        for (final n in snapshot.nodes) {
          expect(n.bounds, sync.index[n.key]!.bounds);
          expect(snapshot.index[n.key], same(n));
        }
        expect(
          snapshot.index[TreemapKey.source(keys.last)]!.node,
          same(tree.nodes[keys.last]),
        );
        final hidden = snapshot.hiddenItems.single;
        expect(hidden.node, same(tree.nodes[keys[1]]));
        expect(hidden.path.last.key.sourceKey, same(keys[1]));
        final other = snapshot.nodes.singleWhere((n) => n.isAggregate);
        expect(other.aggregateMembers.first, same(tree.nodes[keys[2]]));
        expect(other.aggregateMembers.last.data, same(payload));
        expect(other.key.memberKeys, containsAll([keys[2], keys[3]]));
      }
      final aggregate = sync.nodes.singleWhere((n) => n.isAggregate);
      final drilled = await engine.layoutAsync(
        tree: tree,
        viewport: viewport,
        fallbackToSynchronous: false,
        focus: TreemapFocus.aggregate(
          key: aggregate.key,
          members: aggregate.aggregateMembers,
          path: [
            TreemapPathEntry(key: TreemapKey.source(keys[0]), depth: 0),
            TreemapPathEntry(key: aggregate.key, depth: 1),
          ],
        ),
      );
      expect(drilled.path.last.key, aggregate.key);
      expect(drilled.path.last.key.aggregateParent!.sourceKey, same(keys[0]));
      expect(drilled.path.last.key.memberKeys.first, same(keys[2]));
      final port = ReceivePort();
      addTearDown(port.close);
      final unsendable = TreemapNormalizer.normalize(
        TreemapNode(
          key: keys[0],
          children: [TreemapNode(key: keys[1], weight: 1, data: port)],
        ),
      );
      await expectLater(
        engine.layoutAsync(
          tree: unsendable,
          viewport: viewport,
          fallbackToSynchronous: false,
        ),
        throwsA(anything),
      );
      final fallback = await engine.layoutAsync(
        tree: unsendable,
        viewport: viewport,
      );
      expect(fallback.revision, 6);
      expect(fallback.nodes.single.node!.data, same(port));
    },
  );
  test('nearest rank percentiles retain the original sample ordering', () {
    final samples = List.generate(50, (i) => 50 - i);
    expect(percentile(samples, .5), 25);
    expect(percentile(samples, .95), 48);
    expect(samples.first, 50);
  });
}
