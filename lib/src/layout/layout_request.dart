part of '../layout.dart';

/// Internal geometry input, excluded from the package's public exports.
///
/// Label sizing is prepared upstream. Only the resulting numeric allocation
/// crosses this boundary, so geometry and isolate execution stay Flutter-free.
final class TreemapLayoutRequest<K> {
  const TreemapLayoutRequest({
    required this.tree,
    required this.viewport,
    this.config,
    this.focus,
    this.previous,
    this.parentHeaderHeight,
  });

  final TreemapNormalizedTree<K> tree;
  final TreemapBounds viewport;
  final TreemapLayoutConfig<K>? config;
  final TreemapFocus<K>? focus;
  final TreemapGeometrySnapshot<K>? previous;

  /// Null disables headers; zero records an empty header region.
  final double? parentHeaderHeight;

  TreemapGeometrySnapshot<K> execute(TreemapLayoutEngine<K> engine) =>
      engine._layout(this, ++engine._revision);

  Future<TreemapGeometrySnapshot<K>> executeAsync(
    TreemapLayoutEngine<K> engine, {
    bool fallbackToSynchronous = true,
  }) async {
    final revision = ++engine._revision;
    try {
      final indexed = await _runIndexed(this, revision);
      final sources = tree.nodes.values.toList(growable: false);
      return _mapSnapshot<int, K>(
        indexed,
        (i) => sources[i].key,
        (n) => sources[n.key],
      );
    } on Object {
      if (!fallbackToSynchronous) rethrow;
      return engine._layout(this, revision);
    }
  }
}

// Keep the isolate closure outside the caller's stack frame so it cannot
// capture the calling engine or the decoded result.
Future<TreemapGeometrySnapshot<int>> _runIndexed<K>(
  TreemapLayoutRequest<K> request,
  int revision,
) => Isolate.run(() {
  final indices = {for (final e in request.tree.nodes.keys.indexed) e.$2: e.$1};
  final snapshot = TreemapLayoutEngine<K>()._layout(request, revision);
  return _mapSnapshot<K, int>(
    snapshot,
    (k) => indices[k]!,
    (node) => TreemapNode(key: indices[node.key]!),
  );
});

TreemapGeometrySnapshot<B> _mapSnapshot<A, B>(
  TreemapGeometrySnapshot<A> snapshot,
  B Function(A) source,
  TreemapNode<B> Function(TreemapNode<A>) node,
) {
  TreemapKey<B> key(TreemapKey<A> value) => value.isSource
      ? TreemapKey.source(source(value.sourceKey as A))
      : TreemapKey.aggregate(
          aggregateParent: key(value.aggregateParent!),
          memberKeys: value.memberKeys.map(source),
        );
  TreemapPathEntry<B> entry(TreemapPathEntry<A> e) =>
      TreemapPathEntry(key: key(e.key), label: e.label, depth: e.depth);
  return TreemapGeometrySnapshot(
    viewport: snapshot.viewport,
    focusKey: snapshot.focusKey == null ? null : key(snapshot.focusKey!),
    revision: snapshot.revision,
    hasLogicalOrder: snapshot.hasLogicalOrder,
    path: snapshot.path.map(entry),
    hiddenItems: snapshot.hiddenItems.map(
      (h) => TreemapHiddenItem(
        node: node(h.node),
        weight: h.weight,
        path: h.path.map(entry),
      ),
    ),
    nodes: snapshot.nodes.map(
      (n) => TreemapGeometryNode(
        key: key(n.key),
        node: n.node == null ? null : node(n.node!),
        bounds: n.bounds,
        headerBounds: n.headerBounds,
        weight: n.weight,
        depth: n.depth,
        kind: n.kind,
        label: n.label,
        parentKey: n.parentKey == null ? null : key(n.parentKey!),
        opacity: n.opacity,
        aggregateMembers: n.aggregateMembers.map(node),
      ),
    ),
  );
}
