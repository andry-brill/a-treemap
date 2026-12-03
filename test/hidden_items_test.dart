import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap/src/controller.dart'
    show TreemapControllerAttachment;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'node_strategy_test.dart' show CallbackNodes, tree;
import 'support/pump_app.dart';

class CaptureTiles implements TreemapTileLayer<String> {
  late TreemapVisualContext<String> visual;
  @override
  TreemapAppearanceResolver<String>? get appearance => null;
  @override
  Widget build(BuildContext context, TreemapVisualContext<String> visual) {
    this.visual = visual;
    return const SizedBox.expand();
  }
}

void main() {
  testWidgets(
    'hiding clears plot hover and keyboard targets but preserves source selection',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final tiles = CaptureTiles();
      final source = tree([70, 25, 3, 2]);
      var width = 1000.0;
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return Center(
              child: SizedBox(
                width: width,
                height: 200,
                child: TreemapChart<String>(
                  data: TreemapData.fromTree(source),
                  tiles: tiles,
                  controller: controller,
                  layout: const TreemapLayoutConfig(
                    nodeStrategy: TreemapNodeStrategy.hideSmall(),
                    minimumWidth: 20,
                    policy: TreemapLayoutPolicy(
                      rootRule: TreemapLayoutRule(
                        strategy: TreemapLayoutStrategy<String>.dice(),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      const key = TreemapKey.source('n2');
      tiles.visual.actions.hover(key);
      tiles.visual.actions.focus(key);
      controller.selectEntry(key);
      await tester.pumpAndSettle();
      expect(tiles.visual.presentation.hoveredKey, key);
      rebuild(() => width = 100);
      await tester.pumpAndSettle();
      expect(tiles.visual.presentation.hoveredKey, isNull);
      expect(tiles.visual.presentation.keyboardFocusedKey, isNull);
      expect(controller.selectedEntries, contains(key));
      expect(
        tiles.visual.presentation.targetSnapshot!.index,
        isNot(contains(key)),
      );
      tiles.visual.actions.hover(key);
      await tester.pump();
      expect(tiles.visual.presentation.hoveredKey, isNull);
    },
  );

  testWidgets('empty/read-only state and empty builders without a chart', (
    tester,
  ) async {
    final controller = TreemapController<String>();
    addTearDown(controller.dispose);
    expect(controller.hiddenItems, same(controller.hiddenItems));
    expect(
      controller.hiddenItems,
      isNot(isA<ValueNotifier<TreemapHiddenItemsState<String>>>()),
    );
    expect(controller.hiddenItems.value.isEmpty, isTrue);
    expect(controller.hiddenItems.value.focusWeight, 0);
    var calls = 0;
    await tester.pumpTreemapApp(
      TreemapHiddenItems<String>(
        controller: controller,
        builder: (_, _) {
          calls++;
          return const Text('unexpected');
        },
      ),
    );
    expect(calls, 0);
  });

  testWidgets(
    'external multiline text preserves a 500 square viewport and original source metadata',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = tree([99999999, .00001]);
      TreemapPresentationState<String>? presentation;
      await tester.pumpTreemapApp(
        Center(
          child: SizedBox(
            width: 500,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 500,
                  height: 500,
                  child: TreemapChart<String>(
                    controller: controller,
                    data: TreemapData.fromTree(source),
                    tiles: testTreemapTiles<String>(),
                    layout: _hide,
                    onPresentationChanged: (state) {
                      presentation = state;
                      expect(
                        controller.hiddenItems.value.items,
                        state.hiddenItems,
                      );
                    },
                  ),
                ),
                TreemapHiddenItems<String>(
                  controller: controller,
                  builder: (_, hidden) => const Text(
                    'Hidden sources\nSecond line\nThird line',
                    key: ValueKey('outside'),
                    style: TextStyle(fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
        surfaceSize: const Size(700, 700),
      );
      await tester.pumpAndSettle();
      expect(
        presentation!.targetSnapshot!.viewport,
        const TreemapBounds.fromLTWH(0, 0, 500, 500),
      );
      final state = controller.hiddenItems.value;
      expect(state.items.single.node, same(source.nodes['n1']));
      expect(state.totalWeight, .00001);
      expect(state.focusWeight, source.totals['root']);
      expect(state.currentPath.last.key.sourceKey, 'root');
      expect(() => state.items.clear(), throwsUnsupportedError);
      expect(() => state.currentPath.clear(), throwsUnsupportedError);
      expect(() => state.items.single.path.clear(), throwsUnsupportedError);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('outside'))).dy,
        greaterThanOrEqualTo(
          tester.getBottomLeft(find.byType(TreemapChart<String>)).dy,
        ),
      );
    },
  );

  testWidgets(
    'automatic output without a display widget; all-hidden and resize recovery',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = tree([1, 1]);
      var height = 20.0;
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return Center(
              child: SizedBox(
                width: 200,
                height: height,
                child: TreemapChart<String>(
                  data: TreemapData.fromTree(source),
                  controller: controller,
                  tiles: testTreemapTiles<String>(),
                  layout: _hide.copyWith(minimumHeight: 40),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.items, hasLength(2));
      rebuild(() => height = 200);
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.items, isEmpty);
      expect(controller.hiddenItems.value.focusWeight, 2);
    },
  );

  testWidgets(
    'changed source labels and weights publish despite identical visible geometry',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      var source = tree([1000, 1]);
      var updates = 0;
      controller.hiddenItems.addListener(() => updates++);
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return _chart(controller, source);
          },
        ),
      );
      await tester.pumpAndSettle();
      final first = controller.hiddenItems.value;
      rebuild(
        () => source = TreemapNormalizer.normalize(
          TreemapNode<String>(
            key: 'root',
            label: 'Updated root',
            children: [
              TreemapNode(key: 'n0', weight: 1000),
              TreemapNode(
                key: 'n1',
                weight: 2,
                label: 'Updated name',
                data: 'payload',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(updates, 2);
      expect(controller.hiddenItems.value, isNot(first));
      expect(
        controller.hiddenItems.value.items.single.node.label,
        'Updated name',
      );
      expect(controller.hiddenItems.value.items.single.weight, 2);
      expect(
        controller.hiddenItems.value.currentPath.last.label,
        'Updated root',
      );
    },
  );

  testWidgets(
    'target membership is stable through animation, hover and selection',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = tree([70, 25, 3, 2]);
      final tiles = CaptureTiles();
      var width = 1000.0;
      var updates = 0;
      var general = 0;
      controller.hiddenItems.addListener(() => updates++);
      controller.addListener(() => general++);
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return Center(
              child: SizedBox(
                width: width,
                height: 200,
                child: TreemapChart<String>(
                  data: TreemapData.fromTree(source),
                  controller: controller,
                  tiles: tiles,
                  layout: _hide.copyWith(minimumWidth: 20, minimumHeight: 0),
                  transition: const TreemapTransitionSpec(
                    duration: Duration(seconds: 1),
                    curve: Curves.linear,
                  ),
                ),
              ),
            );
          },
        ),
        surfaceSize: const Size(1100, 400),
      );
      await tester.pumpAndSettle();
      rebuild(() => width = 100);
      await tester.pump();
      expect(controller.hiddenItems.value.items, hasLength(2));
      final count = updates;
      expect(general, 0);
      await tester.pump(const Duration(milliseconds: 500));
      expect(updates, count);
      tiles.visual.actions.hover(const TreemapKey.source('n0'));
      controller.selectEntry(const TreemapKey.source('n0'));
      await tester.pumpAndSettle();
      expect(updates, count);
      expect(general, 1);
    },
  );

  testWidgets('one actual layout pass and no layout feedback from listeners', (
    tester,
  ) async {
    final controller = TreemapController<String>();
    addTearDown(controller.dispose);
    var passes = 0;
    var calls = 0;
    final source = tree([1]);
    final strategy = CallbackNodes((context) {
      passes++;
      return {
        for (final item in context.items) item.key: TreemapNodeDisposition.hide,
      };
    });
    await tester.pumpTreemapApp(
      Column(
        children: [
          SizedBox(
            width: 200,
            height: 200,
            child: TreemapChart<String>(
              controller: controller,
              data: TreemapData.fromTree(source),
              tiles: testTreemapTiles<String>(),
              layout: TreemapLayoutConfig(nodeStrategy: strategy),
            ),
          ),
          TreemapHiddenItems<String>(
            controller: controller,
            builder: (_, hidden) {
              calls++;
              return Text('count ${hidden.items.length}');
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(passes, 1);
    expect(calls, 1);
    expect(find.text('count 1'), findsOneWidget);
  });

  testWidgets(
    'controller swap clears old output and switches standalone subscriptions',
    (tester) async {
      final first = TreemapController<String>();
      final second = TreemapController<String>();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var current = first;
      final source = tree([1000, 1]);
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return Column(
              children: [
                _chart(current, source),
                TreemapHiddenItems<String>(
                  controller: current,
                  builder: (_, hidden) => Text('A ${hidden.totalWeight}'),
                ),
                TreemapHiddenItems<String>(
                  controller: current,
                  builder: (_, hidden) => Text('B ${hidden.totalWeight}'),
                ),
              ],
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('A 1.0'), findsOneWidget);
      expect(find.text('B 1.0'), findsOneWidget);
      rebuild(() => current = second);
      await tester.pumpAndSettle();
      expect(
        first.hiddenItems.value,
        const TreemapHiddenItemsState<String>.empty(),
      );
      expect(second.hiddenItems.value.items, hasLength(1));
      expect(find.text('A 1.0'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(
        second.hiddenItems.value,
        const TreemapHiddenItemsState<String>.empty(),
      );
      // Chart/widget unmount must not dispose the caller's controller.
      await tester.pumpTreemapApp(_chart(second, source));
      await tester.pumpAndSettle();
      expect(second.hiddenItems.value.items, hasLength(1));
    },
  );

  testWidgets(
    'remount before queued clear retains newest output; disposal cancels pending work',
    (tester) async {
      final controller = TreemapController<String>();
      final first = TreemapControllerAttachment(controller);
      final old = _state(tree([1]).root.children.single);
      first.publish(old);
      first.detach();
      final second = TreemapControllerAttachment(controller);
      final newest = _state(tree([2]).root.children.single);
      second.publish(newest);
      first.publish(old);
      first.detach();
      var calls = 0;
      controller.hiddenItems.addListener(() => calls++);
      await tester.pump();
      expect(controller.hiddenItems.value, newest);
      expect(calls, 1);
      second.publish(old);
      controller.dispose();
      second.detach();
      await tester.pump();
      expect(calls, 1);
      expect(() => TreemapControllerAttachment(controller), throwsFlutterError);
    },
  );

  testWidgets(
    'two simultaneous chart attachments fail without corrupting the first',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = tree([1000, 1]);
      await tester.pumpTreemapApp(
        Column(
          children: [_chart(controller, source), _chart(controller, source)],
        ),
      );
      expect(
        tester.takeException(),
        isA<FlutterError>().having(
          (e) => e.toString(),
          'message',
          contains('only one mounted chart'),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.items, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'navigation and strategy changes update hidden sources and focus context',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = TreemapNormalizer.normalize(
        TreemapNode<String>(
          key: 'root',
          children: [
            TreemapNode(
              key: 'branch',
              children: [
                TreemapNode(key: 'big', weight: 1000),
                TreemapNode(key: 'tiny', weight: 1),
              ],
            ),
            TreemapNode(key: 'peer', weight: 1000),
          ],
        ),
      );
      var config = _hide;
      late StateSetter rebuild;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return _chart(controller, source, config: config);
          },
        ),
      );
      await tester.pumpAndSettle();
      controller.zoomTo('branch');
      await tester.pumpAndSettle();
      expect(
        controller.hiddenItems.value.currentPath.last.key.sourceKey,
        'branch',
      );
      expect(controller.hiddenItems.value.focusWeight, 1001);
      expect(controller.hiddenItems.value.items.single.key.sourceKey, 'tiny');
      rebuild(
        () => config = _hide.copyWith(
          nodeStrategy: const TreemapNodeStrategy.showAll(),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.items, isEmpty);
      controller.zoomOut();
      await tester.pumpAndSettle();
      expect(
        controller.hiddenItems.value.currentPath.last.key.sourceKey,
        'root',
      );
    },
  );

  testWidgets(
    'aggregate focus publishes original member weights and aggregate path',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      TreemapPresentationState<String>? output;
      final source = tree([70, 25, 3, 2]);
      final strategy = CallbackNodes(
        (context) => {
          for (final item in context.items)
            item.key: context.focusKey.isAggregate
                ? (item.weight == 3
                      ? TreemapNodeDisposition.hide
                      : TreemapNodeDisposition.show)
                : switch (item.weight) {
                    70 => TreemapNodeDisposition.show,
                    2 => TreemapNodeDisposition.hide,
                    _ => TreemapNodeDisposition.aggregate,
                  },
        },
      );
      await tester.pumpTreemapApp(
        SizedBox(
          width: 300,
          height: 200,
          child: TreemapChart<String>(
            controller: controller,
            data: TreemapData.fromTree(source),
            tiles: testTreemapTiles<String>(),
            layout: TreemapLayoutConfig(nodeStrategy: strategy),
            onPresentationChanged: (state) => output = state,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.totalWeight, 2);
      final aggregate = output!.targetSnapshot!.nodes.singleWhere(
        (node) => node.isAggregate,
      );
      controller.revealAggregate(
        aggregate.key,
        memberKeys: aggregate.aggregateMembers.map((node) => node.key),
      );
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.focusWeight, 28);
      expect(controller.hiddenItems.value.totalWeight, 3);
      expect(controller.hiddenItems.value.currentPath.last.key, aggregate.key);
      expect(
        controller.hiddenItems.value.items.single.node,
        same(source.nodes['n2']),
      );
      controller.zoomOut();
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.focusWeight, 100);
      expect(controller.hiddenItems.value.totalWeight, 2);
    },
  );

  testWidgets(
    'equivalent metadata deduplicates and detach clears waiting listeners',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final source = tree([1]);
      final attachment = TreemapControllerAttachment(controller);
      var calls = 0;
      controller.hiddenItems.addListener(() => calls++);
      final state = _state(source.root.children.single);
      attachment.publish(state);
      attachment.publish(_state(source.root.children.single));
      expect(controller.hiddenItems.value.isEmpty, isTrue);
      await tester.pump();
      expect(calls, 1);
      expect(controller.hiddenItems.value.hashCode, state.hashCode);
      attachment.publish(_state(source.root.children.single));
      await tester.pump();
      expect(calls, 1);
      attachment.detach();
      await tester.pump();
      expect(calls, 2);
      expect(
        controller.hiddenItems.value,
        const TreemapHiddenItemsState<String>.empty(),
      );
    },
  );

  testWidgets('external text works with RTL, enlarged text and reduced motion', (
    tester,
  ) async {
    final controller = TreemapController<String>();
    addTearDown(controller.dispose);
    await tester.pumpTreemapApp(
      Column(
        children: [
          _chart(controller, tree([1000, 1])),
          TreemapHiddenItems<String>(
            controller: controller,
            builder: (context, hidden) => Text(
              '${Directionality.of(context)}: ${hidden.items.single.node.key}',
            ),
          ),
        ],
      ),
      textDirection: TextDirection.rtl,
      textScaler: const TextScaler.linear(1.8),
    );
    await tester.pumpAndSettle();
    expect(find.text('TextDirection.rtl: n1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

const _hide = TreemapLayoutConfig<String>(
  nodeStrategy: TreemapNodeStrategy.hideSmall(),
  minimumWidth: 24,
  minimumHeight: 24,
  policy: TreemapLayoutPolicy(
    rootRule: TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
  ),
);
Widget _chart(
  TreemapController<String> controller,
  TreemapNormalizedTree<String> source, {
  TreemapLayoutConfig<String> config = _hide,
}) => SizedBox(
  width: 300,
  height: 200,
  child: TreemapChart<String>(
    controller: controller,
    data: TreemapData.fromTree(source),
    tiles: testTreemapTiles<String>(),
    layout: config,
  ),
);
TreemapHiddenItemsState<String> _state(TreemapNode<String> node) =>
    TreemapHiddenItemsState(
      items: [
        TreemapHiddenItem(node: node, weight: node.weight, path: const []),
      ],
      focusWeight: node.weight,
      currentPath: const [],
    );
