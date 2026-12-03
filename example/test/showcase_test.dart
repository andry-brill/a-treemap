import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap_example/main.dart';
import 'package:any_treemap_example/showcase/controls.dart';
import 'package:any_treemap_example/showcase/demo_card.dart';
import 'package:any_treemap_example/showcase/page.dart';
import 'package:any_treemap_example/showcase/router.dart';
import 'package:any_treemap_example/showcase/sales.dart';
import 'package:any_treemap_example/showcase/settings.dart';
import 'package:any_treemap_example/showcase/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/showcase.dart';

class BrowserRoutes extends RouteInformationProvider with ChangeNotifier {
  BrowserRoutes(Uri uri) : _value = RouteInformation(uri: uri);
  RouteInformation _value;
  @override
  RouteInformation get value => _value;
  @override
  void routerReportsNewRouteInformation(
    RouteInformation info, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    _value = info;
  }

  void go(Uri uri) {
    _value = RouteInformation(uri: uri);
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadShowcaseFont);
  Future<void> app(
    WidgetTester tester,
    ShowcaseStore store, {
    double width = 1200,
    BrowserRoutes? routes,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TreemapExampleApp(store: store, routeProvider: routes),
    );
    await tester.pumpAndSettle();
  }

  for (final demo in Demo.values) {
    testWidgets('${demo.name} animation toggles without resetting navigation', (
      tester,
    ) async {
      final store = ShowcaseStore()..update(ShowcaseSettings(demo: demo));
      addTearDown(store.dispose);
      await app(tester, store);
      final controller = chartOf(tester).controller!;
      expect(chartOf(tester).transition, TreemapTransitions.standard);
      final key = switch (demo) {
        Demo.spending => 'spending-home',
        Demo.sales => 'region-0',
        Demo.storage => 'folder-0',
        Demo.screenshot => 'screenshot-blue',
      };
      controller.zoomTo(key);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Animation'));
      await tester.tap(find.text('Animation'));
      await tester.pumpAndSettle();
      expect(chartOf(tester).transition, isNull);
      expect(chartOf(tester).controller, same(controller));
      expect(controller.focusKey?.sourceKey, key);
      expect(store.location.uri.queryParameters['animate'], 'false');
      await tester.tap(find.text('Animation'));
      await tester.pumpAndSettle();
      expect(chartOf(tester).transition, TreemapTransitions.standard);
      expect(controller.focusKey?.sourceKey, key);
      expect(tester.takeException(), isNull);
    });
  }
  for (final design in Design.values) {
    for (final width in [800.0, 320.0]) {
      testWidgets('Screenshot Other reveals members at $width with $design', (
        tester,
      ) async {
        for (final animate in [false, true]) {
          await pumpDemo(
            tester,
            ShowcaseSettings(
              demo: Demo.screenshot,
              appearance: Appearance(design: design),
              screenshot: ScreenshotOptions(animate: animate),
            ),
            width: width,
            cardKey: ValueKey('$design-$width-$animate'),
          );
          final controller = chartOf(tester).controller!;
          controller.zoomTo('screenshot-blue');
          await tester.pumpAndSettle();
          final tilePainter = tilesOf(tester);
          final aggregate = tilePainter.snapshot.visibleNodes.singleWhere(
            (node) => node.isAggregate,
          );
          final paint = find.byWidgetPredicate(
            (widget) =>
                widget is CustomPaint && identical(widget.painter, tilePainter),
          );
          await tester.tapAt(
            tester.getTopLeft(paint) +
                Offset(
                  aggregate.bounds.left + aggregate.bounds.width / 2,
                  aggregate.bounds.top + aggregate.bounds.height / 2,
                ),
          );
          await tester.pumpAndSettle();
          expect(controller.focusKey?.isAggregate, isTrue);
          expect(
            tilesOf(tester).snapshot.visibleNodes
                .map((node) => node.key.sourceKey)
                .toSet(),
            aggregate.aggregateMembers.map((node) => node.key).toSet(),
          );
          expect(controller.hiddenItems.value.items, isEmpty);
          await tester.tap(find.text('Blue').first);
          await tester.pumpAndSettle();
          expect(controller.focusKey?.sourceKey, 'screenshot-blue');
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
  testWidgets('expanded groups have distinct fills even with labels disabled', (
    tester,
  ) async {
    for (final demo in Demo.values) {
      for (final dark in [false, true]) {
        for (final labels in [false, true]) {
          await pumpDemo(
            tester,
            ShowcaseSettings(
              demo: demo,
              appearance: Appearance(dark: dark, labels: labels),
              spending: const SpendingOptions(levels: SpendingLevels.all),
            ),
            cardKey: ValueKey('$demo-$dark-$labels'),
          );
          final painter = tilesOf(tester);
          var comparisons = 0;
          for (final node in painter.snapshot.visibleNodes) {
            final parent = painter.appearances[node.parentKey];
            if (parent == null) continue;
            comparisons++;
            expect(
              painter.appearances[node.key]!.color,
              isNot(parent.color),
              reason: '${node.key} must be distinct from ${node.parentKey}',
            );
          }
          expect(comparisons, greaterThan(0));
          expect(tester.takeException(), isNull);
        }
      }
    }
  });
  testWidgets(
    'Screenshot preserves opacity, readable aggregates and navigation',
    (tester) async {
      await pumpDemo(tester, const ShowcaseSettings(demo: Demo.screenshot));
      final chart = chartOf(tester);
      expect(chart.controller!.focusKey?.sourceKey, 'screenshot-level-2');
      expect(chart.layout.outerPadding, TreemapInsets.zero);
      final painter = tilesOf(tester);
      final aggregates = painter.snapshot.visibleNodes.where(
        (n) => n.isAggregate,
      );
      expect(aggregates, hasLength(2));
      for (final node in aggregates) {
        expect(painter.appearances[node.key]!.opacity, closeTo(.2, .001));
        expect(node.bounds.width, greaterThanOrEqualTo(108));
        expect(node.bounds.height, greaterThanOrEqualTo(48));
        expect(node.aggregateMembers.length, greaterThan(1));
      }
      for (final group in ['blue', 'pink']) {
        final first =
            painter.appearances[TreemapKey.source('screenshot-$group-item-0')]!;
        final second =
            painter.appearances[TreemapKey.source('screenshot-$group-item-1')]!;
        expect(first.opacity, 1);
        expect(second.opacity, 1);
        expect(first.color!.a, 1);
        expect(second.color!.a, lessThan(first.color!.a));
      }
      expect(find.text('100%'), findsNWidgets(2));
      expect(find.text('20%'), findsNWidgets(2));
      expect(find.byType(FittedBox), findsNothing);
      await tester.tap(find.text('Level 1'));
      await tester.pumpAndSettle();
      expect(chart.controller!.focusKey?.sourceKey, 'screenshot-root');
      chart.controller!.zoomTo('screenshot-blue');
      await tester.pumpAndSettle();
      expect(find.text('Level 1'), findsOneWidget);
      expect(find.text('Level 2'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await pumpDemo(
        tester,
        const ShowcaseSettings(demo: Demo.screenshot),
        width: 320,
        cardKey: const ValueKey('screenshot-narrow'),
      );
      final narrow = tilesOf(tester);
      for (final group in ['blue', 'pink']) {
        expect(
          narrow.snapshot.visibleNodes
              .where((node) => node.parentKey?.sourceKey == 'screenshot-$group')
              .length,
          greaterThan(1),
        );
      }
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Spending supports one, two and all levels without rebuilding data',
    (tester) async {
      final store = ShowcaseStore();
      addTearDown(store.dispose);
      await app(tester, store);
      final data = store.data;
      final controller = chartOf(tester).controller!;
      for (final level in SpendingLevels.values) {
        store.update(
          store.settings.copyWith(
            spending: store.settings.spending.copyWith(levels: level),
          ),
        );
        await tester.pumpAndSettle();
        final painter = tilesOf(tester);
        expect(
          painter.snapshot.visibleNodes,
          hasLength(switch (level) {
            SpendingLevels.one => 4,
            SpendingLevels.two => 16,
            SpendingLevels.all => greaterThan(16),
          }),
        );
        expect(store.data, same(data));
        expect(chartOf(tester).controller, same(controller));
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'Spending taps drill down and breadcrumbs return to the overview',
    (tester) async {
      await pumpDemo(
        tester,
        const ShowcaseSettings(
          spending: SpendingOptions(levels: SpendingLevels.one),
        ),
      );
      final controller = chartOf(tester).controller!;
      await tester.tap(find.text('Home'));
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('spending-home'));
      expect(tilesOf(tester).snapshot.visibleNodes, hasLength(3));
      await tester.tap(find.text('Housing'));
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('housing'));
      expect(find.text('Rent'), findsOneWidget);
      await tester.tap(find.text('Rent'));
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('housing'));
      expect(controller.selectedKeys, contains('housing-0'));
      expect(find.textContaining('Rent  ·'), findsOneWidget);
      await tester.tap(find.text('All spending'));
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('spending'));
      expect(tilesOf(tester).snapshot.visibleNodes, hasLength(4));
      expect(tester.takeException(), isNull);
    },
  );
  for (final demo in Demo.values) {
    for (final check in DataCheck.values) {
      testWidgets('${demo.name} ${check.name} at 320 RTL 150% reduced motion', (
        tester,
      ) async {
        await pumpDemo(
          tester,
          ShowcaseSettings(
            demo: demo,
            checks: Checks(
              data: check,
              rtl: true,
              largeText: true,
              reducedMotion: true,
            ),
          ),
          width: 320,
        );
        expect(tester.takeException(), isNull);
        expect(
          chartOf(tester).data.hasSevereIssues,
          check == DataCheck.invalid || check == DataCheck.multipleIssues,
        );
        if (check == DataCheck.empty) {
          expect(find.text('No data to display'), findsOneWidget);
        }
        if (check == DataCheck.allZero) {
          expect(find.text('All values are zero'), findsOneWidget);
        }
        if (check == DataCheck.invalid || check == DataCheck.multipleIssues) {
          expect(find.text('We couldn’t display this data'), findsOneWidget);
        }
      });
    }
  }
  for (final algorithm in LayoutAlgorithm.values) {
    testWidgets('Storage ${algorithm.name} both axes produce valid geometry', (
      tester,
    ) async {
      for (final vertical in [false, true]) {
        await pumpDemo(
          tester,
          ShowcaseSettings(
            demo: Demo.storage,
            storage: StorageOptions(algorithm: algorithm, vertical: vertical),
          ),
          cardKey: ValueKey(vertical),
        );
        final snapshot = tilesOf(tester).snapshot;
        expect(snapshot.visibleNodes, isNotEmpty);
        expect(
          snapshot.visibleNodes.every(
            (n) =>
                n.bounds.width.isFinite &&
                n.bounds.height.isFinite &&
                n.bounds.width >= 0 &&
                n.bounds.height >= 0,
          ),
          isTrue,
        );
        expect(tester.takeException(), isNull);
      }
    });
  }
  testWidgets('Storage sizing and hidden files use unified surroundings', (
    tester,
  ) async {
    for (final sizing in ChartSizing.values) {
      for (final separate in [false, true]) {
        await pumpDemo(
          tester,
          ShowcaseSettings(
            demo: Demo.storage,
            storage: StorageOptions(
              sizing: sizing,
              smallItems: SmallItems.hide,
              separateHidden: separate,
            ),
          ),
          width: 600,
          cardKey: ValueKey('$sizing-$separate'),
        );
        final snapshot = tilesOf(tester).snapshot;
        expect(chartOf(tester).controller!.hiddenItems.value.items, isNotEmpty);
        expect(snapshot.viewport.height, switch (sizing) {
          ChartSizing.square => 552,
          ChartSizing.fixedHeight => 420,
          ChartSizing.allocated => lessThan(420),
        });
        expect(
          find.textContaining('files below the minimum tile size'),
          findsOneWidget,
        );
        expect(
          find.byType(TreemapHiddenItems<String>),
          separate ? findsOneWidget : findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
  testWidgets('Storage changes sizing without remounting its controller', (
    tester,
  ) async {
    final store = ShowcaseStore()
      ..update(const ShowcaseSettings(demo: Demo.storage));
    addTearDown(store.dispose);
    await app(tester, store);
    final controller = chartOf(tester).controller!;
    controller.zoomTo('folder-0');
    await tester.pumpAndSettle();
    for (final sizing in ChartSizing.values) {
      store.update(
        store.settings.copyWith(
          storage: store.settings.storage.copyWith(
            sizing: sizing,
            separateHidden: sizing != ChartSizing.allocated,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(chartOf(tester).controller, same(controller));
      expect(controller.focusKey, const TreemapKey.source('folder-0'));
      expect(tester.takeException(), isNull);
    }
  });
  testWidgets('Storage show, hide and aggregate are distinct', (tester) async {
    final counts = <SmallItems, int>{};
    for (final handling in SmallItems.values) {
      await pumpDemo(
        tester,
        ShowcaseSettings(
          demo: Demo.storage,
          storage: StorageOptions(smallItems: handling),
        ),
        cardKey: ValueKey(handling),
      );
      final snapshot = tilesOf(tester).snapshot;
      counts[handling] = snapshot.visibleNodes.length;
      if (handling == SmallItems.aggregate) {
        expect(snapshot.visibleNodes.any((n) => n.isAggregate), isTrue);
      }
      if (handling == SmallItems.hide) expect(snapshot.hiddenItems, isNotEmpty);
      if (handling == SmallItems.show) expect(snapshot.hiddenItems, isEmpty);
    }
    expect(
      counts[SmallItems.show]!,
      greaterThan(counts[SmallItems.aggregate]!),
    );
  });
  testWidgets(
    'Storage shows allItemsHidden and recovers when space increases',
    (tester) async {
      const settings = ShowcaseSettings(
        demo: Demo.storage,
        storage: StorageOptions(
          algorithm: LayoutAlgorithm.dice,
          smallItems: SmallItems.hide,
          minWidth: 120,
          minHeight: 80,
        ),
      );
      await pumpDemo(tester, settings, width: 320);
      expect(find.text('allItemsHidden'), findsOneWidget);
      expect(find.text('All values are zero'), findsNothing);
      final controller = chartOf(tester).controller!;
      expect(controller.hiddenItems.value.items, isNotEmpty);
      expect(chartOf(tester).data.issues, isEmpty);
      await pumpDemo(tester, settings, width: 1000);
      expect(find.text('allItemsHidden'), findsNothing);
      expect(tilesOf(tester).snapshot.visibleNodes, isNotEmpty);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'Sales navigation survives quarter updates and legends use active domains',
    (tester) async {
      final store = ShowcaseStore()
        ..update(const ShowcaseSettings(demo: Demo.sales));
      addTearDown(store.dispose);
      await app(tester, store);
      final controller = chartOf(tester).controller!;
      controller.zoomTo('region-1');
      await tester.pumpAndSettle();
      store.update(
        store.settings.copyWith(sales: const SalesOptions(period: 1)),
      );
      await tester.pumpAndSettle();
      expect(chartOf(tester).controller, same(controller));
      expect(controller.focusKey, const TreemapKey.source('region-1'));
      for (final banded in [false, true]) {
        store.update(
          store.settings.copyWith(
            sales: SalesOptions(
              period: 1,
              banded: banded,
              domain: GrowthDomain.visible,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(TreemapLegendView<String>), findsOneWidget);
        final scale = salesScale(store.data, controller, store.settings.sales);
        expect(scale.isContinuous, !banded);
        if (banded) expect(scale.legendEntries, hasLength(5));
      }
      await tester.tap(find.text('All regions'));
      await tester.pumpAndSettle();
      expect(controller.focusKey, const TreemapKey.source('sales'));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'appearance preserves selection; switches/checks/reset manage interaction',
    (tester) async {
      final store = ShowcaseStore();
      addTearDown(store.dispose);
      await app(tester, store);
      final controller = chartOf(tester).controller!;
      controller.select('housing');
      await tester.pumpAndSettle();
      expect(find.textContaining('Housing  ·'), findsOneWidget);
      store.update(
        store.settings.copyWith(
          appearance: const Appearance(design: Design.cupertino, gap: 12),
        ),
      );
      await tester.pumpAndSettle();
      expect(chartOf(tester).controller, same(controller));
      expect(controller.selectedKeys, contains('housing'));
      store.update(
        store.settings.copyWith(checks: const Checks(data: DataCheck.invalid)),
      );
      await tester.pumpAndSettle();
      expect(chartOf(tester).controller!.selectedKeys, isEmpty);
      store.update(store.settings.copyWith(checks: const Checks()));
      await tester.pumpAndSettle();
      expect(chartOf(tester).data.issues, isEmpty);
      expect(
        chartOf(tester).controller!.focusKey,
        const TreemapKey.source('spending'),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, 'Storage'));
      await tester.pumpAndSettle();
      expect(store.settings.appearance.gap, 12);
      await tester.tap(find.text('Reset all'));
      await tester.pumpAndSettle();
      expect(store.settings.demo, Demo.storage);
      expect(store.settings.appearance.gap, 8);
      expect(tester.takeException(), isNull);
    },
  );
  for (final width in [320.0, 768.0, 1200.0]) {
    testWidgets(
      'app shell at $width is chart-first with four persistent tabs',
      (tester) async {
        final store = ShowcaseStore();
        addTearDown(store.dispose);
        await app(tester, store, width: width);
        expect(find.byType(ChoiceChip), findsNWidgets(4));
        final chart = tester.getRect(find.byType(DemoCard));
        if (width >= 1000) {
          expect(
            tester.getRect(find.byType(DemoControls)).left,
            greaterThan(chart.right),
          );
        } else {
          expect(find.text('Customize this demo'), findsOneWidget);
          expect(find.byType(DemoControls), findsNothing);
          await tester.ensureVisible(find.text('Customize this demo'));
          await tester.tap(find.text('Customize this demo'));
          await tester.pumpAndSettle();
          expect(find.byType(DemoControls), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('source viewer loads actual bundled files', (tester) async {
    final store = ShowcaseStore();
    addTearDown(store.dispose);
    await app(tester, store);
    await tester.tap(find.text('View code'));
    await tester.pumpAndSettle();
    expect(find.byType(SourceDialog), findsOneWidget);
    // Asset loads complete outside the fake test clock.
    await tester.runAsync(() async {
      await rootBundle.loadString('lib/showcase/spending.dart');
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('Widget spendingChart'), findsOneWidget);
    await tester.tap(find.byTooltip('Close source'));
    await tester.pumpAndSettle();
    expect(find.byType(SourceDialog), findsNothing);
  });
  testWidgets('Copy link includes active options and deployment path', (
    tester,
  ) async {
    final routes = BrowserRoutes(
      Uri.parse('/nested/?demo=storage&smallItems=hide'),
    );
    final store = ShowcaseStore();
    addTearDown(routes.dispose);
    addTearDown(store.dispose);
    String? copied;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = call.arguments['text'] as String;
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await app(tester, store, routes: routes);
    await tester.tap(find.text('Copy link'));
    await tester.pumpAndSettle();
    expect(Uri.parse(copied!).path, '/nested/');
    expect(Uri.parse(copied!).queryParameters, {
      'demo': 'storage',
      'smallItems': 'hide',
    });
    expect(find.text('Link copied'), findsOneWidget);
  });
  testWidgets('browser back/forward restores routes and resets interaction', (
    tester,
  ) async {
    final routes = BrowserRoutes(Uri.parse('/nested/?demo=sales&period=1'));
    final store = ShowcaseStore();
    addTearDown(routes.dispose);
    addTearDown(store.dispose);
    await app(tester, store, routes: routes);
    expect(store.settings.demo, Demo.sales);
    chartOf(tester).controller!.zoomTo('region-0');
    await tester.pumpAndSettle();
    routes.go(Uri.parse('/nested/?demo=spending&gap=12'));
    await tester.pumpAndSettle();
    expect(store.settings.demo, Demo.spending);
    expect(store.settings.appearance.gap, 12);
    routes.go(Uri.parse('/nested/?demo=sales&period=1'));
    await tester.pumpAndSettle();
    expect(
      chartOf(tester).controller!.focusKey,
      const TreemapKey.source('sales'),
    );
    expect(store.location.uri.path, '/nested/');
  });
  testWidgets('slider commits one completed value and history push', (
    tester,
  ) async {
    var commits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 300,
              child: NumberControl(
                label: 'Gap',
                value: 8,
                max: 16,
                onChanged: (_) => commits++,
              ),
            ),
          ),
        ),
      ),
    );
    final slider = find.byType(Slider);
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(commits, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(commits, 1);
  });
  testWidgets('keyboard navigation and category semantics are available', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await pumpDemo(tester, const ShowcaseSettings());
      expect(find.bySemanticsLabel(RegExp('Housing')), findsWidgets);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(chartOf(tester).controller!.selectedKeys, isNotEmpty);
      expect(tester.takeException(), isNull);
    } finally {
      semantics.dispose();
    }
  });
  test(
    'route provider pushes completed edits and replaces canonicalization',
    () async {
      final messages = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.navigation, (call) async {
            messages.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.navigation, null),
      );
      final store = ShowcaseStore();
      addTearDown(store.dispose);
      final provider = ShowcaseRouteProvider(
        store: store,
        initialRouteInformation: RouteInformation(uri: Uri(path: '/')),
      );
      addTearDown(provider.dispose);
      store.update(const ShowcaseSettings(demo: Demo.sales));
      provider.routerReportsNewRouteInformation(
        RouteInformation(uri: store.location.uri),
      );
      await Future<void>.delayed(Duration.zero);
      expect(messages.last.arguments['replace'], isFalse);
      provider.routerReportsNewRouteInformation(
        RouteInformation(uri: Uri.parse('/?demo=sales&period=1')),
      );
      await Future<void>.delayed(Duration.zero);
      expect(messages.last.arguments['replace'], isTrue);
    },
  );
}
