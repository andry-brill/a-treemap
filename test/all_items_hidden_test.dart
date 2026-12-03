import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';
import 'support/overlay_builders.dart';

TreemapData<String> pair() => TreemapNormalizer.prepare(
  TreemapNode(
    key: 'root',
    children: [
      TreemapNode(key: 'a', weight: 1),
      TreemapNode(key: 'b', weight: 1),
    ],
  ),
);

const layout = TreemapLayoutConfig<String>(
  minimumWidth: 150,
  nodeStrategy: TreemapNodeStrategy.hideSmall(),
  maxVisibleDepth: 1,
  policy: TreemapLayoutPolicy(
    rootRule: TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
  ),
);

void main() {
  test(
    'aggregate issues follow destination geometry, not outgoing animation',
    () {
      final members = [
        for (var i = 0; i < 4; i++) TreemapNode(key: 'item-$i', weight: 1),
      ];
      final data = TreemapNormalizer.prepare(
        TreemapNode(key: 'root', children: members),
      );
      final engine = TreemapLayoutEngine<String>();
      final shown = engine.layout(
        tree: data.tree!,
        viewport: const TreemapBounds.fromLTWH(0, 0, 800, 200),
        config: layout,
      );
      final hidden = engine.layout(
        tree: data.tree!,
        viewport: const TreemapBounds.fromLTWH(0, 0, 400, 200),
        config: layout,
        focus: TreemapFocus.aggregate(
          key: TreemapKey.aggregate(
            aggregateParent: TreemapKey.source('root'),
            memberKeys: members.map((n) => n.key),
          ),
          members: members,
          path: const [],
        ),
      );
      final state = TreemapPresentationState.fromData(
        data: data,
        targetSnapshot: hidden,
        displayedSnapshot: shown,
        isAnimating: true,
      );
      expect(state.issues.single.code, TreemapValidationCode.allItemsHidden);
      expect(state.focusKey!.isAggregate, isTrue);
      expect(state.hiddenItems, hasLength(4));
      expect(data.issues, isEmpty);
      final recovered = TreemapPresentationState.fromData(
        data: data,
        targetSnapshot: shown,
        displayedSnapshot: hidden,
        isAnimating: true,
      );
      expect(recovered.issues, isEmpty);
    },
  );
  for (final sizing in [
    const TreemapSizing.allocated(),
    const TreemapSizing.viewport(height: 200),
  ]) {
    testWidgets(
      'all-hidden default is centered and recovers on resize: $sizing',
      (tester) async {
        final data = pair();
        final controller = TreemapController<String>();
        addTearDown(controller.dispose);
        var width = 200.0;
        late StateSetter resize;
        TreemapPresentationState<String>? output;
        await tester.pumpTreemapApp(
          StatefulBuilder(
            builder: (_, setState) {
              resize = setState;
              return Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  height: 200,
                  child: TreemapChart<String>(
                    data: data,
                    controller: controller,
                    sizing: sizing,
                    tiles: testTreemapTiles(),
                    layout: layout,
                    transition: TreemapTransitions.standard,
                    onPresentationChanged: (state) => output = state,
                  ),
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('allItemsHidden'), findsOneWidget);
        expect(
          tester.getCenter(find.text('allItemsHidden')),
          tester.getCenter(find.byType(TreemapChart<String>)),
        );
        expect(output!.issues.single.isSevere, isFalse);
        expect(output!.issues.single.key, 'root');
        expect(() => output!.issues.clear(), throwsUnsupportedError);
        expect(controller.hiddenItems.value.items, hasLength(2));
        expect(data.issues, isEmpty);
        expect(data.issuesAt('root'), isEmpty);
        final prior = output!;

        resize(() => width = 500);
        await tester.pumpAndSettle();
        expect(find.text('allItemsHidden'), findsNothing);
        expect(output!.issues, isEmpty);
        expect(output!.targetSnapshot!.visibleNodes, hasLength(2));
        expect(controller.hiddenItems.value.items, isEmpty);
        expect(prior.issues.single.code, TreemapValidationCode.allItemsHidden);

        resize(() => width = 200);
        await tester.pumpAndSettle();
        expect(find.text('allItemsHidden'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('custom builder receives all-hidden and navigation clears it', (
    tester,
  ) async {
    final data = TreemapNormalizer.prepare(
      TreemapNode(
        key: 'root',
        label: 'Root',
        children: [
          TreemapNode(
            key: 'branch',
            label: 'Branch',
            children: [
              for (var i = 0; i < 4; i++)
                TreemapNode(key: 'leaf-$i', weight: 1),
            ],
          ),
          TreemapNode(key: 'sibling', weight: 4),
        ],
      ),
    );
    final controller = TreemapController<String>();
    addTearDown(controller.dispose);
    TreemapPresentationState<String>? output;
    List<TreemapValidationIssue<String>>? seen;
    await tester.pumpTreemapApp(
      Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 400,
          height: 300,
          child: TreemapChart<String>(
            data: data,
            controller: controller,
            tiles: testTreemapTiles(),
            layout: layout,
            transition: TreemapTransitions.standard,
            surrounding: const TreemapBreadcrumbs(
              config: TreemapBreadcrumbsConfig(itemBuilder: testBreadcrumbItem),
            ),
            nonSevereIssueBuilder: (_, issues) {
              seen = issues;
              return Text('Custom ${issues.single.code.name}');
            },
            severeIssueBuilder: (_, _) =>
                throw StateError('not a severe issue'),
            onPresentationChanged: (state) => output = state,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(seen, isNull);
    controller.zoomTo('branch');
    await tester.pumpAndSettle();
    expect(find.text('Custom allItemsHidden'), findsOneWidget);
    expect(find.text('Root'), findsOneWidget);
    expect(find.text('Branch'), findsOneWidget);
    expect(seen!.single.key, 'branch');
    expect(() => seen!.clear(), throwsUnsupportedError);
    expect(output!.canZoomOut, isTrue);
    expect(controller.hiddenItems.value.items, hasLength(4));
    expect(data.issues, isEmpty);
    controller.zoomOut();
    await tester.pumpAndSettle();
    expect(find.text('Custom allItemsHidden'), findsNothing);
    expect(output!.issues, isEmpty);
    expect(output!.targetSnapshot!.visibleNodes, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('all-zero uses its own enum name, not allItemsHidden', (
    tester,
  ) async {
    final data = TreemapNormalizer.prepare(
      TreemapNode(
        key: 'root',
        children: [TreemapNode(key: 'zero', weight: 0)],
      ),
    );
    await tester.pumpTreemapApp(
      SizedBox(
        width: 200,
        height: 200,
        child: TreemapChart<String>(
          data: data,
          tiles: testTreemapTiles(),
          layout: layout,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('allZero'), findsOneWidget);
    expect(find.text('allItemsHidden'), findsNothing);
  });

  test(
    'partial hiding and unresolved layout do not produce allItemsHidden',
    () {
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: 'root',
          children: [
            TreemapNode(key: 'large', weight: 1000),
            TreemapNode(key: 'small', weight: 1),
          ],
        ),
      );
      final target = TreemapLayoutEngine<String>().layout(
        tree: data.tree!,
        viewport: const TreemapBounds.fromLTWH(0, 0, 400, 200),
        config: layout,
      );
      expect(target.hiddenItems, hasLength(1));
      expect(
        TreemapPresentationState.fromData(
          data: data,
          targetSnapshot: target,
        ).issues,
        isEmpty,
      );
      expect(TreemapPresentationState.fromData(data: data).issues, isEmpty);
    },
  );
}
