part of '../layout.dart';

/// A coordinate dimension or direction of flow; it has no Flutter dependency.
enum TreemapAxis { horizontal, vertical }

/// Partitions an ordered sibling group into finite, non-overlapping rectangles.
/// Implementations must be immutable and deterministic. Constructor options
/// belong to the strategy, while origins, spacing and hierarchy stay in the engine.
abstract interface class TreemapLayoutStrategy<K> {
  const factory TreemapLayoutStrategy.squarified() = _SquarifiedLayout<K>;
  const factory TreemapLayoutStrategy.resquarified() = _ResquarifiedLayout<K>;
  const factory TreemapLayoutStrategy.slice() = _SliceLayout<K>;
  const factory TreemapLayoutStrategy.dice() = _DiceLayout<K>;

  /// Divides width at odd absolute depths by default; navigation retains phase.
  const factory TreemapLayoutStrategy.alternatingSliceDice({
    TreemapAxis oddDepthAxis,
  }) = _AlternatingLayout<K>;

  /// Progresses strips horizontally by default.
  const factory TreemapLayoutStrategy.strip({TreemapAxis flowAxis}) =
      _StripLayout<K>;

  /// Balances weights. Square regions divide width by default; otherwise the
  /// longer dimension is divided.
  const factory TreemapLayoutStrategy.binaryByWeight({
    TreemapAxis squareSplitAxis,
  }) = _BinaryWeightLayout<K>;

  /// Balances counts, with horizontal square tie-breaking by default.
  const factory TreemapLayoutStrategy.binaryByCount({
    TreemapAxis squareSplitAxis,
  }) = _BinaryCountLayout<K>;

  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input);
}

/// Opt-in contract: for positive total weight, raw allocated area is proportional
/// to each item's weight within the supplied bounds (up to floating-point noise).
/// Node strategies may use this guarantee to reject impossible aggregate areas.
/// Custom implementations still undergo all geometry validation.
abstract interface class TreemapProportionalLayoutStrategy<K>
    implements TreemapLayoutStrategy<K> {}

/// Optional preparation, invoked once on source siblings before node decisions.
/// Return every original item instance exactly once. Never modify source data.
abstract interface class TreemapLayoutOrdering<K> {
  List<TreemapLayoutItem<K>> orderItems(TreemapStrategyInput<K> input);
}

abstract class _BuiltinLayout<K>
    implements TreemapProportionalLayoutStrategy<K> {
  const _BuiltinLayout([this.axis]);
  final TreemapAxis? axis;
  @override
  bool operator ==(Object other) =>
      other is _BuiltinLayout<K> &&
      other.runtimeType == runtimeType &&
      other.axis == axis;
  @override
  int get hashCode => Object.hash(runtimeType, axis);
  @override
  String toString() => '$runtimeType${axis == null ? '' : '(${axis!.name})'}';
}

final class _SquarifiedLayout<K> extends _BuiltinLayout<K> {
  const _SquarifiedLayout();
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._squarify(input.items, input.bounds);
}

final class _ResquarifiedLayout<K> extends _BuiltinLayout<K>
    implements TreemapLayoutOrdering<K> {
  const _ResquarifiedLayout();
  @override
  List<TreemapLayoutItem<K>> orderItems(TreemapStrategyInput<K> input) {
    final items = List<TreemapLayoutItem<K>>.of(input.items);
    final previous = input.previous;
    if (previous == null) return items;
    items.sort((a, b) {
      final ar = previous.index[a.key]?.bounds;
      final br = previous.index[b.key]?.bounds;
      if (ar == null && br == null) {
        return a.sourceIndex.compareTo(b.sourceIndex);
      }
      if (ar == null) return 1;
      if (br == null) return -1;
      final row = ar.top.compareTo(br.top);
      if (row != 0) return row;
      final column = ar.left.compareTo(br.left);
      return column != 0 ? column : a.sourceIndex.compareTo(b.sourceIndex);
    });
    return items;
  }

  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._squarify(input.items, input.bounds);
}

final class _SliceLayout<K> extends _BuiltinLayout<K> {
  const _SliceLayout();
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._stack(input.items, input.bounds, vertical: true);
}

final class _DiceLayout<K> extends _BuiltinLayout<K> {
  const _DiceLayout();
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._stack(input.items, input.bounds, vertical: false);
}

