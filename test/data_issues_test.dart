import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap/src/presentation/coordinator.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hidden_items_test.dart' show CaptureTiles;
import 'node_strategy_test.dart' show CallbackNodes;
import 'support/pump_app.dart';
import 'support/overlay_builders.dart';

TreemapData<String> invalid() => TreemapNormalizer.prepare(
  TreemapNode(
    key: 'root',
    children: [
      TreemapNode(key: '', weight: -1),
      TreemapNode(key: 'same', weight: double.nan),
      TreemapNode(key: 'same', weight: double.infinity),
    ],
  ),
);
TreemapData<String> valid() => TreemapNormalizer.prepare(
  TreemapNode(
    key: 'root',
    children: [
      TreemapNode(
        key: 'group',
        children: [
          TreemapNode(key: 'large', weight: 99999999),
          TreemapNode(key: 'tiny', weight: .00001),
        ],
      ),
      TreemapNode(
        key: 'zeroGroup',
        children: [TreemapNode(key: 'zero', weight: 0)],
      ),
    ],
  ),
);
Widget frame(Widget child, {double? height = 400}) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(width: 500, height: height, child: child),
);

void main() {
  test('preparation collects ordered occurrences and preserves strict normalization', () {
    final data = invalid();
    expect(data.tree, isNull);
    expect(data.hasSevereIssues, isTrue);
    expect(data.issues.map((issue) => issue.code), [
      TreemapValidationCode.emptyKey,
      TreemapValidationCode.invalidWeight,
      TreemapValidationCode.invalidWeight,
      TreemapValidationCode.duplicateKey,
      TreemapValidationCode.invalidWeight,
    ]);
    expect(
      data.issues.every((issue) => issue.isSevere && issue.code.isSevere),
      isTrue,
    );
    expect(data.nonSevereIssues, isEmpty);
    expect(() => data.issues.clear(), throwsUnsupportedError);
    expect(() => data.severeIssues.clear(), throwsUnsupportedError);
    expect(() => TreemapData<String>.invalid([]), throwsArgumentError);
    expect(
      () => TreemapNormalizer.normalize(TreemapNode(key: 'bad', weight: -1)),
      throwsA(isA<TreemapValidationException<String>>()),
    );
  });

  test('empty and all-zero are exclusive successful outcomes; mixed weights are normal', () {
    for (final weight in [0.0, 10.0]) {
      final data = TreemapNormalizer.prepare(
        TreemapNode(key: 'root', weight: weight),
      );
      expect(data.tree, isNotNull);
      expect(data.issues.single.code, TreemapValidationCode.empty);
      expect(data.issues.single.isSevere, isFalse);
    }
    final root = TreemapNode(
      key: 'root',
      children: [
        TreemapNode(key: 'a'),
        TreemapNode(key: 'b'),
      ],
    );
    final zero = TreemapNormalizer.prepare(root);
    expect(zero.issues.single.code, TreemapValidationCode.allZero);
    expect(zero.tree, isNotNull);
    expect(TreemapNormalizer.normalize(root).nodes, hasLength(3));
    expect(
      TreemapData.fromTree(zero.tree!).issues.single.code,
      TreemapValidationCode.allZero,
    );
    expect(() => TreemapData.invalid(zero.issues), throwsArgumentError);
    expect(valid().issues, isEmpty);
    expect(() => zero.nonSevereIssues.clear(), throwsUnsupportedError);
  });

  test('aliases and invalid promoted parents remain severe', () {
    final leaf = TreemapNode(key: 'a', weight: 1);
    expect(
      TreemapNormalizer.prepare(
        TreemapNode(key: 'root', children: [leaf, leaf]),
      ).issues.single.code,
      TreemapValidationCode.cycle,
    );
    final result = TreemapNormalizer.prepare(
      TreemapNode(
        key: 'root',
        children: [
          TreemapNode(key: 'bad', weight: -1, children: [leaf]),
        ],
      ),
      singleChildPolicy: TreemapSingleChildPolicy.promote,
    );
    expect(result.issues.single.key, 'bad');
    expect(result.tree, isNull);
  });

  for (final sizing in [
    const TreemapSizing.allocated(),
    const TreemapSizing.viewport(height: 250),
  ]) {
    testWidgets(
      'default severe view preserves sizing and skips layout: ${sizing.isViewport}',
      (tester) async {
        var passes = 0;
        var nonSevereCalls = 0;
        TreemapPresentationState<String>? output;
        await tester.pumpTreemapApp(
          frame(
            TreemapChart<String>(
              data: invalid(),
              tiles: CaptureTiles(),
              sizing: sizing,
              layout: TreemapLayoutConfig(
                nodeStrategy: CallbackNodes((_) {
                  passes++;
                  throw StateError('must not layout');
                }),
              ),
              nonSevereIssueBuilder: (_, _) {
                nonSevereCalls++;
                return const Text('wrong');
              },
              onPresentationChanged: (state) => output = state,
              surrounding: const TreemapSurroundingGrid(
                top: TreemapSurroundingContent.widget(
                  child: SizedBox(height: 40, child: Text('Header')),
                ),
              ),
            ),
            height: sizing.isViewport ? null : 400,
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Issue with data: emptyKey, invalidWeight, duplicateKey'),
          findsOneWidget,
        );
        expect(find.text('Header'), findsOneWidget);
        expect(passes, 0);
        expect(nonSevereCalls, 0);
        expect(output!.targetSnapshot, isNull);
        expect(output!.displayedSnapshot, isNull);
        expect(output!.currentPath, isEmpty);
        expect(output!.interactionEnabled, isFalse);
        expect(
          tester.getSize(find.byType(TreemapChart<String>)).height,
          sizing.isViewport ? 290 : 400,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'custom severe builder receives all severe occurrences, without non-severe entries',
    (tester) async {
      final source = [
        ...invalid().issues,
        TreemapNormalizer.prepare(TreemapNode(key: 'empty')).issues.single,
      ];
      final data = TreemapData.invalid(source);
      source.clear();
      List<TreemapValidationIssue<String>>? seen;
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: data,
            tiles: CaptureTiles(),
            severeIssueBuilder: (_, issues) {
              seen = issues;
              return Text('${issues.length} errors');
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('5 errors'), findsOneWidget);
      expect(seen, same(data.severeIssues));
      expect(() => seen!.clear(), throwsUnsupportedError);
      expect(data.issues, hasLength(6));
    },
  );

  testWidgets(
    'empty defaults to its enum name and custom all-zero message follows focus',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final data = valid();
      TreemapPresentationState<String>? output;
      var calls = 0;
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: data,
            tiles: CaptureTiles(),
            controller: controller,
            nonSevereIssueBuilder: (_, issues) {
              calls++;
              return Text('${issues.single.code.name}: ${issues.single.key}');
            },
            onPresentationChanged: (state) => output = state,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, 0);
      controller.zoomTo('zeroGroup');
      await tester.pumpAndSettle();
      expect(find.text('allZero: zeroGroup'), findsOneWidget);
      expect(output!.issues.single.code, TreemapValidationCode.allZero);
      expect(output!.canZoomOut, isTrue);
      expect(data.issues, isEmpty);
      controller.zoomOut();
      await tester.pumpAndSettle();
      expect(find.text('allZero: zeroGroup'), findsNothing);
      expect(output!.issues, isEmpty);
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: TreemapNormalizer.prepare(TreemapNode(key: 'root')),
            tiles: CaptureTiles(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('empty'), findsOneWidget);
      expect(
        tester.getSize(find.byType(TreemapChart<String>)),
        const Size(500, 400),
      );
    },
  );

  testWidgets(
    'invalid transition resets source, hidden output, focus and selection; recovery starts at root',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      var data = valid();
      final tiles = CaptureTiles();
      late StateSetter rebuild;
      TreemapPresentationState<String>? output;
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return frame(
              TreemapChart<String>(
                data: data,
                tiles: tiles,
                controller: controller,
                layout: const TreemapLayoutConfig(
                  nodeStrategy: TreemapNodeStrategy.hideSmall(),
                  minimumWidth: 24,
                  minimumHeight: 24,
                ),
                onPresentationChanged: (state) => output = state,
                transition: const TreemapTransitionSpec(
                  duration: Duration(milliseconds: 100),
                  curve: Curves.linear,
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      controller.zoomTo('group');
      controller.select('large');
      await tester.pumpAndSettle();
      expect(controller.hiddenItems.value.items, isNotEmpty);
      tiles.visual.actions.hover(const TreemapKey.source('large'));
      tiles.visual.actions.focus(const TreemapKey.source('large'));
      await tester.pump();
      rebuild(() => data = invalid());
      await tester.pumpAndSettle();
      expect(controller.currentPath, isEmpty);
      expect(controller.focusKey, isNull);
      expect(controller.selectedEntries, isEmpty);
      expect(controller.hiddenItems.value.isEmpty, isTrue);
      expect(output!.hoveredKey, isNull);
      expect(output!.keyboardFocusedKey, isNull);
      expect(output!.isAnimating, isFalse);
      expect(
        controller.zoomTo('group').status,
        TreemapCommandStatus.missingKey,
      );
      controller.selectEntry(
        const TreemapKey.aggregate(
          aggregateParent: TreemapKey.source('root'),
          aggregateSignature: 1,
        ),
      );
      expect(controller.selectedEntries, isEmpty);
      rebuild(() => data = valid());
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('root'));
      expect(controller.selectedEntries, isEmpty);
      expect(output!.data.hasSevereIssues, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'invalid charts retain exclusive ownership and can swap controllers',
    (tester) async {
      final first = TreemapController<String>();
      final second = TreemapController<String>();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      var controller = first;
      late StateSetter rebuild;
      final data = invalid();
      await tester.pumpTreemapApp(
        StatefulBuilder(
          builder: (_, setState) {
            rebuild = setState;
            return frame(
              TreemapChart<String>(
                data: data,
                tiles: CaptureTiles(),
                controller: controller,
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(
        () => TreemapChartCoordinator<String>(
          data: data,
          controller: first,
          layout: const TreemapLayoutConfig(),
          interaction: const TreemapInteractionConfig(),
          selection: TreemapSelectionConfig(),
        ),
        throwsFlutterError,
      );
      rebuild(() => controller = second);
      await tester.pumpAndSettle();
      final other = TreemapChartCoordinator<String>(
        data: valid(),
        controller: first,
        layout: const TreemapLayoutConfig(),
        interaction: const TreemapInteractionConfig(),
        selection: TreemapSelectionConfig(),
      );
      other.dispose();
      await tester.pumpTreemapApp(const SizedBox());
      await tester.pumpAndSettle();
      expect(second.hiddenItems.value.isEmpty, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'all hidden invokes the non-severe builder only with allocated space',
    (tester) async {
      var calls = 0;
      final data = valid();
      for (final height in [0.0, 400.0]) {
        await tester.pumpTreemapApp(
          frame(
            TreemapChart<String>(
              data: data,
              tiles: CaptureTiles(),
              layout: TreemapLayoutConfig(
                nodeStrategy: CallbackNodes(
                  (context) => {
                    for (final item in context.items)
                      item.key: TreemapNodeDisposition.hide,
                  },
                ),
              ),
              nonSevereIssueBuilder: (_, issues) {
                calls++;
                expect(
                  issues.single.code,
                  TreemapValidationCode.allItemsHidden,
                );
                return const Text('hidden');
              },
            ),
            height: height,
          ),
        );
        await tester.pumpAndSettle();
        if (height == 0) expect(calls, 0);
      }
      expect(calls, greaterThan(0));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'severe data suppresses built-in chrome and gaps, preserving custom content',
    (tester) async {
      await tester.pumpTreemapApp(
        frame(
          TreemapChart<String>(
            data: invalid(),
            tiles: CaptureTiles(),
            sizing: const TreemapSizing.viewport(height: 200),
            surrounding: TreemapSurroundingGrid(
              rowGap: 12,
              top: TreemapBreadcrumbs(
                config: const TreemapBreadcrumbsConfig(
                  itemBuilder: testBreadcrumbItem,
                ),
              ),
              bottom: TreemapSurroundingContent.column(
                children: [
                  TreemapLegend(
                    scale: testTreemapColorScale,
                    config: const TreemapLegendConfig.discrete(
                      labelBuilder: testLegendLabel,
                      titleBuilder: testLegendTitle,
                    ),
                  ),
                  const TreemapSurroundingContent.widget(
                    child: SizedBox(height: 30, child: Text('Custom footer')),
                  ),
                ],
              ),
            ),
          ),
          height: null,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TreemapBreadcrumbsView<String>), findsNothing);
      expect(find.byType(TreemapLegendView<String>), findsNothing);
      expect(find.text('Custom footer'), findsOneWidget);
      expect(tester.getSize(find.byType(TreemapChart<String>)).height, 242);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'controlled selection clears once and rapid recovery cancels stale proposals',
    (tester) async {
      final controller = TreemapController<String>();
      addTearDown(controller.dispose);
      final proposals = <Set<TreemapKey<String>>>[];
      final selection = TreemapSelectionConfig<String>(
        selected: {const TreemapKey.source('large')},
      );
      final interaction = TreemapInteractionConfig<String>(
        onSelectionChanged: (keys, _) => proposals.add(keys),
      );
      final good = valid();
      final owner = TreemapChartCoordinator<String>(
        data: good,
        controller: controller,
        layout: const TreemapLayoutConfig(),
        interaction: interaction,
        selection: selection,
      );
      addTearDown(owner.dispose);
      owner.resolveTarget(const Size(500, 400));
      owner.displayFrame(1);
      await tester.pump();
      void configure(TreemapData<String> data) => owner.configure(
        data: data,
        controller: controller,
        layout: const TreemapLayoutConfig(),
        interaction: interaction,
        selection: selection,
      );
      configure(invalid());
      await tester.pump();
      expect(proposals, [isEmpty]);
      expect(owner.value.selectedEntries, isEmpty);
      proposals.clear();
      configure(good);
      owner.resolveTarget(const Size(500, 400));
      owner.displayFrame(1);
      configure(invalid());
      configure(good);
      owner.resolveTarget(const Size(500, 400));
      owner.displayFrame(1);
      await tester.pump();
      expect(proposals, isEmpty);
      expect(owner.value.data.hasSevereIssues, isFalse);
      expect(owner.value.selectedEntries, {const TreemapKey.source('large')});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('layout implementation failures remain errors', (tester) async {
    await tester.pumpTreemapApp(
      frame(
        TreemapChart<String>(
          data: valid(),
          tiles: CaptureTiles(),
          layout: TreemapLayoutConfig(
            nodeStrategy: CallbackNodes(
              (_) => throw StateError('custom failure'),
            ),
          ),
          severeIssueBuilder: (_, _) => const Text('must not catch'),
        ),
      ),
    );
    expect(tester.takeException(), isA<StateError>());
    expect(find.text('must not catch'), findsNothing);
  });
}
