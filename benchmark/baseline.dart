import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:any_treemap/treemap_core.dart';

typedef Workload = void Function(int iteration);

TreemapNormalizedTree<int> benchmarkTree(int size, {int revision = 0}) =>
    TreemapNormalizer.normalize(flatFixture(size, revision: revision));

TreemapNode<int> flatFixture(int size, {int revision = 0}) => TreemapNode(
  key: -1,
  children: [
    for (var i = 0; i < size; i++)
      TreemapNode(key: i, weight: ((i * 17 + revision) % 97 + 1).toDouble()),
  ],
);

T percentile<T extends num>(List<T> samples, double fraction) {
  if (samples.isEmpty) throw ArgumentError.value(samples, 'samples');
  if (!fraction.isFinite || fraction < 0 || fraction > 1) {
    throw RangeError.range(fraction, 0, 1, 'fraction');
  }
  final sorted = [...samples]..sort();
  return sorted[(fraction * sorted.length).ceil().clamp(1, sorted.length) - 1];
}

const stages = [
  'prepare-10000',
  'raw-layout-10000',
  'layout-10000',
  'validation-1000',
  'validation-5000',
  'validation-10000',
  'readable-500',
  'interpolation-1000x30',
];
const viewport = TreemapBounds.fromLTWH(0, 0, 1600, 900);

Workload workload(String stage) {
  if (!stages.contains(stage)) throw ArgumentError.value(stage, 'stage');
  final engine = TreemapLayoutEngine<int>();
  if (stage == 'prepare-10000') {
    final root = flatFixture(10000);
    return (_) {
      TreemapNormalizer.normalize(root);
    };
  }
  if (stage == 'readable-500') {
    final tree = TreemapNormalizer.normalize(
      TreemapNode<int>(
        key: -1,
        children: [
          for (var i = 0; i < 500; i++) TreemapNode(key: i, weight: 1),
        ],
      ),
    );
    return (_) {
      engine.layout(
        tree: tree,
        viewport: const TreemapBounds.fromLTWH(0, 0, 400, 200),
        config: const TreemapLayoutConfig<int>(
          minimumWidth: 12,
          nodeStrategy: TreemapNodeStrategy.readable(),
          policy: TreemapLayoutPolicy(
            rootRule: TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
          ),
        ),
      );
    };
  }
  if (stage == 'raw-layout-10000') {
    final items = flatFixture(10000).children.indexed.map(
      (e) => TreemapLayoutItem(
        key: TreemapKey.source(e.$2.key),
        node: e.$2,
        weight: e.$2.weight,
        sourceIndex: e.$1,
      ),
    );
    final input = TreemapStrategyInput(
      items: items,
      bounds: viewport,
      childDepth: 1,
    );
    const strategy = TreemapLayoutStrategy<int>.squarified();
    return (_) {
      strategy.layout(input);
    };
  }
  if (stage.startsWith('validation-')) {
    final tree = benchmarkTree(int.parse(stage.split('-').last));
    final snapshot = engine.layout(tree: tree, viewport: viewport);
    return (_) {
      if (TreemapGeometryDiagnostics.validate(snapshot).isNotEmpty) {
        throw StateError(stage);
      }
    };
  }
  if (stage == 'interpolation-1000x30') {
    final from = engine.layout(tree: benchmarkTree(1000), viewport: viewport);
    final to = engine.layout(
      tree: benchmarkTree(1000, revision: 1),
      viewport: viewport,
      previous: from,
    );
    return (_) {
      for (var frame = 0; frame < 30; frame++) {
        TreemapGeometryTransition.lerp(from, to, frame / 29);
      }
    };
  }
  final tree = benchmarkTree(10000);
  return (_) {
    engine.layout(tree: tree, viewport: viewport);
  };
}