final class _AlternatingLayout<K> extends _BuiltinLayout<K> {
  const _AlternatingLayout({TreemapAxis oddDepthAxis = TreemapAxis.horizontal})
    : super(oddDepthAxis);
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._stack(
        input.items,
        input.bounds,
        vertical: input.childDepth.isEven == (axis == TreemapAxis.horizontal),
      );
}

final class _StripLayout<K> extends _BuiltinLayout<K> {
  const _StripLayout({TreemapAxis flowAxis = TreemapAxis.horizontal})
    : super(flowAxis);
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._squarify(
        input.items,
        input.bounds,
        fixedHorizontal: axis == TreemapAxis.horizontal,
      );
}

final class _BinaryWeightLayout<K> extends _BuiltinLayout<K> {
  const _BinaryWeightLayout({
    TreemapAxis squareSplitAxis = TreemapAxis.horizontal,
  }) : super(squareSplitAxis);
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._binary(
        input.items,
        input.bounds,
        byCount: false,
        squareSplitAxis: axis!,
      );
}

final class _BinaryCountLayout<K> extends _BuiltinLayout<K> {
  const _BinaryCountLayout({
    TreemapAxis squareSplitAxis = TreemapAxis.horizontal,
  }) : super(squareSplitAxis);
  @override
  Map<TreemapKey<K>, TreemapBounds> layout(TreemapStrategyInput<K> input) =>
      _LayoutAlgorithms._binary(
        input.items,
        input.bounds,
        byCount: true,
        squareSplitAxis: axis!,
      );
}

abstract final class _LayoutAlgorithms {
  static Map<TreemapKey<K>, TreemapBounds> _stack<K>(
    List<TreemapLayoutItem<K>> items,
    TreemapBounds bounds, {
    required bool vertical,
  }) {
    final total = items.fold<double>(0, (sum, item) => sum + item.weight);
    final result = <TreemapKey<K>, TreemapBounds>{};
    var cursor = vertical ? bounds.top : bounds.left;
    for (final entry in items.indexed) {
      final item = entry.$2;
      final isLast = entry.$1 == items.length - 1;
      final extent = total <= 0
          ? 0
          : (vertical ? bounds.height : bounds.width) * item.weight / total;
      if (vertical) {
        final bottom = isLast ? bounds.bottom : cursor + extent;
        result[item.key] = TreemapBounds.fromLTWH(
          bounds.left,
          cursor,
          bounds.width,
          math.max(0, bottom - cursor),
        );
        cursor = bottom;
      } else {
        final right = isLast ? bounds.right : cursor + extent;
        result[item.key] = TreemapBounds.fromLTWH(
          cursor,
          bounds.top,
          math.max(0, right - cursor),
          bounds.height,
        );
        cursor = right;
      }
    }
    return result;
  }

  static Map<TreemapKey<K>, TreemapBounds> _squarify<K>(
    List<TreemapLayoutItem<K>> items,
    TreemapBounds bounds, {
    bool? fixedHorizontal,
  }) {
    final result = <TreemapKey<K>, TreemapBounds>{};
    final positive = items.where((item) => item.weight > 0).toList();
    for (final item in items.where((item) => item.weight <= 0)) {
      result[item.key] = TreemapBounds.fromLTWH(
        bounds.right,
        bounds.bottom,
        0,
        0,
      );
    }
    if (positive.isEmpty || bounds.isEmpty) return result;
    final total = positive.fold<double>(0, (sum, item) => sum + item.weight);
    final scale = bounds.area / total;
    var remaining = bounds;
    var index = 0;
    while (index < positive.length && !remaining.isEmpty) {
      final horizontal = fixedHorizontal ?? remaining.width >= remaining.height;
      final side = horizontal ? remaining.height : remaining.width;
      final row = <TreemapLayoutItem<K>>[positive[index++]];
      var currentWorst = _worst(row, side, scale);
      while (index < positive.length) {
        final candidate = [...row, positive[index]];
        final nextWorst = _worst(candidate, side, scale);
        if (nextWorst > currentWorst) break;
        row.add(positive[index++]);
        currentWorst = nextWorst;
      }
      final rowWeight = row.fold<double>(0, (sum, item) => sum + item.weight);
      final rowArea = rowWeight * scale;
      if (horizontal) {
        final columnWidth = remaining.height == 0
            ? 0.0
            : rowArea / remaining.height;
        var y = remaining.top;
        for (final entry in row.indexed) {
          final item = entry.$2;
          final height = entry.$1 == row.length - 1
              ? remaining.bottom - y
              : (item.weight * scale) / math.max(columnWidth, 1e-300);
          result[item.key] = TreemapBounds.fromLTWH(
            remaining.left,
            y,
            columnWidth,
            math.max(0.0, height),
          );
          y += height;
        }
        remaining = TreemapBounds.fromLTWH(
          remaining.left + columnWidth,
          remaining.top,
          math.max(0.0, remaining.width - columnWidth),
          remaining.height,
        );
      } else {
        final rowHeight = remaining.width == 0
            ? 0.0
            : rowArea / remaining.width;
        var x = remaining.left;
        for (final entry in row.indexed) {
          final item = entry.$2;
          final width = entry.$1 == row.length - 1
              ? remaining.right - x
              : (item.weight * scale) / math.max(rowHeight, 1e-300);
          result[item.key] = TreemapBounds.fromLTWH(
            x,
            remaining.top,
            math.max(0.0, width),
            rowHeight,
          );
          x += width;
        }
        remaining = TreemapBounds.fromLTWH(
          remaining.left,
          remaining.top + rowHeight,
          remaining.width,
          math.max(0, remaining.height - rowHeight),
        );
      }
    }
    return result;
  }

