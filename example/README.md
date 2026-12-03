# Treemap examples

Three focused domain demos plus the original Screenshot composition, all with
deterministic data. Run `flutter pub get`
and `flutter run -d chrome` in this directory.

| Demo | What to explore | Source |
| --- | --- | --- |
| **Spending** | Four groups, twelve categories, and twenty-four expenses totaling $4,020. Choose visible levels, drill down, or switch amount/share labels. | [spending.dart](lib/showcase/spending.dart) |
| **Sales** | Four regions and six product groups. Area represents revenue; color represents growth. Drill into a region, switch quarters, or change the color domain. | [sales.dart](lib/showcase/sales.dart) |
| **Storage** | Six folders and 120 files with a long tail. Compare layouts, aggregate/hide small files, and place hidden-file text inside or outside the chart allocation. | [storage.dart](lib/showcase/storage.dart) |
| **Screenshot** | The original blue/pink opacity groups: 16 leaves per group, small leaves aggregated into Other, paired legends and Level 1 / Level 2 breadcrumbs. | [screenshot.dart](lib/showcase/screenshot.dart) |

![Monthly spending](web/example.png)

Controls sit on the right at desktop widths (1,000px+) and collapse beneath the
chart on smaller screens. **Appearance** shares eight settings across all demos:
Material/Cupertino, light/dark, chart outer padding (0), tile gap (8), corner radius
(12), label padding (12), label size (14), and label visibility. These are example
defaults, not changes to package defaults. A shared 24px card inset aligns the
heading, chart, breadcrumbs and supporting text. Chart outer padding defaults
to zero; the padding control adds optional space inside the plot.

Every demo has an **Animation** switch in its settings, enabled by default.
It uses the standard 300ms transition for navigation and geometry updates.
Each demo remembers its own choice; links include `animate=false` when disabled
(for example `?demo=screenshot&animate=false`). Toggling animation preserves
navigation and selection. The reduced-motion check and system accessibility
preferences still suppress motion even when the switch is on.

**Checks** can apply empty, all-zero, invalid, or multiple-issue data to any demo,
plus RTL, 150% text, reduced motion, and a 320px preview. Data checks copy the
fixture and call the real `TreemapNormalizer.prepare`; the original stays
unchanged. Friendly messages appear in the chart. Expand data issues in Checks
for codes, keys, explanations, and corrections. Clear checks to restore the demo.

Spending starts with two visible levels (groups and categories). **Visible levels**
can show one level, two levels, or the full three-level hierarchy. The limit starts
at the current focus, so a one-level overview can drill into categories and then
expenses. Tap a tile to explore/select; use breadcrumbs to return. Percentages
always refer to the full monthly total. Shared links retain the choice, for
example `?demo=spending&levels=one`.

Expanded parents use neutral backgrounds and outlines; their colored children
remain visually separate, including when labels are disabled. Collapsed branches
keep their data colors. This applies to the three domain demos and both themes.
Screenshot deliberately uses transparent group containers and opacity-colored
leaves. Its compact card omits dashboard headings and totals, retaining the same
24px horizontal inset and zero default plot padding. The paired legends wrap at
narrow widths without shrinking their text. All shared Appearance and Checks
controls apply, including Material/Cupertino.
Below 480px of chart width, groups stack vertically and the minimum tile size
relaxes from 108×48 to 48×24 so the compact view still displays colored tiles.
For the original roomier styling, open
`?demo=screenshot&gap=16&radius=16&labelPadding=16`. Its 672px reference image is
covered by [a dedicated golden](test/goldens/screenshot-original.png), alongside
the shared-default Material/Cupertino, narrow and dark screenshots.

## Feature tree

Live coverage is identified by a demo or shared control. **Reference** entries
link to APIs and focused tests instead of adding more demos.

- **Data and states**
  - Shared Checks: `TreemapData`, empty/all-zero states, severe/non-severe builders, multiple issues, recovery. [API](../lib/src/model.dart) · [tests](../test/data_issues_test.dart)
  - Storage: `allItemsHidden` is a non-severe presentation issue. Use a 320px preview, Dice, Hide small items, minimum width 120 and minimum height 80 to show it; enlarge the preview or lower the minimums to recover. Breadcrumbs and hidden-item text remain available. [recovery tests](../test/all_items_hidden_test.dart) · [golden](test/goldens/storage-all-hidden.png)
  - Reference: record construction, validation, normalization, single-child promotion. [model tests](../test/model_test.dart) · [promotion tests](../test/single_child_promotion_test.dart)
- **Presentation and interaction**
  - Spending: grouping, visible levels, drill-down/breadcrumbs, widget labels, amount/share formatting, centered labels, selection, contrast, tooltips, keyboard and semantics. [composition](lib/showcase/chart_parts.dart) · [demo tests](test/showcase_test.dart)
  - Shared Appearance: spacing, padding, corners, typography, themes, native Material/Cupertino builders. [recipes](lib/recipes/README.md) · [recipe tests](test/presentation_recipes_test.dart)
  - Reference: canvas/custom labels, custom tiles, centered content, automatic label reservations, parent headers, per-state styles. [layers](../lib/src/layers/widget_layers.dart) · [placement](../test/label_placement_test.dart) · [styles](../test/label_style_test.dart) · [centered text](../test/centered_text_layer_test.dart) · [centered widgets](../test/centered_widget_layer_test.dart) · [spacing](../test/title_value_spacing_test.dart)