Map<String, Object> quality({bool perItem = false}) {
  final tree = benchmarkTree(256);
  return {
    for (final algorithm in <String, TreemapLayoutStrategy<int>>{
      'squarified': const TreemapLayoutStrategy.squarified(),
      'resquarified': const TreemapLayoutStrategy.resquarified(),
      'slice': const TreemapLayoutStrategy.slice(),
      'dice': const TreemapLayoutStrategy.dice(),
      'alternating': const TreemapLayoutStrategy.alternatingSliceDice(),
      'strip': const TreemapLayoutStrategy.strip(),
      'binaryWeight': const TreemapLayoutStrategy.binaryByWeight(),
      'binaryCount': const TreemapLayoutStrategy.binaryByCount(),
    }.entries)
      algorithm.key: () {
        final engine = TreemapLayoutEngine<int>();
        final config = TreemapLayoutConfig<int>(
          policy: TreemapLayoutPolicy(
            rootRule: TreemapLayoutRule(
              strategy: algorithm.value,
              direction: TreemapLayoutDirection.topRight,
            ),
          ),
        );
        final first = engine.layout(
          tree: tree,
          viewport: viewport,
          config: config,
        );
        final next = engine.layout(
          tree: tree,
          viewport: viewport,
          config: config,
          previous: first,
        );
        final updated = engine.layout(
          tree: benchmarkTree(256, revision: 1),
          viewport: viewport,
          config: config,
          previous: next,
        );
        final aspects = <double>[];
        final items = <List<num>>[];
        double error = 0, movement = 0;
        for (final item in next.nodes) {
          final b = item.bounds, a = first.index[item.key]!.bounds;
          error = math.max(
            error,
            (b.area / viewport.area - item.weight / tree.totals[-1]!).abs(),
          );
          movement = math.max(
            movement,
            math.sqrt(
              math.pow(b.centerX - a.centerX, 2) +
                  math.pow(b.centerY - a.centerY, 2),
            ),
          );
          if (perItem) {
            final changed = updated.index[item.key]!.bounds;
            items.add([
              item.key.sourceKey!,
              (b.area / viewport.area - item.weight / tree.totals[-1]!).abs(),
              b.isEmpty ? 0 : math.max(b.width / b.height, b.height / b.width),
              math.sqrt(
                math.pow(b.centerX - a.centerX, 2) +
                    math.pow(b.centerY - a.centerY, 2),
              ),
              math.sqrt(
                math.pow(b.centerX - changed.centerX, 2) +
                    math.pow(b.centerY - changed.centerY, 2),
              ),
            ]);
          }
          if (!b.isEmpty) {
            aspects.add(math.max(b.width / b.height, b.height / b.width));
          }
        }
        return {
          if (perItem) 'items': items,
          'max_area_share_error': error,
          'p50_aspect_ratio': percentile(aspects, .5),
          'p95_aspect_ratio': percentile(aspects, .95),
          'max_unchanged_center_displacement_px': movement,
        };
      }(),
  };
}

Future<void> runBaseline(List<String> args) async {
  if (args.contains('--quality')) {
    stdout.writeln(
      jsonEncode({
        'columns': [
          'key',
          'absolute_area_share_error',
          'aspect_ratio',
          'unchanged_movement_px',
          'updated_movement_px',
        ],
        'strategies': quality(perItem: true),
      }),
    );
    return;
  }
  if (args.contains('--stage')) {
    final stage = args[args.indexOf('--stage') + 1];
    final run = workload(stage);
    for (var i = 0; i < 10; i++) {
      run(i);
    }
    final samples = <int>[];
    for (var i = 0; i < 50; i++) {
      final watch = Stopwatch()..start();
      run(i);
      watch.stop();
      samples.add(watch.elapsedMicroseconds);
    }
    stdout.writeln(
      jsonEncode({
        'stage': stage,
        'samples_us': samples,
        'p50_us': percentile(samples, .5),
        'p95_us': percentile(samples, .95),
        'peak_rss_bytes': ProcessInfo.maxRss,
      }),
    );
    return;
  }
  final compiled =
      Platform.script.toFilePath().toLowerCase().endsWith('.exe') ||
      Platform.script.toFilePath() == Platform.resolvedExecutable;
  final results = <Object?>[];
  for (final stage in stages) {
    final result = await Process.run(Platform.resolvedExecutable, [
      if (!compiled) Platform.script.toFilePath(),
      '--baseline',
      '--stage',
      stage,
    ]);
    if (result.exitCode != 0) throw StateError('$stage: ${result.stderr}');
    results.add(jsonDecode(result.stdout as String));
  }
  stdout.writeln(
    const JsonEncoder.withIndent('  ').convert({
      'dart': Platform.version,
      'os': Platform.operatingSystemVersion,
      'hardware':
          Platform.environment['PROCESSOR_IDENTIFIER'] ??
          Platform.localHostname,
      'cpus': Platform.numberOfProcessors,
      'mode': compiled ? 'AOT' : 'JIT',
      'viewport': [1600, 900],
      'fixtures': {
        'flat':
            'Source-order leaves with weights (index * 17 + revision) % 97 + 1',
        'readable-500':
            '500 equal siblings, Dice, 400 by 200, minimum width 12',
        'interpolation-1000x30':
            '30 frames between two revisions of 1000 stable keys',
      },
      'warmups': 10,
      'runs': 50,
      'stages': results,
      'quality': quality(),
    }),
  );
}
