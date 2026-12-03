import 'package:any_treemap/any_treemap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'aggregate reveal retains the source parent layout rule and context',
    () {
      final members = [
        for (var i = 0; i < 9; i++) TreemapNode(key: 'item-$i', weight: 1),
      ];
      final source = TreemapNormalizer.normalize(
        TreemapNode(
          key: 'root',
          children: [
            TreemapNode(key: 'branch', label: 'Branch', children: members),
          ],
        ),
      );
      final parentKeys = <String>[];
      final result = TreemapLayoutEngine<String>().layout(
        tree: source,
        viewport: const TreemapBounds.fromLTWH(0, 0, 900, 600),
        focus: TreemapFocus.aggregate(
          key: TreemapKey.aggregate(
            aggregateParent: TreemapKey.source('branch'),
            memberKeys: members.map((n) => n.key),
          ),
          members: members,
          path: const [],
        ),
        config: TreemapLayoutConfig(
          minimumWidth: 108,
          minimumHeight: 48,
          nodeStrategy: const TreemapNodeStrategy.readable(),
          policy: TreemapLayoutPolicy(
            rootRule: const TreemapLayoutRule(
              strategy: TreemapLayoutStrategy.dice(),
            ),
            byParentKey: const {
              'branch': TreemapLayoutRule(
                strategy: TreemapLayoutStrategy.squarified(),
              ),
            },
            resolver: (context) {
              parentKeys.add(context.parent.key);
              return null;
            },
          ),
        ),
      );
      expect(result.visibleNodes, hasLength(9));
      expect(parentKeys, ['branch']);
      expect(result.hiddenItems, isEmpty);
    },
  );
}