- **Colors and updates**
  - Screenshot: direct opacity colors, matching paired gradient legends, transparent containers and group-colored aggregates. [composition](lib/showcase/screenshot.dart) · [goldens](test/showcase_golden_test.dart)
  - Sales: continuous/banded growth, fixed/global/current-view domains, legends, stable-key period updates, animation. [scale API](../lib/src/appearance/color_scale.dart) · [domain tests](../test/automatic_color_widget_test.dart)
  - Spending and Storage: stable category colors. Reference: exact/categorical/range/saturation/opacity scales and custom legends. [scale tests](../test/color_scale_test.dart) · [overlay tests](../test/overlays_test.dart)
- **Layout and readability**
  - Storage: all eight built-in strategies, supported axis options, sorting, minimum dimensions, show/aggregate/hide. [layout API](../lib/src/layout.dart) · [strategy tests](../test/configurable_layout_test.dart) · [node decisions](../test/node_strategy_test.dart)
  - Sales and Storage: multilevel geometry, visible depth, drill-down. [depth tests](../test/visible_depth_layout_test.dart) · [navigation](../test/visible_depth_interaction_test.dart)
  - Reference: origins, custom strategies/ordering, rule inheritance, branch/depth overrides, isolate execution. [layout tests](../test/layout_engine_test.dart) · [custom strategies](../test/configurable_layout_test.dart) · [geometry regressions](../test/layout_strategy_regression_test.dart)
  - Reference-only finite-weight diagnostics, committed sibling order and headless async layout are available through the [Dart core library](../lib/treemap_core.dart). See [geometry and identity regressions](../test/release_layout_test.dart) and the [CLI smoke program](../tool/core_smoke.dart).
- **Composition**
  - Sales and Storage: breadcrumbs and legends in unified surroundings. Storage: allocated space, square/fixed-height viewports, hidden files in surroundings or a separate controller-backed section. [sizing API](../lib/src/presentation/sizing.dart) · [sizing tests](../test/sizing_test.dart) · [hidden items](../test/hidden_items_test.dart)
  - Reference: arbitrary surrounding slots, custom presentation layers, controlled selection and standalone views. [surroundings](../test/surrounding_grid_test.dart) · [contracts](../test/presentation_contract_test.dart) · [controller](../test/controller_test.dart)
  - Reference-only selection limits and stable aggregate reveal use the [controller](../lib/src/controller.dart) and [interaction config](../lib/src/interaction.dart). See [interaction regressions](../test/release_interaction_test.dart).
  - Screenshot uses the [node-local style callback](../lib/src/appearance/resolver.dart) for aggregate opacity. Sales and its RTL check illustrate the [legend bar contract](../lib/src/appearance/legend.dart). See [rendering regressions](../test/release_rendering_test.dart).
- **Environment and integration**
  - Shared Checks: RTL, scaled text, reduced motion, narrow constraints. All demos: keyboard focus, activation and semantics. Domain demos also provide touch/mouse tooltips. [demo tests](test/showcase_test.dart)
  - Reference: pointer policies, locale formatting, low-level geometry/presentation, design independence. [interaction](../test/interaction_test.dart) · [labels](../lib/src/appearance/label.dart) · [design](../test/design_independence_test.dart)

## Links and state

Share `?demo=screenshot`, `?demo=spending`, `?demo=sales&period=1`, or
`?demo=storage&smallItems=hide&sizing=fixedHeight`. **Copy link** includes only
non-default shared settings, checks, and active-demo options. Deployment paths
are retained. Completed edits push browser history; sliders commit on release.
Back/Forward restores settings and resets chart interaction.

Switching demos preserves shared settings, checks, and per-demo options for the
current session, but resets navigation/selection. Appearance changes preserve
interaction; Sales period changes preserve stable keys. Check changes reset
interaction. **Reset all** restores every setting while keeping the active demo.
Selection, hover and navigation are absent from shared links.

Old preset/full-schema URLs open Spending with a retirement notice. Invalid new
values fall back safely with a notice. There is no hidden legacy playground.
**View code** shows the actual bundled composition and selectable helper files,
not generated code for the current configuration.

## Sizing and hidden files

Spending and Sales use a 420px plot, with headers/surroundings adding height.
Storage defaults to a 420px allocated chart: breadcrumbs and a stable 64px
hidden-files region leave the rest for tiles. That region scrolls for long text.
Square/fixed-height viewport modes place surroundings outside the plot and grow
naturally. The separate hidden-files section uses `TreemapHiddenItems` with the
same controller. The page scrolls naturally.

## Verification

Run `flutter analyze`, `flutter test`, and `flutter build web` here; also analyze
and test the package from the root. [Coverage notes](test/README.md) map retired
catalog tests to retained API tests and new demo tests.

[Goldens](test/showcase_golden_test.dart) cover all demos in both designs at wide
and narrow widths, dark themes, issues, selection, navigation and hidden files.
[UI tests](test/showcase_test.dart) cover the app shell and settings.

```console
flutter test test/showcase_golden_test.dart --update-goldens
flutter test test/showcase_golden_test.dart
```

Inspect images before accepting them. `test/goldens/spending-material.png` is
also published as `web/example.png` for the package README. Tests load the same
bundled [Inter font](https://github.com/google/fonts/tree/main/ofl/inter) as the
app, under its [SIL Open Font License](assets/fonts/OFL.txt).
