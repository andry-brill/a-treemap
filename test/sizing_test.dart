import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hidden_items_test.dart' show CaptureTiles;
import 'node_strategy_test.dart' show tree, CallbackNodes;
import 'support/pump_app.dart';

TreemapSurroundingContent<String> box(double height) =>
    TreemapSurroundingContent.widget(child: SizedBox(height: height));

Widget frame(Widget child, {double width = 500, double? height}) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(width: width, height: height, child: child),
);

void main() {
  test('sizing validates dimension combinations and has value equality', () {
    expect(
      const TreemapSizing.viewport(height: 500),
      const TreemapSizing.viewport(height: 500),
    );
    expect(
      const TreemapSizing.viewport(height: 500).hashCode,
      const TreemapSizing.viewport(height: 500).hashCode,
    );
    expect(
      const TreemapSizing.allocated(),
      isNot(const TreemapSizing.viewport(height: 500)),
    );
    for (final create in <Object Function()>[
      () => TreemapSizing.viewport(),
      () => TreemapSizing.viewport(width: 500),
      () => TreemapSizing.viewport(width: 500, height: 500, aspectRatio: 1),
      () => TreemapSizing.viewport(height: -1),
      () => TreemapSizing.viewport(aspectRatio: double.nan),
      () => TreemapSizing.viewport(width: double.infinity, height: 1),
    ]) {
      expect(create, throwsAssertionError);
    }
    expect(
      () => TreemapSurroundingGrid<String>(top: box(1), topStart: box(1)),
      throwsAssertionError,
    );
  });

  for (final entry in [
    (const TreemapSizing.allocated(), const Size(500, 400)),
    (const TreemapSizing.viewport(aspectRatio: 1), const Size(500, 500)),
    (const TreemapSizing.viewport(height: 300), const Size(500, 300)),
    (
      const TreemapSizing.viewport(width: 400, height: 300),
      const Size(400, 300),
    ),
    (
      const TreemapSizing.viewport(width: 400, aspectRatio: 2),
      const Size(400, 200),
    ),
    (
      const TreemapSizing.viewport(height: 200, aspectRatio: 2),
      const Size(400, 200),
    ),
  ]) {
    testWidgets(
      'resolves sizing ${entry.$1.width}/${entry.$1.height}/${entry.$1.aspectRatio}',
      (tester) async {
        final tiles = CaptureTiles();
        await tester.pumpTreemapApp(
          frame(
            TreemapChart<String>(
              data: TreemapData.fromTree(tree([3, 2])),
              tiles: tiles,
              sizing: entry.$1,
              surrounding: TreemapSurroundingGrid(
                top: box(40),
                bottom: box(60),
              ),
            ),
            height: entry.$1.isViewport ? null : 500,
          ),
        );
        await tester.pumpAndSettle();
        final viewport = tiles.visual.presentation.targetSnapshot!.viewport;
        expect(Size(viewport.width, viewport.height), entry.$2);
        expect(
          tester.getSize(find.byType(TreemapChart<String>)),
          Size(
            entry.$1.isViewport ? 500 : entry.$2.width,
            entry.$1.isViewport ? entry.$2.height + 100 : 500,
          ),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'viewport overflow preserves dimensions without scrolling or clipping',
    (tester) async {
      final tiles = CaptureTiles();
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: TreemapData.fromTree(tree([3, 2])),
            tiles: tiles,
            sizing: const TreemapSizing.viewport(width: 500, height: 500),
            surrounding: TreemapSurroundingGrid(top: box(40), bottom: box(60)),
          ),
          width: 300,
          height: 200,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(TreemapChart<String>)),
        const Size(300, 200),
      );
      final viewport = tiles.visual.presentation.targetSnapshot!.viewport;
      expect(Size(viewport.width, viewport.height), const Size(500, 500));
      expect(
        find.descendant(
          of: find.byType(TreemapChart<String>),
          matching: find.byType(Scrollable),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'aspect sizing subtracts padding and fixed side widths with RTL',
    (tester) async {
      final tiles = CaptureTiles();
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: TreemapData.fromTree(tree([3, 2])),
            tiles: tiles,
            sizing: const TreemapSizing.viewport(aspectRatio: 2),
            surrounding: TreemapSurroundingGrid(
              padding: const EdgeInsets.all(10),
              columnGap: 5,
              rowGap: 8,
              top: box(20),
              bottom: box(30),
              middleStart: TreemapSurroundingContent.widget(
                child: SizedBox(key: const ValueKey('side')),
              ),
              middleStartExtent: 75,
            ),
          ),
        ),
        textDirection: TextDirection.rtl,
      );
      await tester.pumpAndSettle();
      final viewport = tiles.visual.presentation.targetSnapshot!.viewport;
      expect(Size(viewport.width, viewport.height), const Size(400, 200));
      expect(
        tester.getSize(find.byType(TreemapChart<String>)),
        const Size(500, 286),
      );
      expect(tester.getTopLeft(find.byKey(const ValueKey('side'))).dx, 415);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('parent scrolling exposes an interactive footer', (tester) async {
    var taps = 0;
    await tester.pumpTreemapApp(
      frame(
        SingleChildScrollView(
          child: TreemapChart<String>(
            data: TreemapData.fromTree(tree([3, 2])),
            tiles: CaptureTiles(),
            sizing: const TreemapSizing.viewport(height: 500),
            surrounding: TreemapSurroundingGrid(
              bottom: TreemapSurroundingContent.widget(
                child: GestureDetector(
                  onTap: () => taps++,
                  child: const SizedBox(height: 80, child: Text('Footer')),
                ),
              ),
            ),
          ),
        ),
        height: 200,
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Footer'));
    expect(taps, 1);
    expect(tester.takeException(), isNull);
  });

  for (final viewportMode in [false, true]) {
    testWidgets(
      'hidden footer stays stable, shares state, and clears: viewport=$viewportMode',
      (tester) async {
        final controller = TreemapController<String>();
        addTearDown(controller.dispose);
        final tiles = CaptureTiles();
        var source = tree([99999999, .00001, .00001]);
        late StateSetter rebuild;
        TreemapHiddenItemsState<String>? inside;
        TreemapHiddenItemsState<String>? outside;
        await tester.pumpTreemapApp(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return frame(
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: viewportMode ? null : 500,
                      child: TreemapChart<String>(
                        data: TreemapData.fromTree(source),
                        tiles: tiles,
                        controller: controller,
                        sizing: viewportMode
                            ? const TreemapSizing.viewport(height: 300)
                            : const TreemapSizing.allocated(),
                        layout: const TreemapLayoutConfig(
                          nodeStrategy: TreemapNodeStrategy.hideSmall(),
                          minimumWidth: 20,
                          minimumHeight: 20,
                        ),
                        surrounding: TreemapSurroundingGrid(
                          rowGap: 10,
                          bottom: TreemapSurroundingContent.column(
                            children: [
                              TreemapSurroundingContent.hiddenItems(
                                allocatedExtent: 60,
                                builder: (context, state) {
                                  inside = state;
                                  return const SizedBox(
                                    height: 80,
                                    child: Text('Hidden sources'),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    TreemapHiddenItems(
                      controller: controller,
                      builder: (context, state) {
                        outside = state;
                        return const SizedBox.shrink();
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();
        expect(inside, same(controller.hiddenItems.value));
        expect(outside, same(inside));
        expect(controller.hiddenItems.value.items, hasLength(2));
        expect(
          tiles.visual.presentation.targetSnapshot!.viewport.height,
          viewportMode ? 300 : 430,
        );
        expect(
          tester.getSize(find.byType(TreemapChart<String>)).height,
          viewportMode ? 390 : 500,
        );
        rebuild(() => source = tree([3, 2]));
        await tester.pumpAndSettle();
        expect(controller.hiddenItems.value.isEmpty, isTrue);
        expect(find.text('Hidden sources'), findsNothing);
        expect(
          tiles.visual.presentation.targetSnapshot!.viewport.height,
          viewportMode ? 300 : 430,
        );
        expect(
          tester.getSize(find.byType(TreemapChart<String>)).height,
          viewportMode ? 300 : 500,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'switching sizing preserves viewport state and controller ownership',
    (tester) async {
      var viewport = false;
      late StateSetter rebuild;
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return frame(
              TreemapChart<String>(
                data: TreemapData.fromTree(tree([3, 2])),
                tiles: CaptureTiles(),
                controller: controller,
                sizing: viewport
                    ? const TreemapSizing.viewport(height: 200)
                    : const TreemapSizing.allocated(),
              ),
              height: 500,
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final viewportFinder = find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_TreemapViewport<String>',
      );
      final state = tester.state(viewportFinder);
      controller.selectEntry(const TreemapKey.source('n0'));
      rebuild(() => viewport = true);
      await tester.pumpAndSettle();
      expect(tester.state(viewportFinder), same(state));
      expect(
        controller.selectedEntries,
        contains(const TreemapKey.source('n0')),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('missing hidden reservation fails before layout feedback', (
    tester,
  ) async {
    await tester.pumpTreemapApp(
      frame(
        TreemapChart<String>(
          data: TreemapData.fromTree(tree([3, 2])),
          tiles: CaptureTiles(),
          surrounding: TreemapSurroundingGrid(
            bottom: TreemapSurroundingContent.hiddenItems(
              builder: (_, _) => const Text('Hidden'),
            ),
          ),
        ),
        height: 500,
      ),
    );
    expect(tester.takeException().toString(), contains('allocatedExtent'));
  });

  testWidgets('side slots require widths in viewport mode', (tester) async {
    await tester.pumpTreemapApp(
      frame(
        TreemapChart<String>(
          data: TreemapData.fromTree(tree([3, 2])),
          tiles: CaptureTiles(),
          sizing: const TreemapSizing.viewport(height: 200),
          surrounding: TreemapSurroundingGrid(middleStart: box(20)),
        ),
      ),
    );
    expect(tester.takeException().toString(), contains('middleStartExtent'));
  });
  for (final sizing in [
    const TreemapSizing.allocated(),
    const TreemapSizing.viewport(height: 200),
  ]) {
    testWidgets(
      'all-hidden content with internal controller settles once: ${sizing.isViewport}',
      (tester) async {
        var passes = 0;
        final strategy = CallbackNodes((context) {
          passes++;
          return {
            for (final item in context.items)
              item.key: TreemapNodeDisposition.hide,
          };
        });
        await tester.pumpTreemapApp(
          frame(
            TreemapChart<String>(
              data: TreemapData.fromTree(tree([1, 1])),
              tiles: CaptureTiles(),
              sizing: sizing,
              layout: TreemapLayoutConfig(nodeStrategy: strategy),
              surrounding: TreemapSurroundingGrid(
                bottom: TreemapSurroundingContent.hiddenItems(
                  allocatedExtent: 60,
                  builder: (_, state) => Text('Hidden ${state.items.length}'),
                ),
              ),
            ),
            height: sizing.isViewport ? null : 300,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Hidden 2'), findsOneWidget);
        expect(passes, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'surrounding subscriptions switch controllers and detach cleanly',
    (tester) async {
      final first = TreemapController<String>();
      final second = TreemapController<String>();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var current = first;
      final source = tree([99999999, .00001]);
      late StateSetter rebuild;
      TreemapHiddenItemsState<String>? displayed;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return frame(
              TreemapChart<String>(
                data: TreemapData.fromTree(source),
                tiles: CaptureTiles(),
                controller: current,
                sizing: const TreemapSizing.viewport(height: 200),
                layout: const TreemapLayoutConfig(
                  nodeStrategy: TreemapNodeStrategy.hideSmall(),
                  minimumWidth: 20,
                ),
                surrounding: TreemapSurroundingGrid(
                  bottom: TreemapSurroundingContent.hiddenItems(
                    builder: (_, state) {
                      displayed = state;
                      return Text('Hidden ${state.items.length}');
                    },
                  ),
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(displayed, same(first.hiddenItems.value));
      rebuild(() => current = second);
      await tester.pumpAndSettle();
      expect(first.hiddenItems.value.isEmpty, isTrue);
      expect(displayed, same(second.hiddenItems.value));
      await tester.pumpTreemapApp(const SizedBox());
      await tester.pumpAndSettle();
      expect(second.hiddenItems.value.isEmpty, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('hidden side reservation stays fixed even when empty', (
    tester,
  ) async {
    final tiles = CaptureTiles();
    await tester.pumpTreemapApp(
      frame(
        TreemapChart<String>(
          data: TreemapData.fromTree(tree([3, 2])),
          tiles: tiles,
          sizing: const TreemapSizing.viewport(aspectRatio: 1),
          surrounding: TreemapSurroundingGrid(
            middleEndExtent: 80,
            middleEnd: TreemapSurroundingContent.hiddenItems(
              builder: (_, _) => const Text('unused'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tiles.visual.presentation.targetSnapshot!.viewport.width, 420);
    expect(tiles.visual.presentation.targetSnapshot!.viewport.height, 420);
    expect(find.text('unused'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ratio alone diagnoses an unbounded width', (tester) async {
    await tester.pumpTreemapApp(
      OverflowBox(
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: TreemapSurroundingLayout(
          treemap: const SizedBox(),
          sizing: const TreemapSizing.viewport(aspectRatio: 1),
        ),
      ),
    );
    final errors = <Object>[];
    Object? error;
    while ((error = tester.takeException()) != null) {
      errors.add(error!);
    }
    expect(errors.join(' '), contains('finite available width'));
  });
}
