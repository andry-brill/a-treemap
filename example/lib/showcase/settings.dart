import 'package:flutter/foundation.dart';

enum Demo { spending, sales, storage, screenshot }

enum Design { material, cupertino }

enum DataCheck { normal, empty, allZero, invalid, multipleIssues }

enum ValueDisplay { amount, percentage, both }

enum SpendingLevels { one, two, all }

enum GrowthDomain { fixed, global, visible }

enum LayoutAlgorithm {
  squarified,
  resquarified,
  slice,
  dice,
  alternating,
  strip,
  binaryWeight,
  binaryCount,
}

enum SortOrder { descending, ascending, source }

enum SmallItems { aggregate, hide, show }

enum ChartSizing { allocated, square, fixedHeight }

@immutable
class Appearance {
  const Appearance({
    this.design = Design.material,
    this.dark = false,
    this.padding = 0,
    this.gap = 8,
    this.radius = 12,
    this.labelPadding = 12,
    this.labelSize = 14,
    this.labels = true,
  });
  final Design design;
  final bool dark, labels;
  final double padding, gap, radius, labelPadding, labelSize;
  Appearance copyWith({
    Design? design,
    bool? dark,
    double? padding,
    double? gap,
    double? radius,
    double? labelPadding,
    double? labelSize,
    bool? labels,
  }) => Appearance(
    design: design ?? this.design,
    dark: dark ?? this.dark,
    padding: padding ?? this.padding,
    gap: gap ?? this.gap,
    radius: radius ?? this.radius,
    labelPadding: labelPadding ?? this.labelPadding,
    labelSize: labelSize ?? this.labelSize,
    labels: labels ?? this.labels,
  );
}

@immutable
class Checks {
  const Checks({
    this.data = DataCheck.normal,
    this.rtl = false,
    this.largeText = false,
    this.reducedMotion = false,
    this.narrow = false,
  });
  final DataCheck data;
  final bool rtl, largeText, reducedMotion, narrow;
  bool get active =>
      data != DataCheck.normal || rtl || largeText || reducedMotion || narrow;
  Checks copyWith({
    DataCheck? data,
    bool? rtl,
    bool? largeText,
    bool? reducedMotion,
    bool? narrow,
  }) => Checks(
    data: data ?? this.data,
    rtl: rtl ?? this.rtl,
    largeText: largeText ?? this.largeText,
    reducedMotion: reducedMotion ?? this.reducedMotion,
    narrow: narrow ?? this.narrow,
  );
}

@immutable
class SpendingOptions {
  const SpendingOptions({
    this.levels = SpendingLevels.two,
    this.values = ValueDisplay.both,
    this.centered = false,
    this.selectionDetails = true,
    this.animate = true,
  });
  final SpendingLevels levels;
  int get visibleDepth => levels.index + 1;
  final ValueDisplay values;
  final bool centered, selectionDetails, animate;
  SpendingOptions copyWith({
    SpendingLevels? levels,
    ValueDisplay? values,
    bool? centered,
    bool? selectionDetails,
    bool? animate,
  }) => SpendingOptions(
    levels: levels ?? this.levels,
    values: values ?? this.values,
    centered: centered ?? this.centered,
    selectionDetails: selectionDetails ?? this.selectionDetails,
    animate: animate ?? this.animate,
  );
}

@immutable
class SalesOptions {
  const SalesOptions({
    this.period = 0,
    this.banded = false,
    this.domain = GrowthDomain.fixed,
    this.depth = 2,
    this.animate = true,
  });
  final int period, depth;
  final bool banded, animate;
  final GrowthDomain domain;
  SalesOptions copyWith({
    int? period,
    bool? banded,
    GrowthDomain? domain,
    int? depth,
    bool? animate,
  }) => SalesOptions(
    period: period ?? this.period,
    banded: banded ?? this.banded,
    domain: domain ?? this.domain,
    depth: depth ?? this.depth,
    animate: animate ?? this.animate,
  );
}

@immutable
class StorageOptions {
  const StorageOptions({
    this.algorithm = LayoutAlgorithm.squarified,
    this.sort = SortOrder.descending,
    this.vertical = false,
    this.smallItems = SmallItems.aggregate,
    this.minWidth = 48,
    this.minHeight = 32,
    this.sizing = ChartSizing.allocated,
    this.height = 420,
    this.separateHidden = false,
    this.animate = true,
  });
  final LayoutAlgorithm algorithm;
  final SortOrder sort;
  final bool vertical, separateHidden, animate;
  final SmallItems smallItems;
  final double minWidth, minHeight, height;
  final ChartSizing sizing;
  bool get supportsAxis => switch (algorithm) {
    LayoutAlgorithm.alternating ||
    LayoutAlgorithm.strip ||
    LayoutAlgorithm.binaryWeight ||
    LayoutAlgorithm.binaryCount => true,
    _ => false,
  };
  StorageOptions copyWith({
    LayoutAlgorithm? algorithm,
    SortOrder? sort,
    bool? vertical,
    SmallItems? smallItems,
    double? minWidth,
    double? minHeight,
    ChartSizing? sizing,
    double? height,
    bool? separateHidden,
    bool? animate,
  }) => StorageOptions(
    algorithm: algorithm ?? this.algorithm,
    sort: sort ?? this.sort,
    vertical: vertical ?? this.vertical,
    smallItems: smallItems ?? this.smallItems,
    minWidth: minWidth ?? this.minWidth,
    minHeight: minHeight ?? this.minHeight,
    sizing: sizing ?? this.sizing,
    height: height ?? this.height,
    separateHidden: separateHidden ?? this.separateHidden,
    animate: animate ?? this.animate,
  );
}

@immutable
class ScreenshotOptions {
  const ScreenshotOptions({this.animate = true});
  final bool animate;
  ScreenshotOptions copyWith({bool? animate}) =>
      ScreenshotOptions(animate: animate ?? this.animate);
}

@immutable
class ShowcaseSettings {
  const ShowcaseSettings({
    this.demo = Demo.spending,
    this.appearance = const Appearance(),
    this.checks = const Checks(),
    this.spending = const SpendingOptions(),
    this.sales = const SalesOptions(),
    this.storage = const StorageOptions(),
    this.screenshot = const ScreenshotOptions(),
  });
  final Demo demo;
  final Appearance appearance;
  final Checks checks;
  final SpendingOptions spending;
  final SalesOptions sales;
  final StorageOptions storage;
  final ScreenshotOptions screenshot;
  bool get animate => switch (demo) {
    Demo.spending => spending.animate,
    Demo.sales => sales.animate,
    Demo.storage => storage.animate,
    Demo.screenshot => screenshot.animate,
  };
  ShowcaseSettings withAnimation(bool value) => switch (demo) {
    Demo.spending => copyWith(spending: spending.copyWith(animate: value)),
    Demo.sales => copyWith(sales: sales.copyWith(animate: value)),
    Demo.storage => copyWith(storage: storage.copyWith(animate: value)),
    Demo.screenshot => copyWith(
      screenshot: screenshot.copyWith(animate: value),
    ),
  };
  ShowcaseSettings copyWith({
    Demo? demo,
    Appearance? appearance,
    Checks? checks,
    SpendingOptions? spending,
    SalesOptions? sales,
    StorageOptions? storage,
    ScreenshotOptions? screenshot,
  }) => ShowcaseSettings(
    demo: demo ?? this.demo,
    appearance: appearance ?? this.appearance,
    checks: checks ?? this.checks,
    spending: spending ?? this.spending,
    sales: sales ?? this.sales,
    storage: storage ?? this.storage,
    screenshot: screenshot ?? this.screenshot,
  );
}
