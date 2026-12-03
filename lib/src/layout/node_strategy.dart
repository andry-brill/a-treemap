part of '../layout.dart';

/// How one source sibling is represented in the resulting plot.
enum TreemapNodeDisposition { show, aggregate, hide }

/// Decides source representation independently of the rectangle algorithm.
/// Implementations must be synchronous and deterministic. Replace custom
/// strategy instances when their configuration changes; do not mutate them.
abstract interface class TreemapNodeStrategy<K> {
  const factory TreemapNodeStrategy.showAll() = _ShowAllNodes<K>;
  const factory TreemapNodeStrategy.hideSmall() = _HideSmallNodes<K>;
  const factory TreemapNodeStrategy.readable() = _ReadableNodes<K>;

  /// Return exactly one decision per [context.items] key. All aggregate
  /// decisions form one group of at least two siblings. Exceptions propagate.
  Map<TreemapKey<K>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<K> context,
  );
}

/// An immutable tentative sibling layout. It has no rendering side effects.
final class TreemapNodePreview<K> {
  TreemapNodePreview._(
    Iterable<TreemapGeometryNode<K>> tiles,
    this.makesNavigationProgress,
    this._partition,
  ) : tiles = List.unmodifiable(tiles);
  final List<TreemapGeometryNode<K>> tiles;
  final bool makesNavigationProgress;
  final _PartitionResult<K> _partition;
}

/// Original siblings and geometry-only preview facilities for one invocation.
/// Previews share the same prior committed layout, and never call the node
/// strategy recursively. Do not retain this context beyond the strategy invocation.
final class TreemapNodeStrategyContext<K> {
  TreemapNodeStrategyContext._({
    required Iterable<TreemapLayoutItem<K>> items,
    required this.bounds,
    required this.parent,
    required this.childDepth,
    required this.focusKey,
    required this.minimumWidth,
    required this.minimumHeight,
    required this.minimumArea,
    required this._proportional,
    required this._splitVertically,
    required this._preview,
    required this._countPreviews,
  }) : items = List.unmodifiable(items);

  final List<TreemapLayoutItem<K>> items;
  final TreemapBounds bounds;
  final TreemapNode<K> parent;
  final int childDepth;
  final TreemapKey<K> focusKey;
  final double minimumWidth;
  final double minimumHeight;
  final double minimumArea;
  final int Function() _countPreviews;

  /// Number of distinct full layouts evaluated so far in this invocation.
  int get previewCount => _countPreviews();
  final bool _proportional;
  final bool? _splitVertically;
  final TreemapNodePreview<K> Function(
    Map<TreemapKey<K>, TreemapNodeDisposition>,
  )
  _preview;

  TreemapNodePreview<K> preview(
    Map<TreemapKey<K>, TreemapNodeDisposition> decisions,
  ) => _preview(Map.unmodifiable(decisions));

  /// Empty rectangles are never readable. Equality passes; only rounding
  /// noise at a positive minimum boundary is tolerated.
  bool fitsMinimum(TreemapBounds rectangle) =>
      rectangle.isFinite &&
      !rectangle.isEmpty &&
      rectangle.width + 1e-9 >= minimumWidth &&
      rectangle.height + 1e-9 >= minimumHeight &&
      rectangle.area + 1e-9 >= minimumArea;

  /// A necessary area bound, not a guarantee of a usable rectangle. Custom
  /// layouts and uncertain arithmetic always pass through to exact preview.
  bool aggregatePassesAreaBound(
    Set<TreemapKey<K>> members, {
    Set<TreemapKey<K>> hiddenKeys = const {},
  }) {
    if (!_proportional) return true;
    if (bounds.width + 1e-9 < minimumWidth ||
        bounds.height + 1e-9 < minimumHeight) {
      return false;
    }
    final active = items
        .where((item) => !hiddenKeys.contains(item.key))
        .toList();
    final scale = active.fold<double>(0, (v, item) => math.max(v, item.weight));
    if (!scale.isFinite || scale <= 0) return true;
    double total = 0, grouped = 0;
    for (final item in active) {
      final weight = item.weight / scale;
      total += weight;
      if (members.contains(item.key)) grouped += weight;
    }
    return _shareCanFit(grouped / total);
  }

  bool _shareCanFit(double share) {
    if (!_proportional) return true;
    bool sufficient(double actual, double required) =>
        !actual.isFinite ||
        actual + math.max(1.0, math.max(actual, required)) * 1e-9 >= required;
    if (!sufficient(bounds.width, minimumWidth) ||
        !sufficient(bounds.height, minimumHeight)) {
      return false;
    }
    if (_splitVertically == true &&
        !sufficient(bounds.height * share, minimumHeight)) {
      return false;
    }
    if (_splitVertically == false &&
        !sufficient(bounds.width * share, minimumWidth)) {
      return false;
    }
    return sufficient(
      bounds.area * share,
      math.max(
        math.max(0.0, minimumWidth - 1e-9) *
            math.max(0.0, minimumHeight - 1e-9),
        minimumArea,
      ),
    );
  }
}