  static double _worst<K>(
    List<TreemapLayoutItem<K>> row,
    double side,
    double scale,
  ) {
    final weights = row.map((item) => item.weight).where((value) => value > 0);
    final sum = weights.fold<double>(0, (a, b) => a + b);
    final minWeight = weights.fold<double>(double.infinity, math.min);
    final maxWeight = weights.fold<double>(0, math.max);
    if (sum == 0 || side == 0 || minWeight == double.infinity) {
      return double.infinity;
    }
    final area = sum * scale;
    final sideSquared = side * side;
    return math.max(
      sideSquared * maxWeight * scale / (area * area),
      (area * area) / (sideSquared * minWeight * scale),
    );
  }

  static Map<TreemapKey<K>, TreemapBounds> _binary<K>(
    List<TreemapLayoutItem<K>> items,
    TreemapBounds bounds, {
    required bool byCount,
    required TreemapAxis squareSplitAxis,
  }) {
    final result = <TreemapKey<K>, TreemapBounds>{};
    final work = <({List<TreemapLayoutItem<K>> items, TreemapBounds bounds})>[
      (items: items, bounds: bounds),
    ];
    while (work.isNotEmpty) {
      final current = work.removeLast();
      if (current.items.length == 1) {
        result[current.items.single.key] = current.bounds;
        continue;
      }
      final total = current.items.fold<double>(
        0,
        (sum, item) => sum + item.weight,
      );
      int split;
      if (byCount) {
        split = (current.items.length / 2).ceil();
      } else {
        var bestDifference = double.infinity;
        var prefix = 0.0;
        split = 1;
        for (var i = 1; i < current.items.length; i++) {
          prefix += current.items[i - 1].weight;
          final difference = (total / 2 - prefix).abs();
          if (difference < bestDifference) {
            bestDifference = difference;
            split = i;
          }
        }
      }
      final first = current.items.sublist(0, split);
      final second = current.items.sublist(split);
      final firstWeight = first.fold<double>(
        0,
        (sum, item) => sum + item.weight,
      );
      final ratio = total <= 0
          ? split / current.items.length
          : firstWeight / total;
      final horizontal = current.bounds.width == current.bounds.height
          ? squareSplitAxis == TreemapAxis.horizontal
          : current.bounds.width > current.bounds.height;
      late TreemapBounds firstBounds;
      late TreemapBounds secondBounds;
      if (horizontal) {
        final width = current.bounds.width * ratio;
        firstBounds = TreemapBounds.fromLTWH(
          current.bounds.left,
          current.bounds.top,
          width,
          current.bounds.height,
        );
        secondBounds = TreemapBounds.fromLTWH(
          current.bounds.left + width,
          current.bounds.top,
          current.bounds.width - width,
          current.bounds.height,
        );
      } else {
        final height = current.bounds.height * ratio;
        firstBounds = TreemapBounds.fromLTWH(
          current.bounds.left,
          current.bounds.top,
          current.bounds.width,
          height,
        );
        secondBounds = TreemapBounds.fromLTWH(
          current.bounds.left,
          current.bounds.top + height,
          current.bounds.width,
          current.bounds.height - height,
        );
      }
      work
        ..add((items: second, bounds: secondBounds))
        ..add((items: first, bounds: firstBounds));
    }
    return result;
  }
}
