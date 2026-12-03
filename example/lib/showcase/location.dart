import 'settings.dart';

class ShowcaseLocation {
  const ShowcaseLocation(this.settings, this.base, {this.notice});
  final ShowcaseSettings settings;
  final Uri base;
  final String? notice;
  Uri get uri => encodeLocation(settings, base);
}

Uri encodeLocation(ShowcaseSettings s, Uri base) {
  final q = <String, String>{'demo': s.demo.name};
  void put(String key, Object value, Object defaultValue) {
    if (value != defaultValue) q[key] = value is Enum ? value.name : '$value';
  }

  final a = s.appearance, c = s.checks;
  put('design', a.design, Design.material);
  put('dark', a.dark, false);
  put('padding', a.padding, 0.0);
  put('gap', a.gap, 8.0);
  put('radius', a.radius, 12.0);
  put('labelPadding', a.labelPadding, 12.0);
  put('labelSize', a.labelSize, 14.0);
  put('labels', a.labels, true);
  put('check', c.data, DataCheck.normal);
  put('rtl', c.rtl, false);
  put('largeText', c.largeText, false);
  put('reducedMotion', c.reducedMotion, false);
  put('narrow', c.narrow, false);
  put('animate', s.animate, true);
  switch (s.demo) {
    case Demo.screenshot:
      break;
    case Demo.spending:
      put('levels', s.spending.levels, SpendingLevels.two);
      put('values', s.spending.values, ValueDisplay.both);
      put('centered', s.spending.centered, false);
      put('details', s.spending.selectionDetails, true);
    case Demo.sales:
      put('period', s.sales.period, 0);
      put('banded', s.sales.banded, false);
      put('domain', s.sales.domain, GrowthDomain.fixed);
      put('depth', s.sales.depth, 2);
    case Demo.storage:
      final o = s.storage;
      put('algorithm', o.algorithm, LayoutAlgorithm.squarified);
      put('sort', o.sort, SortOrder.descending);
      if (o.supportsAxis) put('vertical', o.vertical, false);
      put('smallItems', o.smallItems, SmallItems.aggregate);
      put('minWidth', o.minWidth, 48.0);
      put('minHeight', o.minHeight, 32.0);
      put('sizing', o.sizing, ChartSizing.allocated);
      put('height', o.height, 420.0);
      put('separateHidden', o.separateHidden, false);
  }
  return base.replace(queryParameters: q, fragment: '');
}

ShowcaseLocation decodeLocation(Uri uri) {
  final q = uri.queryParameters;
  final base = uri.replace(query: '', fragment: '');
  if (q.containsKey('example') ||
      q.containsKey('data') ||
      q.keys.any((k) => k.contains('.')) ||
      q.containsKey('preset') ||
      q.containsKey('config')) {
    return ShowcaseLocation(
      const ShowcaseSettings(),
      base,
      notice: 'The old feature presets have been retired. Explore Spending, Sales, Storage, and Screenshot below.',
    );
  }
  var invalid = false;
  final used = <String>{};
  String? read(String key) {
    used.add(key);
    return q[key];
  }

  T choice<T extends Enum>(String key, List<T> values, T fallback) {
    final raw = read(key);
    if (raw == null) return fallback;
    for (final value in values) {
      if (value.name == raw) return value;
    }
    invalid = true;
    return fallback;
  }

  bool flag(String key, bool fallback) {
    final raw = read(key);
    if (raw == null) return fallback;
    if (raw == 'true' || raw == 'false') return raw == 'true';
    invalid = true;
    return fallback;
  }

  double number(String key, double fallback, double min, double max) {
    final raw = read(key);
    if (raw == null) return fallback;
    final value = double.tryParse(raw);
    if (value != null && value.isFinite && value >= min && value <= max) {
      return value;
    }
    invalid = true;
    return fallback;
  }

  int integer(String key, int fallback, int min, int max) {
    final value = number(
      key,
      fallback.toDouble(),
      min.toDouble(),
      max.toDouble(),
    );
    if (value == value.roundToDouble()) return value.toInt();
    invalid = true;
    return fallback;
  }

  final demo = choice('demo', Demo.values, Demo.spending);
  final appearance = Appearance(
    design: choice('design', Design.values, Design.material),
    dark: flag('dark', false),
    padding: number('padding', 0, 0, 32),
    gap: number('gap', 8, 0, 16),
    radius: number('radius', 12, 0, 24),
    labelPadding: number('labelPadding', 12, 0, 24),
    labelSize: number('labelSize', 14, 10, 20),
    labels: flag('labels', true),
  );
  final checks = Checks(
    data: choice('check', DataCheck.values, DataCheck.normal),
    rtl: flag('rtl', false),
    largeText: flag('largeText', false),
    reducedMotion: flag('reducedMotion', false),
    narrow: flag('narrow', false),
  );
  var settings = ShowcaseSettings(
    demo: demo,
    appearance: appearance,
    checks: checks,
  );
  switch (demo) {
    case Demo.screenshot:
      break;
    case Demo.spending:
      settings = settings.copyWith(
        spending: SpendingOptions(
          levels: choice('levels', SpendingLevels.values, SpendingLevels.two),
          values: choice('values', ValueDisplay.values, ValueDisplay.both),
          centered: flag('centered', false),
          selectionDetails: flag('details', true),
        ),
      );
    case Demo.sales:
      settings = settings.copyWith(
        sales: SalesOptions(
          period: integer('period', 0, 0, 1),
          banded: flag('banded', false),
          domain: choice('domain', GrowthDomain.values, GrowthDomain.fixed),
          depth: integer('depth', 2, 1, 2),
        ),
      );
    case Demo.storage:
      settings = settings.copyWith(
        storage: StorageOptions(
          algorithm: choice(
            'algorithm',
            LayoutAlgorithm.values,
            LayoutAlgorithm.squarified,
          ),
          sort: choice('sort', SortOrder.values, SortOrder.descending),
          vertical: flag('vertical', false),
          smallItems: choice(
            'smallItems',
            SmallItems.values,
            SmallItems.aggregate,
          ),
          minWidth: number('minWidth', 48, 0, 120),
          minHeight: number('minHeight', 32, 0, 80),
          sizing: choice('sizing', ChartSizing.values, ChartSizing.allocated),
          height: number('height', 420, 240, 720),
          separateHidden: flag('separateHidden', false),
        ),
      );
  }
  settings = settings.withAnimation(flag('animate', true));
  invalid |= q.keys.any((key) => !used.contains(key));
  return ShowcaseLocation(
    settings,
    base,
    notice: invalid
        ? 'Some link settings were not recognized. Safe defaults have been applied.'
        : null,
  );
}