final class _ShowAllNodes<K> implements TreemapNodeStrategy<K> {
  const _ShowAllNodes();
  @override
  Map<TreemapKey<K>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<K> context,
  ) => {
    for (final item in context.items) item.key: TreemapNodeDisposition.show,
  };
  @override
  bool operator ==(Object other) => other is _ShowAllNodes<K>;
  @override
  int get hashCode => Object.hash(K, 'showAll');
  @override
  String toString() => 'TreemapNodeStrategy.showAll()';
}

final class _HideSmallNodes<K> implements TreemapNodeStrategy<K> {
  const _HideSmallNodes();
  @override
  Map<TreemapKey<K>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<K> context,
  ) => _hideUntilFit(context, {
    for (final item in context.items)
      item.key: item.weight <= 0 || context.bounds.isEmpty
          ? TreemapNodeDisposition.hide
          : TreemapNodeDisposition.show,
  });
  @override
  bool operator ==(Object other) => other is _HideSmallNodes<K>;
  @override
  int get hashCode => Object.hash(K, 'hideSmall');
  @override
  String toString() => 'TreemapNodeStrategy.hideSmall()';
}

Map<TreemapKey<K>, TreemapNodeDisposition> _hideUntilFit<K>(
  TreemapNodeStrategyContext<K> context,
  Map<TreemapKey<K>, TreemapNodeDisposition> decisions,
) {
  while (true) {
    final small = context
        .preview(decisions)
        .tiles
        .where((tile) => !context.fitsMinimum(tile.bounds))
        .toList();
    if (small.isEmpty) return decisions;
    for (final tile in small) {
      decisions[tile.key] = TreemapNodeDisposition.hide;
    }
  }
}

/// Searches ascending prefixes, then hides if none works. At most n-2
/// aggregate trials and n removal passes; it does not search arbitrary subsets.
final class _ReadableNodes<K> implements TreemapNodeStrategy<K> {
  const _ReadableNodes();
  @override
  Map<TreemapKey<K>, TreemapNodeDisposition> resolve(
    TreemapNodeStrategyContext<K> context,
  ) {
    final hidden = {
      for (final item in context.items)
        if (item.weight <= 0 || context.bounds.isEmpty) item.key,
    };
    final decisions = {
      for (final item in context.items)
        item.key: hidden.contains(item.key)
            ? TreemapNodeDisposition.hide
            : TreemapNodeDisposition.show,
    };
    final initial = context.preview(decisions);
    if (initial.tiles.every((tile) => context.fitsMinimum(tile.bounds))) {
      return decisions;
    }
    final ascending =
        context.items.where((item) => !hidden.contains(item.key)).toList()
          ..sort((a, b) {
            final byWeight = a.weight.compareTo(b.weight);
            return byWeight != 0
                ? byWeight
                : a.sourceIndex.compareTo(b.sourceIndex);
          });
    if (ascending.length < 3) return _hideUntilFit(context, decisions);
    final scale = ascending.last.weight;
    final prefix = <double>[0];
    for (final item in ascending) {
      prefix.add(prefix.last + item.weight / scale);
    }
    final total = prefix.last;
    if (!context._shareCanFit(ascending.last.weight / scale / total)) {
      return _hideUntilFit(context, decisions);
    }
    final grouped = <TreemapKey<K>>{};
    for (var i = 0; i < ascending.length - 1; i++) {
      grouped.add(ascending[i].key);
      if (grouped.length < 2 ||
          !context._shareCanFit(prefix[i + 1] / total) ||
          !context._shareCanFit(ascending[i + 1].weight / scale / total)) {
        continue;
      }
      final trial = {
        for (final item in context.items)
          item.key: grouped.contains(item.key)
              ? TreemapNodeDisposition.aggregate
              : decisions[item.key]!,
      };
      final result = context.preview(trial);
      if (result.makesNavigationProgress &&
          result.tiles.every((tile) => context.fitsMinimum(tile.bounds))) {
        return trial;
      }
    }
    return _hideUntilFit(context, decisions);
  }

  @override
  bool operator ==(Object other) => other is _ReadableNodes<K>;
  @override
  int get hashCode => Object.hash(K, 'readable');
  @override
  String toString() => 'TreemapNodeStrategy.readable()';
}
