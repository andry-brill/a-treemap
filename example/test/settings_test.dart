import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap_example/showcase/data.dart';
import 'package:any_treemap_example/showcase/location.dart';
import 'package:any_treemap_example/showcase/settings.dart';
import 'package:any_treemap_example/showcase/store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('animation defaults, links and session preferences are per demo', () {
    final store = ShowcaseStore();
    addTearDown(store.dispose);
    for (final demo in Demo.values) {
      expect(ShowcaseSettings(demo: demo).animate, isTrue);
      final off = ShowcaseSettings(demo: demo).withAnimation(false);
      final link = encodeLocation(off, Uri(path: '/'));
      expect(link.queryParameters['animate'], 'false');
      expect(decodeLocation(link).settings.animate, isFalse);
      store.restore(decodeLocation(link));
    }
    for (final demo in Demo.values) {
      store.update(store.settings.copyWith(demo: demo));
      expect(store.settings.animate, isFalse);
    }
    store.reset();
    expect(store.settings.animate, isTrue);
    expect(store.location.uri.queryParameters.containsKey('animate'), isFalse);
  });
  test(
    'production-like fixtures are deterministic and keep stable identities',
    () {
      final spending = TreemapNormalizer.normalize(spendingSource());
      expect(spending.root.children, hasLength(4));
      expect(
        spending.nodes.values.where((n) => spending.depths[n.key] == 2),
        hasLength(12),
      );
      expect(spending.nodes.values.where((n) => n.isLeaf), hasLength(24));
      expect(spending.totals['housing'], 1800);
      expect(spending.totals['spending'], 4020);
      final q1 = TreemapNormalizer.normalize(salesSource(0));
      final q2 = TreemapNormalizer.normalize(salesSource(1));
      expect(q1.nodes.keys, q2.nodes.keys);
      expect(q1.root.children, hasLength(4));
      expect(q1.nodes.values.where((n) => n.isLeaf), hasLength(24));
      expect(q1.totals['sales'], isNot(q2.totals['sales']));
      final storage = TreemapNormalizer.normalize(storageSource());
      final files = storage.nodes.values.where((n) => n.isLeaf).toList();
      expect(files, hasLength(120));
      expect(files.first.weight / files.last.weight, greaterThan(100000));
    },
  );
  for (final demo in Demo.values) {
    test(
      '${demo.name} checks validate real transformed copies and recover',
      () {
        final original = demoSource(demo);
        final before = TreemapNormalizer.normalize(original).totals;
        for (final check in DataCheck.values) {
          final data = TreemapNormalizer.prepare(
            applyDataCheck(original, check),
          );
          expect(
            data.hasSevereIssues,
            check == DataCheck.invalid || check == DataCheck.multipleIssues,
          );
          expect(data.issues.map((i) => i.code).toSet(), switch (check) {
            DataCheck.normal => <TreemapValidationCode>{},
            DataCheck.empty => {TreemapValidationCode.empty},
            DataCheck.allZero => {TreemapValidationCode.allZero},
            DataCheck.invalid => {TreemapValidationCode.invalidWeight},
            DataCheck.multipleIssues => {
              TreemapValidationCode.invalidWeight,
              TreemapValidationCode.emptyKey,
              TreemapValidationCode.duplicateKey,
            },
          });
          expect(TreemapNormalizer.normalize(original).totals, before);
        }
        expect(
          identical(applyDataCheck(original, DataCheck.normal), original),
          isTrue,
        );
      },
    );
  }
  test('appearance shares values; preferences persist; checks and reset clear interactions', () {
    final store = ShowcaseStore();
    addTearDown(store.dispose);
    final data = store.data;
    store.update(
      store.settings.copyWith(appearance: const Appearance(gap: 12)),
    );
    expect(store.resetGeneration, 0);
    expect(identical(data, store.data), isTrue);
    store.update(
      store.settings.copyWith(spending: const SpendingOptions(centered: true)),
    );
    store.update(store.settings.copyWith(demo: Demo.sales));
    expect(store.settings.appearance.gap, 12);
    final salesData = store.data;
    store.update(
      store.settings.copyWith(sales: const SalesOptions(banded: true)),
    );
    expect(identical(salesData, store.data), isTrue);
    final generation = store.resetGeneration;
    store.update(store.settings.copyWith(sales: const SalesOptions(period: 1)));
    expect(store.resetGeneration, generation);
    expect(identical(salesData, store.data), isFalse);
    store.update(store.settings.copyWith(checks: const Checks(narrow: true)));
    expect(store.resetGeneration, generation + 1);
    store.update(store.settings.copyWith(demo: Demo.spending));
    expect(store.settings.spending.centered, isTrue);
    expect(store.settings.checks.narrow, isTrue);
    store.reset();
    expect(store.settings.demo, Demo.spending);
    expect(store.settings.spending.centered, isFalse);
    expect(store.settings.appearance.gap, 8);
    expect(store.settings.checks.active, isFalse);
    expect(store.settings.sales.period, 0);
  });
  test(
    'compact links include active settings and preserve deployment path',
    () {
      final base = Uri.parse('https://example.org/treemap/');
      expect(
        encodeLocation(const ShowcaseSettings(), base).query,
        'demo=spending',
      );
      for (final demo in Demo.values) {
        final s = ShowcaseSettings(
          demo: demo,
          appearance: const Appearance(
            design: Design.cupertino,
            dark: true,
            padding: 20,
            gap: 4,
            radius: 16,
            labelPadding: 8,
            labelSize: 18,
            labels: false,
          ),
          checks: const Checks(
            data: DataCheck.multipleIssues,
            rtl: true,
            largeText: true,
            narrow: true,
            reducedMotion: true,
          ),
          spending: const SpendingOptions(
            levels: SpendingLevels.all,
            centered: true,
            selectionDetails: false,
            values: ValueDisplay.percentage,
          ),
          sales: const SalesOptions(
            period: 1,
            banded: true,
            depth: 1,
            animate: false,
            domain: GrowthDomain.visible,
          ),
          storage: const StorageOptions(
            algorithm: LayoutAlgorithm.strip,
            vertical: true,
            sort: SortOrder.ascending,
            smallItems: SmallItems.hide,
            minWidth: 80,
            minHeight: 64,
            sizing: ChartSizing.square,
            height: 600,
            separateHidden: true,
          ),
        );
        final uri = encodeLocation(s, base);
        final decoded = decodeLocation(uri);
        expect(decoded.notice, isNull);
        expect(decoded.uri, uri);
        expect(uri.path, '/treemap/');
        expect(
          uri.queryParameters.containsKey('algorithm'),
          demo == Demo.storage,
        );
        expect(uri.queryParameters.containsKey('period'), demo == Demo.sales);
      }
    },
  );
  test('malformed links default safely and legacy links retire with notice', () {
    for (final query in [
      'example=appearance-screenshot',
      'data=foo&layout.innerSpacing=12',
      'config=old',
    ]) {
      final result = decodeLocation(Uri.parse('/app/?$query'));
      expect(result.settings.demo, Demo.spending);
      expect(result.notice, contains('retired'));
      expect(result.uri.query, 'demo=spending');
    }
    final invalid = decodeLocation(
      Uri.parse(
        '/app/?demo=sales&depth=1.5&period=9&padding=NaN&dark=maybe&unknown=x',
      ),
    );
    expect(invalid.notice, isNotNull);
    expect(invalid.settings.sales.depth, 2);
    expect(invalid.settings.sales.period, 0);
    expect(invalid.settings.appearance.padding, 0);
    expect(invalid.settings.appearance.dark, isFalse);
    expect(invalid.uri.path, '/app/');
  });
  test(
    'route restore resets interaction and retains other session preferences',
    () {
      final store = ShowcaseStore();
      addTearDown(store.dispose);
      store.update(
        store.settings.copyWith(storage: const StorageOptions(minWidth: 80)),
      );
      final generation = store.resetGeneration;
      store.restore(decodeLocation(Uri.parse('/demo/?demo=sales&period=1')));
      expect(store.settings.storage.minWidth, 80);
      expect(store.settings.sales.period, 1);
      expect(store.resetGeneration, generation + 1);
      expect(store.historyIntent, HistoryIntent.replace);
    },
  );
}
