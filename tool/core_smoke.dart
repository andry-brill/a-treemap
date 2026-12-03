import 'package:any_treemap/treemap_core.dart';

Future<void> main() async {
  final tree = TreemapNormalizer.normalize(
    TreemapNode<int>(
      key: 0,
      children: [
        TreemapNode(key: 1, weight: 1),
        TreemapNode(key: 2, weight: 1),
      ],
    ),
  );
  final engine = TreemapLayoutEngine<int>();
  const viewport = TreemapBounds.fromLTWH(0, 0, 100, 100);
  final first = engine.layout(tree: tree, viewport: viewport);
  final next = await engine.layoutAsync(
    tree: tree,
    viewport: viewport,
    previous: first,
    fallbackToSynchronous: false,
  );
  if (next.revision != first.revision + 1 ||
      next.nodes.length != 2 ||
      !identical(next.nodes.first.node, tree.nodes[1]) ||
      next.nodes.first.bounds.area != 5000) {
    throw StateError('Unexpected isolate geometry or identity.');
  }
}
