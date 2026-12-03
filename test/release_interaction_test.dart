import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

TreemapData<String> items() => TreemapNormalizer.prepare(
  TreemapNode(
    key: 'root',
    children: [
      for (final key in ['a', 'b', 'c']) TreemapNode(key: key, weight: 1),
    ],
  ),
);
const dice = TreemapLayoutPolicy<String>(
  rootRule: TreemapLayoutRule(strategy: TreemapLayoutStrategy.dice()),
);
Widget box(Widget chart) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(width: 300, height: 160, child: chart),
);
void main() {
  for (final supplied in [false, true]) {
    testWidgets(
      'owned and supplied controllers respect chart selection caps ($supplied)',
      (tester) async {
        final controller = supplied ? TreemapController<String>() : null;
        if (controller != null) addTearDown(controller.dispose);
        final data = items();
        late TreemapPresentationState<String> state;
        Future<void> pump(int? limit) async {
          await tester.pumpTreemapApp(
            box(
              TreemapChart<String>(
                data: data,
                controller: controller,
                tiles: testTreemapTiles(),
                layout: const TreemapLayoutConfig(policy: dice),
                interaction: const TreemapInteractionConfig(
                  zoomOnNodeTap: false,
                  selectOnNodeTap: true,
                ),
                selection: TreemapSelectionConfig(maximumSelections: limit),
                onPresentationChanged: (s) => state = s,
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pump(null);
        Future<void> tap(int i) async {
          await tester.tapAt(Offset(50 + i * 100, 80));
          await tester.pumpAndSettle();
        }

        await tap(0);
        await tap(1);
        expect(state.selectedEntries.map((k) => k.sourceKey), ['a', 'b']);
        await tap(2);
        await pump(2);
        expect(state.selectedEntries.map((k) => k.sourceKey), ['b', 'c']);
        await tap(1);
        expect(state.selectedEntries.map((k) => k.sourceKey), ['c']);
        await pump(1);
        await tap(0);
        expect(state.selectedEntries.map((k) => k.sourceKey), ['a']);
        if (controller != null) {
          await pump(null);
          controller.setSelection([
            for (final k in ['b', 'c', 'a']) TreemapKey.source(k),
          ]);
          expect(controller.selectedKeys, ['b', 'c', 'a']);
          await tester.pumpWidget(const SizedBox());
          expect(controller.selectedKeys, ['a']);
        }
      },
    );
  }
  testWidgets(
    'omitted config inherits a supplied limit and controlled proposals keep ownership',
    (tester) async {
      final data = items(),
          controller = TreemapController<String>(maximumSelections: 2);
      addTearDown(controller.dispose);
      final owned = {
        for (final k in ['a', 'b', 'c']) TreemapKey.source(k),
      };
      final proposals = <Set<TreemapKey<String>>>[];
      Future<void> pump(TreemapSelectionConfig<String>? selection) async {
        await tester.pumpTreemapApp(
          box(
            TreemapChart<String>(
              data: data,
              controller: controller,
              tiles: testTreemapTiles(),
              layout: const TreemapLayoutConfig(policy: dice),
              selection: selection,
              interaction: TreemapInteractionConfig(
                zoomOnNodeTap: false,
                selectOnNodeTap: true,
                onSelectionChanged: (s, _) => proposals.add(s),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump(null);
      controller.setSelection(owned);
      expect(controller.selectedKeys, ['b', 'c']);
      controller.clearSelection();
      await pump(TreemapSelectionConfig(selected: owned, maximumSelections: 2));
      expect(proposals.last.map((k) => k.sourceKey), ['b', 'c']);
      await tester.tapAt(const Offset(50, 80));
      await tester.pumpAndSettle();
      expect(proposals.last.map((k) => k.sourceKey), ['c', 'a']);
      expect(owned.map((k) => k.sourceKey), ['a', 'b', 'c']);
      expect(controller.selectedKeys, isEmpty);
    },
  );
  testWidgets(
    'only the initiating pointer can tap and slop cancellation is permanent',
    (tester) async {
      var taps = 0, longPress = 0;
      Future<void> pump() async {
        await tester.pumpTreemapApp(
          box(
            TreemapChart<String>(
              data: items(),
              tiles: testTreemapTiles(),
              layout: const TreemapLayoutConfig(policy: dice),
              interaction: TreemapInteractionConfig(
                tapSlop: 10,
                longPressDuration: const Duration(milliseconds: 200),
                onNodeTap: (_) => taps++,
                onNodeLongPress: (_) => longPress++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump();
      const start = Offset(40, 60);
      var gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(100, 0));
      await gesture.moveTo(start);
      await tester.pump(const Duration(milliseconds: 250));
      await gesture.up();
      expect([taps, longPress], [0, 0]);
      gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(9, 0));
      await gesture.up();
      expect(taps, 1);
      gesture = await tester.startGesture(start);
      await gesture.moveBy(const Offset(11, 0));
      await gesture.up();
      expect(taps, 1);
      gesture = await tester.startGesture(start);
      await gesture.cancel();
      expect(taps, 1);
      gesture = await tester.startGesture(start, pointer: 17);
      final second = await tester.startGesture(
        const Offset(150, 60),
        pointer: 18,
      );
      await second.up();
      expect(taps, 1);
      await gesture.up();
      expect(taps, 2);
      gesture = await tester.startGesture(start);
      await pump();
      await gesture.up();
      expect(taps, 2);
    },
  );
  testWidgets(
    'revealed group refreshes original members, then falls back when its source tiles fit',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      late TreemapPresentationState<String> state;
      Future<void> pump(double small) async {
        final data = TreemapNormalizer.prepare(
          TreemapNode(
            key: 'root',
            children: [
              TreemapNode(key: 'large', weight: 70),
              TreemapNode(key: 'x', weight: small),
              TreemapNode(key: 'y', weight: small),
            ],
          ),
        );
        await tester.pumpTreemapApp(
          box(
            TreemapChart<String>(
              data: data,
              controller: controller,
              tiles: testTreemapTiles(),
              layout: const TreemapLayoutConfig(
                policy: dice,
                minimumWidth: 15,
                nodeStrategy: TreemapNodeStrategy.readable(),
              ),
              onPresentationChanged: (s) => state = s,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump(2);
      final key = state.targetSnapshot!.nodes
          .singleWhere((n) => n.isAggregate)
          .key;
      controller.selectEntry(key);
      controller.revealAggregate(key);
      await tester.pumpAndSettle();
      await pump(2.1);
      expect(controller.focusKey, key);
      expect(controller.selectedEntries, {key});
      expect(state.targetSnapshot!.nodes.map((n) => n.weight), [2.1, 2.1]);
      await pump(30);
      expect(controller.focusKey, const TreemapKey.source('root'));
      expect(controller.selectedEntries, isEmpty);
      expect(state.targetSnapshot!.nodes.where((n) => n.isAggregate), isEmpty);
    },
  );
  for (final zero in [false, true]) {
    testWidgets(
      'recoverable branch handles Escape and Backspace, then yields at root ($zero)',
      (tester) async {
        final controller = TreemapController<String>();
        addTearDown(controller.dispose);
        final data = TreemapNormalizer.prepare(
          TreemapNode(
            key: 'root',
            children: [
              TreemapNode(
                key: 'branch',
                children: [
                  for (var i = 0; i < 4; i++)
                    TreemapNode(key: 'leaf$i', weight: zero ? 0 : 1),
                ],
              ),
              TreemapNode(key: 'large', weight: 4),
            ],
          ),
        );
        var hostBack = 0;
        Future<void> pump({bool enabled = true}) async {
          await tester.pumpTreemapApp(
            Focus(
              onKeyEvent: (_, e) {
                if (e is KeyDownEvent &&
                    [
                      LogicalKeyboardKey.escape,
                      LogicalKeyboardKey.backspace,
                    ].contains(e.logicalKey)) {
                  hostBack++;
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: box(
                TreemapChart<String>(
                  data: data,
                  controller: controller,
                  tiles: testTreemapTiles(),
                  autofocus: true,
                  interaction: TreemapInteractionConfig(enabled: enabled),
                  layout: const TreemapLayoutConfig(
                    policy: dice,
                    minimumWidth: 90,
                    nodeStrategy: TreemapNodeStrategy.hideSmall(),
                    maxVisibleDepth: 1,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        await pump();
        for (final key in [
          LogicalKeyboardKey.escape,
          LogicalKeyboardKey.backspace,
        ]) {
          controller.zoomTo('branch');
          await tester.pumpAndSettle();
          expect(
            find.text(zero ? 'allZero' : 'allItemsHidden'),
            findsOneWidget,
          );
          await tester.sendKeyEvent(key);
          await tester.pumpAndSettle();
          expect(controller.canZoomOut, isFalse);
          await tester.sendKeyEvent(key);
          await tester.pump();
        }
        expect(hostBack, 2);
        controller.zoomTo('branch');
        await pump(enabled: false);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        expect(controller.canZoomOut, isTrue);
        expect(hostBack, 3);
      },
    );
  }
  test('deep projection retains immutable parent links and materializes paths on demand', () {
    var root = TreemapNode(key: 1000, weight: 1);
    for (var i = 999; i >= 0; i--) {
      root = TreemapNode(key: i, children: [root]);
    }
    final data = TreemapNormalizer.prepare(root);
    final engine = TreemapLayoutEngine<int>();
    const viewport = TreemapBounds.fromLTWH(0, 0, 100, 100);
    final snapshot = engine.layout(tree: data.tree!, viewport: viewport);
    final state = TreemapPresentationState.fromData(
      data: data,
      targetSnapshot: snapshot,
    );
    expect(state.details.values.where((d) => d.isPathMaterialized), isEmpty);
    final leaf = state.details[const TreemapKey.source(1000)]!;
    final path = leaf.path;
    expect(path.map((e) => e.key.sourceKey), List.generate(1001, (i) => i));
    expect(
      state.details.values.where((d) => d.isPathMaterialized),
      hasLength(1),
    );
    final next = engine.layout(
      tree: data.tree!,
      viewport: viewport,
      focus: TreemapFocus.source(997),
    );
    final focused = TreemapPresentationState.fromData(
      data: data,
      targetSnapshot: next,
    );
    expect(focused.details[leaf.key]!.path, hasLength(1001));
    expect(leaf.path, same(path));
    expect(() => path.clear(), throwsUnsupportedError);
  });
}
