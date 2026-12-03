import 'package:flutter/foundation.dart';

import '../geometry.dart';

/// Immutable hidden sources and focus context from the destination layout.
/// Source node replacement counts as a change, including opaque application data.
@immutable
final class TreemapHiddenItemsState<K> {
  TreemapHiddenItemsState({
    required Iterable<TreemapHiddenItem<K>> items,
    required this.focusWeight,
    required Iterable<TreemapPathEntry<K>> currentPath,
  }) : items = List.unmodifiable(items),
       currentPath = List.unmodifiable(currentPath);

  const TreemapHiddenItemsState.empty()
    : items = const [],
      focusWeight = 0,
      currentPath = const [];

  final List<TreemapHiddenItem<K>> items;
  final double focusWeight;
  final List<TreemapPathEntry<K>> currentPath;
  bool get isEmpty => items.isEmpty;
  double get totalWeight => items.fold(0, (sum, item) => sum + item.weight);

  static bool _samePath<K>(
    List<TreemapPathEntry<K>> a,
    List<TreemapPathEntry<K>> b,
  ) =>
      a.length == b.length &&
      a.indexed.every((entry) {
        final other = b[entry.$1];
        return entry.$2.key == other.key &&
            entry.$2.label == other.label &&
            entry.$2.depth == other.depth;
      });

  @override
  bool operator ==(Object other) =>
      other is TreemapHiddenItemsState<K> &&
      focusWeight == other.focusWeight &&
      _samePath(currentPath, other.currentPath) &&
      items.length == other.items.length &&
      items.indexed.every((entry) {
        final a = entry.$2;
        final b = other.items[entry.$1];
        return identical(a.node, b.node) &&
            a.weight == b.weight &&
            _samePath(a.path, b.path);
      });

  static int _pathHash<K>(List<TreemapPathEntry<K>> path) => Object.hashAll(
    path.map((entry) => Object.hash(entry.key, entry.label, entry.depth)),
  );
  @override
  int get hashCode => Object.hash(
    focusWeight,
    _pathHash(currentPath),
    Object.hashAll(
      items.map(
        (item) => Object.hash(
          identityHashCode(item.node),
          item.weight,
          _pathHash(item.path),
        ),
      ),
    ),
  );
}
