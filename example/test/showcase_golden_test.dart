import 'package:any_treemap_example/showcase/settings.dart';
import 'package:any_treemap_example/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/showcase.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadShowcaseFont);
  for (final width in [1200.0, 390.0]) {
    testWidgets('complete app screenshot at $width', (tester) async {
      await tester.binding.setSurfaceSize(Size(width, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('app-golden'),
          child: TreemapExampleApp(initialUri: Uri.parse('/?demo=spending')),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byKey(const ValueKey('app-golden')),
        matchesGoldenFile('goldens/app-${width.toInt()}.png'),
      );
    });
  }
  Future<void> golden(WidgetTester tester, String name) async {
    expect(tester.takeException(), isNull);
    await expectLater(
      find.byKey(const ValueKey('golden')),
      matchesGoldenFile('goldens/$name.png'),
    );
  }

  for (final demo in Demo.values) {
    for (final design in Design.values) {
      testWidgets('${demo.name} ${design.name} screenshot', (tester) async {
        await pumpDemo(
          tester,
          ShowcaseSettings(
            demo: demo,
            appearance: Appearance(design: design),
          ),
        );
        await golden(tester, '${demo.name}-${design.name}');
      });
      testWidgets('${demo.name} ${design.name} narrow', (tester) async {
        await pumpDemo(
          tester,
          ShowcaseSettings(
            demo: demo,
            appearance: Appearance(design: design),
          ),
          width: 320,
        );
        await golden(tester, '${demo.name}-${design.name}-narrow');
      });
    }
    testWidgets('${demo.name} dark', (tester) async {
      await pumpDemo(
        tester,
        ShowcaseSettings(demo: demo, appearance: const Appearance(dark: true)),
      );
      await golden(tester, '${demo.name}-dark');
    });
  }
  for (final check in [
    DataCheck.empty,
    DataCheck.allZero,
    DataCheck.multipleIssues,
  ]) {
    testWidgets('issue ${check.name} readable at narrow RTL 150%', (
      tester,
    ) async {
      await pumpDemo(
        tester,
        ShowcaseSettings(
          checks: Checks(data: check, rtl: true, largeText: true),
        ),
        width: 320,
      );
      await golden(tester, 'check-${check.name}');
    });
  }
  testWidgets('original screenshot framing', (tester) async {
    await pumpDemo(
      tester,
      const ShowcaseSettings(
        demo: Demo.screenshot,
        appearance: Appearance(gap: 16, radius: 16, labelPadding: 16),
      ),
      width: 672,
    );
    await golden(tester, 'screenshot-original');
  });
  for (final design in Design.values) {
    testWidgets('Screenshot Other ${design.name}', (tester) async {
      await pumpDemo(
        tester,
        ShowcaseSettings(
          demo: Demo.screenshot,
          appearance: Appearance(design: design),
        ),
      );
      final controller = chartOf(tester).controller!;
      controller.zoomTo('screenshot-blue');
      await tester.pumpAndSettle();
      final aggregate = tilesOf(tester).snapshot.visibleNodes
          .singleWhere((node) => node.isAggregate);
      controller.revealAggregate(
        aggregate.key,
        memberKeys: aggregate.aggregateMembers.map((node) => node.key),
      );
      await tester.pumpAndSettle();
      await golden(tester, 'screenshot-other-${design.name}');
    });
  }
  testWidgets('selection details', (tester) async {
    await pumpDemo(tester, const ShowcaseSettings());
    chartOf(tester).controller!.select('groceries');
    await tester.pumpAndSettle();
    await golden(tester, 'spending-selected');
  });
  for (final levels in [SpendingLevels.one, SpendingLevels.all]) {
    testWidgets('Spending ${levels.name} levels', (tester) async {
      await pumpDemo(
        tester,
        ShowcaseSettings(spending: SpendingOptions(levels: levels)),
      );
      await golden(tester, 'spending-levels-${levels.name}');
    });
  }
  testWidgets('Spending drilled into expenses', (tester) async {
    await pumpDemo(tester, const ShowcaseSettings());
    chartOf(tester).controller!.zoomTo('housing');
    await tester.pumpAndSettle();
    await golden(tester, 'spending-navigation');
  });
  testWidgets('sales navigation and banded growth', (tester) async {
    await pumpDemo(
      tester,
      const ShowcaseSettings(
        demo: Demo.sales,
        sales: SalesOptions(banded: true, domain: GrowthDomain.visible),
      ),
    );
    chartOf(tester).controller!.zoomTo('region-1');
    await tester.pumpAndSettle();
    await golden(tester, 'sales-navigation');
  });
  testWidgets('hidden files wrap outside a fixed plot', (tester) async {
    await pumpDemo(
      tester,
      const ShowcaseSettings(
        demo: Demo.storage,
        storage: StorageOptions(
          smallItems: SmallItems.hide,
          sizing: ChartSizing.fixedHeight,
          separateHidden: true,
        ),
      ),
      width: 600,
    );
    await golden(tester, 'storage-hidden');
  });
  testWidgets('all-hidden message with breadcrumbs and hidden items', (
    tester,
  ) async {
    await pumpDemo(
      tester,
      const ShowcaseSettings(
        demo: Demo.storage,
        storage: StorageOptions(
          algorithm: LayoutAlgorithm.dice,
          smallItems: SmallItems.hide,
          minWidth: 120,
          minHeight: 80,
        ),
      ),
      width: 320,
    );
    expect(find.text('allItemsHidden'), findsOneWidget);
    await golden(tester, 'storage-all-hidden');
  });
}
