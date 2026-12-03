# Changelog

## 7.0.0

- Preserve proportional areas across finite weight scales, diagnose branch total overflow and validate siblings with a sweep. Resquarified layouts retain their logical order across origins.
- Identify aggregates by source parent and unordered membership. Reuse selection, hover and focus across weight changes. Configure single, bounded or unlimited selection with one limit.
- Preserve caller identities and request-order revisions across isolate layouts. Import the Flutter-free engine through `treemap_core.dart`.
- Correct tile alpha, semantics eligibility, keyboard navigation, drag cancellation, text wrapping, segmented legend direction and solid-background contrast.
- Cache node-local styling, defer breadcrumb materialization and prune impossible readable-layout previews. Add JIT, AOT and Windows Chrome profile workloads.

### Migrating to 7.0.0

#### Aggregate identity and reveal

Use the key from the rendered tile for selection or navigation.

```dart
controller.revealAggregate(details.key);
```

To construct a key, pass the source parent and at least two distinct sibling keys. Replace `aggregateSignature` with `memberKeys`. The constructor makes a defensive copy and is no longer const.

```dart
final other = TreemapKey<String>.aggregate(
  aggregateParent: const TreemapKey.source('storage'),
  memberKeys: ['logs', 'cache'],
);
```

An unchanged “Other” membership intentionally retains hover and selection when weights or sibling order change. Its details reflect the current values. New members or a different source parent produce a different identity. If a revealed group's member disappears or moves to a different parent, navigation returns to the nearest surviving ancestor.

#### Selection

Replace `allowMultiple: true` with `maximumSelections: null`. Use `1` for single selection or a positive integer for a bounded set. Lowering the limit keeps the most recently selected entries. An explicit chart config applies to gestures, controller commands and controlled proposals for the lifetime of the attachment. Omitting the chart config inherits the supplied controller’s limit, which defaults to one. Controlled selections remain caller-owned.

#### Custom legend bars

Change `(context, colors, direction)` to `(context, data)`. Forward all four properties so segmented boundaries and RTL direction agree with the labels and pointer.

```dart
barBuilder: (context, data) => TreemapLegendBar(
  colors: data.colors,
  stops: data.stops,
  direction: data.direction,
  textDirection: data.textDirection,
),
```

Repeated stops mark hard color boundaries. Horizontal bars start at the reading start and vertical bars start at the bottom.

#### Prepared data and headless layout

Use `TreemapNormalizer.prepare(root)` once per source revision for a widget. Handle the new severe `TreemapValidationCode.weightTotalOverflow` in exhaustive switches. Its key identifies a branch whose sum exceeded the finite double range. Rescale the source weights to a smaller common unit. Strict `normalize` throws a `TreemapValidationException` for the same issue.

Dart CLI and native AOT code can use `import 'package:any_treemap/treemap_core.dart';` after resolving this Flutter package’s dependencies. Flutter applications can continue importing `any_treemap.dart`, which re-exports the core. Revisions now increase in request order on the same engine, including isolate requests and synchronous fallbacks.

#### Appearance

Remove compensating opacity multipliers for translucent source colors or borders. The painter multiplies intrinsic alpha by appearance opacity and transition opacity. The default canvas label foreground now chooses the higher contrast on known solid backgrounds. Explicit text colors and custom color resolvers keep their precedence.

Use `localNodeStyleResolver: (details, states) => ...` when styling depends only on a node. Replace the resolver when its configuration changes. Keep `nodeStyleResolver: (context, details, states) => ...` for inherited themes or chart-wide inputs that can change between frames.

For a gradient or a host-defined surface, supply a text color or label color resolver. Solid-background contrast uses relative luminance. [WCAG contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)

## 6.0.0

- Added non-severe `allItemsHidden` presentation issues when a non-zero layout
  hides every tile despite having positive-weight items. Prepared data remains
  unchanged; resizing or navigation clears the issue when tiles become visible.
- Non-severe issue builders now default to centered enum names instead of an
  empty widget. Return `SizedBox.shrink()` explicitly to retain blank states.

- Fixed aggregate drill-down losing source-parent layout rules and strategy
  context, which could hide every member after opening Other.
- All four example demos now have independent Animation switches, on by default,
  with URL/session persistence and reduced-motion support.

- **Breaking:** `TreemapChart` now requires `data: TreemapData<K>` instead of
  `tree:`. `TreemapPresentationState.fromData` also accepts `data:`.
- Added `TreemapNormalizer.prepare`, `TreemapData.fromTree` and `.invalid`, with
  immutable diagnostic lists and enforced valid-tree/fatal-issue invariants.
  Strict `normalize` retains its throwing contract.
- Validation codes expose `isSevere`; `empty`, `allZero` and `allItemsHidden`
  are non-severe. Charts support non-severe and severe issue builders with
  enum-name summaries. Focused all-zero branches remain navigable.
- Invalid input skips layout and resets controller source, focus, selection and
  hidden output. Built-in data chrome is suppressed; custom surroundings and
  both sizing modes remain available. Recovery starts at the new root.
- Shared example Checks apply issue states to each of the four demos.

- Added allocated and viewport composition sizing. Viewport dimensions/aspect
  ratios preserve tile space while surroundings add natural size; parents own
  overflow, scrolling and clipping.
- Added full-width surrounding rows, stacked content, stable side extents and
  controller-backed hidden-items surrounding content. Standalone listeners remain
  supported. Allocated hidden footers reserve their explicit height even if empty.
- **Breaking:** custom surrounding layers now accept `sizing:` in `wrap`.
  `TreemapSurroundingLayout` supplies the shared implementation for both modes.
- Storage demonstrates sizing and hidden-item composition, including multiline
  content and natural sizing outside the plot.

- Rebuilt the example app around Spending, Sales, and Storage with realistic
  data, shared appearance settings, optional data/environment checks, and compact
  URLs. Old preset/full-schema links retire with a notice. The grouped feature
  tree now lives in `example/README.md`; specialized features link to API tests.
- Spending now has groups, categories and expenses with one/two/all-level views
  and breadcrumb drill-down. Expanded containers use distinct neutral fills.
- Material/Cupertino chart chrome uses native breadcrumbs without underlines and
  naturally sized legends. New screenshots use the bundled Inter font, with
  goldens for both designs, responsive layouts, states, navigation and selection.

- **Breaking:** replaced `TreemapLayoutAlgorithm`, `TreemapAxisOrder` and
  `ITreemapLayoutStrategy` with configurable `TreemapLayoutStrategy` factories.
  Rule strategies inherit atomically. Axis options belong only to alternating,
  strip and binary strategies; alternating depth semantics are unchanged.
- Added optional proportional-area and source-ordering capabilities, previous
  geometry input, and regression fixtures covering 512 existing layout results.
- Storage exposes built-in layout/axis options; focused tests cover custom
  proportional layouts, ordering and strategy inheritance.

- **Breaking:** replaced `TreemapMinimumNodePolicy`, `TreemapInsufficientSpacePolicy`
  and their configuration fields with `TreemapLayoutConfig.nodeStrategy`.
  Use `TreemapNodeStrategy.showAll()`, `.hideSmall()`, or `.readable()`.
- Added custom show/aggregate/hide decisions with immutable, cached geometry
  previews. Strategies own unresolved decisions and can throw for strict validation.
- Readable aggregation searches smallest-first groups and preserves an individual
  category. If none fits, undersized sources are hidden. Minimums use final
  rectangles after spacing, and singleton items may be hidden.
- Added explicit hidden sources on geometry/presentation output and the
  read-only `TreemapController.hiddenItems` listenable. The standalone
  `TreemapHiddenItems(controller: ..., builder: ...)` widget supports natural
  multiline content outside the plot without reserving chart space.
- Controllers now allow one mounted chart attachment at a time, with safe
  post-frame output, automatic detach clearing, and independent listeners.
- Storage exposes readable grouping and hide/show behavior. Focused tests cover
  extreme ratios, custom strategies, resize recovery and strict validation.

### Migrating to 6.0.0

Replace chart `tree: normalizedTree` with
`data: TreemapData.fromTree(normalizedTree)`, or prepare once with
`TreemapNormalizer.prepare(root)` and pass `data: data`. Applications may inspect
`data.issues` before rendering or supply `nonSevereIssueBuilder` and
`severeIssueBuilder`. `TreemapPresentationState.fromData` uses the same new input.
Layout engines and controller synchronization still take a validated tree.
Update exhaustive switches for the new `empty` and `allZero` codes. Severity is
fixed by `code.isSevere`, with no separate severity enum.

Severe data has no tree, so external geometry consumers must first check
`data.hasSevereIssues`. Custom surrounding consumers must allow null geometry
while an error view is displayed. The chart clears navigation and uncontrolled
selection on severe input; controlled owners receive an empty proposal.

Replace `algorithm: TreemapLayoutAlgorithm.x` with
`strategy: const TreemapLayoutStrategy.x()`. Remove the global `axisOrder`;
map horizontalFirst/verticalFirst to `TreemapAxis.horizontal`/`.vertical` in
`oddDepthAxis` (alternating), `flowAxis` (strip), or `squareSplitAxis` (binary).
Other factories have no axis option. Custom layouts implement
`TreemapLayoutStrategy` and move axis configuration into their constructors.
`TreemapStrategyInput.previous` exposes committed geometry; `axisOrder` is gone.
A child strategy replaces the entire inherited strategy, including custom ones.
Example links now use `?demo=storage&algorithm=strip&vertical=true`. Old preset
and full-schema links open Spending with a retirement notice.

Replace `TreemapChart.hiddenItems: TreemapHiddenItems.bottom(...)` with a
standalone `TreemapHiddenItems(controller: controller, builder: ...)` next to the
chart. Pass the same caller-owned controller to both and dispose it with the
owning State. Remove `extent`; the parent controls sizing. Rename builder data
`TreemapHiddenItemsContext` to `TreemapHiddenItemsState`. The playground removes
`hiddenItems.extent`; `hiddenItems.enabled` now enables unified surrounding text
(except dedicated standalone examples). Alternatively migrate `.bottom` to
`TreemapSurroundingContent.hiddenItems(allocatedExtent: ..., builder: ...)` in a
surrounding grid. No external controller is required for that content. Use
`TreemapSizing.viewport(height: 500)` to keep tiles 500 px tall while surrounding
text takes additional space; allocated sizing reserves a stable footer height.

Existing charts retain allocated sizing by default. Custom surrounding layers
must add `{required TreemapSizing sizing}` to `wrap` and delegate layout to
`TreemapSurroundingLayout`. Replace hand-written `Expanded` wrappers when adopting
viewport sizing. Set explicit side extents for viewport side slots. Do not give
the outer composition a fixed height when natural growth is intended; scrolling
and clipping remain the parent's responsibility.

Replace `minimumNodePolicy: TreemapMinimumNodePolicy.show` with
`nodeStrategy: const TreemapNodeStrategy.showAll()`; use `.hideSmall()` for
hide and `.readable()` for aggregate. Remove `insufficientSpacePolicy`.
Readable no longer combines every category into one Other, and hideSmall no
longer exempts singleton items or measures before spacing. For custom terminal
behavior, implement a node strategy and inspect `context.preview(decisions)`;
throw `TreemapLayoutException` for strict failure. See the README recipe.
Playground links/configurations use `layout.nodeStrategy` with `showAll`,
`hideSmall`, or `readable`; removed keys are not translated automatically.

## 5.0.0

- **Breaking:** the production library is design-system independent. Removed the
  Material `TreemapBreadcrumbItem` and its `ButtonStyle` API; supply an item
  builder or copy an application-owned recipe from the example.
- **Breaking:** breadcrumb configurations require `itemBuilder`, and breadcrumb
  layers/views require `config`. Both legend constructors require `titleBuilder`
  and `labelBuilder`; bar legends also require `pointerBuilder`.
- **Breaking:** `TreemapLegendPointer.color` is required. Core legend text and
  pointers no longer read Material themes. Neutral visual/behavior defaults and
  existing `copyWith` builder retention remain unchanged.
- **Breaking:** raised minimum SDKs to Dart 3.13 and Flutter 3.47.
- Added Material, Cupertino and core-widget recipes with native/custom keyboard
  interaction, semantics, theme updates and reduced-motion support. The catalog
  now has 71 presets, with copy-and-use instructions for all three recipes.
- Migrated example/test Material hosts to `material_ui`; UI packages remain
  outside production dependencies. Added design-boundary checks, WidgetsApp
  coverage, recipe interaction tests and reviewed light/dark visual baselines.

### Migrating to 5.0.0

The production library uses only Flutter's design-neutral APIs. It has no Material or Cupertino dependency and does not look up either theme. Neutral appearance, tooltip, separator, spacing and interaction defaults remain available.

| Before | 5.0.0 replacement |
| --- | --- |
| `TreemapBreadcrumbItem`, including its `buttonStyle` | Supply your own item builder, or copy `MaterialTreemapBreadcrumbItem` / `CupertinoTreemapBreadcrumbItem` from the recipes. Material `buttonStyle` belongs to the Material recipe only. |
| `TreemapBreadcrumbsConfig()` | Supply `itemBuilder`. |
| `TreemapBreadcrumbs()` / `TreemapBreadcrumbsView()` | Supply an explicit `config`. |
| `TreemapLegendConfig.discrete()` | Supply `titleBuilder` and `labelBuilder`. |
| `TreemapLegendConfig.bar()` | Supply `titleBuilder`, `labelBuilder`, and `pointerBuilder`. |
| `TreemapLegendPointer()` | Supply `color`; there is no theme fallback. |

Legend builders are required even when the corresponding text is hidden, so configurations remain valid when reused or copied. `copyWith` retains existing builders unless you replace them. Chart/data/layout APIs, including minimum-size aggregation and aggregate navigation, are unchanged.

See the [copy-and-use recipes](example/lib/recipes/README.md) for complete Material, Cupertino and WidgetsApp examples. These files belong to your application after copying; they are not exported package APIs. Only applications choosing a design-system recipe need to add `material_ui` or `cupertino_ui`. This package's Material test hosts use a dev dependency that is not installed transitively for consumers.

## 4.0.1

- Replaced unnecessary Material imports in appearance configuration and color
  scales with widgets/painting imports, without changing public APIs or defaults.
- Fixed minimum-size aggregation to recheck every final tile, including Other,
  after spacing and each layout pass. Undersized aggregates absorb the smallest
  remaining sibling deterministically; original weights, proportions, source
  membership and aggregate identity conventions are preserved.
- Apply `insufficientSpacePolicy` when no further grouping can satisfy the
  minimums. Aggregate reveal never recreates an equivalent full-membership Other:
  `show` exposes the source tiles even if undersized, `hide` removes undersized
  sources, and `error` throws. Smaller aggregate subsets remain revealable.
- Added regression coverage for width, height, combined dimensions, area,
  spacing, layout reflow, impossible constraints and aggregate navigation.

## 4.0.0

- **Breaking:** `TreemapLabelConfig.spacing` now separates custom canvas
  `linesBuilder` blocks too. Vertical fit and automatic available-space
  reservation include every gap. Nominal automatic parent headers include
  their title/value gap consistently; additional custom lines require an
  explicit parent height.
- Added a two-labels-plus-value canvas example with editable spacing and a
  centered gradient container showing the remaining space (68 presets total).
- **Breaking:** `TreemapCenteredWidgetLayer` now uses available content space,
  excluding reserved headers and labels, by default. Set
  `region: TreemapContentRegion.tile` to retain the full-tile allocation from
  3.0.1. Factors, aspect fitting and cutoffs apply to the selected region.
- Aligned the playground's inner-spacing default with `TreemapLayoutConfig` at
  zero. Presets can still declare their own spacing.
- Added shared label placement. Centered widget and fixed-text layers now use
  available content space by default; `TreemapContentRegion.tile` opts into full
  tile bounds. Sizing, aspect fitting and cutoffs use the selected region.
- Canvas labels share prepared measurements and reserve top/bottom strips;
  explicit fixed reservations support canvas and widget labels. Custom layers
  can opt into `TreemapLabelPlacementProvider` without changing existing label
  implementations. Structural parent headers are respected without double insets.
- Added region/reservation controls and four shared-placement scenarios,
  with tests for transitions, scaling, custom labels and skipped content.
- Added `TreemapCenteredTextLayer.fixed` for single-line canvas text fitted to a
  shared template, with independent factors, optional aspect ratio and size
  cutoff. The template itself defines the sizing budget; no length or font size
  is required. Text is centered with a fixed line height and uniform canvas scale.
- Cached template metrics and distinct text painters survive geometry updates,
  transitions and layer recreation. Unused resources are disposed; typography,
  locale, direction and font changes invalidate measurements.
- Added an editable-template playground scenario and controls,
  including generated text that follows the template's grapheme length.

## 3.0.1

- Added `TreemapCenteredWidgetLayer` for centered widget content over deepest
  visible blocks, including collapsed parents and aggregates. Independent width
  and height factors default to 1.0; optional `aspect` fits a width-to-height
  ratio inside those resolved dimensions before an optional `Size` cutoff skips
  undersized content without changing tile geometry or invoking its builder.
- Content receives a tightly sized box with clipping and pointer ignoring enabled
  by default. Compose it with standard tiles and canvas labels; use `FittedBox`
  inside the builder when the content itself should scale.
- Added centered-widget controls and full-size/aspect/cutoff scenarios to the
  runnable feature catalog (62 presets).

## 3.0.0

- **Breaking:** moved `resolveParentHeaderHeight(context)` directly onto
  `TreemapLabelLayer` and removed `TreemapLabelLayoutProvider` without an alias.
  Custom label layers implement the method, returning null to disable reserved
  headers or delegating to their wrapped layer. Sizing still runs before geometry
  using configuration and inherited metrics; rendering remains downstream.
- **Breaking:** appearance ownership is entirely with tile layers. Canvas labels
  consume their shared source and accept neither `appearance` nor
  `fallbackAppearance`; `resolveTileAppearances(context)` has no fallback argument.
  Shared backgrounds drive contrast and custom-line callbacks independently of
  label typography and header sizing.
- **Breaking:** `TreemapTileLayer` directly declares the nullable `appearance`
  getter. Custom implementations supply or delegate their source, or return null;
  no separate provider interface or runtime capability checks are needed.
- Added optional invisible/widget/composite tile sources and
  `TreemapVisualContext.tileAppearance` / `resolveTileAppearances`.
  `TreemapNoopTileLayer(appearance: ...)` declares the background labels should
  assume while painting nothing. Sources remain optional for geometry-only hosts
  and arbitrary widget labels; canvas labels require a declared tile source.
- Source declarations precede layer building; resolution reuses the frame/environment
  cache without depending on drawing order or entering geometry. Standalone
  compositions forward the tile source into their visual context. Missing sources
  report an actionable error. Composite layers declare their source explicitly.
- Added shared-background and invisible-tile label scenarios (59 presets). The
  existing `appearance-label-fallback` URL now demonstrates invisible tile-owned
  backgrounds; its stable ID is retained.
- **Breaking:** moved all title/value typography from `TreemapAppearance` to
  `TreemapLabelConfig`. Rectangle appearances now contain only paint styling.
  Base styles, zero padding and zero spacing retain their defaults.
- Added immutable `TreemapLabelStyle`, label `hoverStyle`, `selectedStyle`,
  `focusedStyle`, and `nodeStyleResolver`. `resolveStyles` applies base, hover,
  selection, focus and final per-node overrides, replacing each complete style.
  Override fields support explicit null resets in `copyWith`.
- Automatic canvas/widget header metrics use base styles only. State/per-node
  overrides resolve during rendering and never resize headers. Widget builders
  opt into these styles with `config.resolveStyles(context, details, states)`.
- **Breaking:** custom canvas `linesBuilder` receives resolved styles as its fourth
  argument; direct `resolveLines` calls require the `styles` named argument.
  Final explicit colors/foreground paints override automatic contrast fallback.
- Unified playground typography under Labels, replaced tile typography URL keys
  without aliases, and added the label state/per-node scenario.

## 2.1.0

- Added opt-in parent title/value headers to canvas and widget labels through
  `TreemapParentLabelConfig`. Automatic height reserves one normally styled line
  per enabled part plus label padding; an explicit height supports custom content.
  Parent widgets reuse the existing builder or an optional `parentBuilder`.
- Added `TreemapLabelConfig.spacing`, defaulting to 0, shared by
  standard child labels and parent headers. Automatic headers include the gap
  when both parts are enabled; explicit heights stay fixed. Custom canvas lines
  ignore it. Canvas and widget labels accept the same `config`; widget header
  sizing reads its title/value styles, padding, spacing and text direction. Builders use
  the same configuration to style their text and insert their own spacer.
  Removed the redundant widget-only parent title/value style inputs.
- **Breaking:** moved label padding to `TreemapLabelConfig.padding`, shared by
  canvas/widget children and parent headers, and removed `TreemapStyle.labelPadding`
  and widget `parentPadding`. The default is now `EdgeInsets.zero`; set
  `EdgeInsets.all(6)` explicitly to preserve the old inset. Automatic headers
  include vertical padding; fixed heights already include it. Custom widget
  builders apply config padding themselves. The playground also defaults to zero.
- Kept header sizing upstream of geometry through `TreemapLabelLayoutProvider`.
  `TreemapParentLabelConfig.height` is the public height option; the coordinator
  passes resolved numeric metrics internally and includes them in layout caching.
  Renderers consume immutable `headerBounds`. Hover, focus and selection styles
  do not resize headers.
- Expanded parents reserve a top strip after level padding. Descendants stop when
  no space remains, preserving source data and drill-down; depth-limit and aggregate
  tiles retain ordinary labels. Header bounds participate in geometry transitions.
- Added parent-header playground controls, automatic canvas, custom 56 px widget
  and insufficient-space scenarios. The category card now labels Expenses, Food
  and Other expenses. Parent headers remain opt-in; label padding now follows
  the zero default described above.

## 2.0.0

- Grouped playground padding controls into one whole-number input supporting
  all-sides, horizontal/vertical and left/top/right/bottom comma-separated forms.
  Equal sides share an integer slider; unequal or invalid values disable it.
  Padding edits commit all four existing URL parameters together.
- Added opt-in `TreemapSingleChildPolicy.promote` to normalization. Non-root
  single-child branches and repeated chains are replaced before the prepared
  tree is used. The root and child metadata are preserved; removed parent
  metadata, keys and colors are discarded. Navigation, breadcrumbs, layout
  depths and color domains use only the resulting hierarchy. The default
  `preserve` policy retains existing behavior, and all input is validated first.
- Added the playground's Single-child branches control and
  `data-single-child-promotion` preset. Automatic saturation now promotes B's
  only child Sixty, so its 60 tile stays at the root when clicked.
- **Breaking:** all chart, controller, layout and standalone presentation inputs
  now share a `TreemapNormalizedTree` prepared explicitly with
  `TreemapNormalizer.normalize`. Validation, indexes, branch totals and global
  color extrema are computed once and reused.
- **Breaking:** the controller owns navigation and uncontrolled selection.
  Hover, keyboard focus, tooltips, snapshots, color domains and transitions
  belong to the chart's single update coordinator.
- **Breaking:** visual and surrounding layers read immutable
  `TreemapPresentationState` and send keyed `TreemapActions`. Removed controller
  inputs from legends/breadcrumbs and duplicate fields from visual contexts.
- **Breaking:** removed `onSnapshot`, its callback typedef, controller hover
  APIs, `zoomIn` and `zoomToPathEntry`. `onPresentationChanged` is the sole
  chart-output callback, coalesced after the frame.
- Shared scale resolution and tile/label appearance calculations within a
  frame. Transient targets and timers are reconciled for source, focus,
  viewport, depth, culling, aggregation and disabled-interaction changes.
- Appearance caches expire after each rendering frame so custom layers refresh
  when inherited themes change. Aggregate navigation refreshes source ancestry
  and falls back safely when members move between parents.
- Rebuilt the example catalog as a URL-driven property playground. The 50
  existing IDs remain editable presets; `data-prepared-tree` adds two charts
  sharing one prepared source with independent interaction and visible domains.
- Added accessible property help, structured editors, responsive previews,
  comparisons, custom actions, standalone/external legends and isolate execution.
  Custom URLs include complete configuration and support browser Back/Forward.
- Moved example tests and goldens into the example package; CI runs package and
  example analysis/tests and a web build. Benchmarks separate source preparation
  from reused-tree layout.

### Migration from v1.x to v2

Prepare data once when it changes, and replace chart/layout `root` inputs with
`tree`. A controller can bind the same prepared input before standalone commands:

```dart
// v1
TreemapChart(root: root, tiles: tiles);
engine.layout(root: root, viewport: viewport);
controller.synchronize(root);

// v2
final tree = TreemapNormalizer.normalize(root);
TreemapChart(tree: tree, tiles: tiles);
engine.layout(tree: tree, viewport: viewport);
controller.synchronize(tree);
```

Replace `onSnapshot: (snapshot) => ...` with
`onPresentationChanged: (state) => ...` and read `state.targetSnapshot` for layout
or `state.displayedSnapshot` for the painted frame. Output callbacks now run after
the frame; keep prepared inputs stable during observer-driven rebuilds.

Read hover from `state.hoveredKey`/`state.hoveredColor`; replace controller hover
writes with `visual.actions.hover(key)` or `TreemapPresentationScope.actionsOf`.
Use `controller.zoomTo(key)` for explicit navigation. Aggregate reveal now accepts
its key and `memberKeys`, while custom chart layers use `actions.revealAggregate(key)`.

Custom layers read `visual.presentation.displayedSnapshot`, `.details`, `.statesFor`,
`.selectedEntries` and `.isAnimating`. Replace `visual.controller`, `onActivate`
and `onFocus` with keyed `visual.actions` commands. Surrounding `build`/`wrap`
callbacks receive `TreemapVisualContext` instead of a controller.

Pass `presentation` to an external legend. Breadcrumbs accept `presentation` and
`onNavigate: (entry) => controller.zoomTo(entry.key.sourceKey!)`. Inside a chart,
built-ins use the presentation scope and actions automatically. Standalone
presentation uses `TreemapPresentationState.fromData(tree: tree, targetSnapshot: snapshot)`;
static standalone legends may still use explicitly resolved scales. Remove controller `resolveColorScale` and `synchronizeLayout` calls. Resolve
automatic scales with `presentation.resolveColorScale` or `scale.resolveDomain`.

No deprecated aliases, forwarding constructors or compatibility adapters are
provided. Migration guidance is confined to this changelog.

## 1.2.0

- Added automatic bounds to interpolated and saturation color scales. Minimum
  defaults to `double.negativeInfinity` and maximum to `double.infinity`;
  either bound can independently remain fixed.
- Added `TreemapColorDomainScope.global` (the default) and `.visible` to infer
  bounds from the full source hierarchy or the current focus, visible depth,
  culling, and aggregation. Constant domains use the midpoint color; empty
  domains retain the configured fallback and omit legend entries.
- Added immutable `resolveDomain` and controller `resolveColorScale` resolution
  for standalone and custom presentations. Tiles, labels, and legends share
  the destination domain throughout updates and transitions.
- Fixed weight-based legend pointers and stale color inputs when source data
  changes without changing tile geometry. Continuous pointers ignore
  nonnumeric inputs, including direct Flutter colors.
- Added runnable examples for global and visible automatic interpolation,
  mixed fixed/automatic bounds, automatic saturation, and standalone resolution.

## 1.1.0

- Added `TreemapLayoutConfig.maxVisibleDepth` for depth-limited rendering
  relative to the current zoom focus. Boundary branches retain full totals
  and drill-down behavior; null preserves unlimited depth. The category card
  example compares All (null), Depth 1, and Depth 2 above the chart.

## 1.0.0

- Added `TreemapChart.surrounding`, `TreemapSurroundingContent`, and
  `TreemapSurroundingGrid` for placing breadcrumbs, legends, and custom content
  in eight direction-aware cells around the treemap. The grid supports named
  slots or `fromMap`, uses standard flex layout, and leaves sizing to callers.
- Breadcrumbs and legends work as either direct surrounding layers or grid
  content; custom content uses the `widget` and `builder` factories.
- Split presentation from the treemap core. `TreemapChart` now consumes
  replaceable tile, label, semantics, tooltip, and surrounding-layer contracts;
  all contracts and implementations share the `any_treemap.dart` entry point.
- Removed implicit labels, tooltips, legends, breadcrumbs, semantics, empty
  text, palette, fallback colors, animation, and clipping from the core chart.
  A tile layer is explicit, and all color-scale fallbacks are required.
- Added no-op, composite, and widget-builder layers plus immutable visual
  contexts. Included labels and semantics target deepest visible blocks while
  tile layers retain ancestor geometry for hierarchy painting.
- Added optimized `TreemapCanvasLabels` and fully customizable, per-node
  clipped `TreemapWidgetLabels`. Canvas labels support a configurable ellipsis;
  label rendering no longer measures or changes layout geometry.
- Moved interaction contracts out of appearance code and changed presentation
  data labels/color values to remain nullable instead of inventing display
  strings or weight-based colors in the core.
- Removed per-node minimum dimensions from `TreemapNode`; minimum width, height,
  and area thresholds now belong exclusively to `TreemapLayoutConfig`.
- Removed device-pixel snapping from core geometry and removed implicit
  high-contrast appearance mutation and context state.
- Renamed node and record `colorValue` inputs to `color`. A Flutter `Color`
  now bypasses the included appearance resolver's configured color scale.
- Removed `emptyBuilder`, `TreemapEmptyBuilder`, and `TreemapEmptyState`;
  empty geometry now always produces the neutral `SizedBox.shrink` output.
- Moved flat-record construction to `TreemapNode.fromRecords` and removed both
  `TreemapNodeFactory` and `TreemapChart.fromRecords`.

## 0.1.0

- Introduced the clean standalone immutable API: `TreemapNode<K>`,
  `TreemapChart<K>`, `TreemapLayoutConfig<K>`, typed node details/results, and
  `TreemapController<K>`.
- Added explicit-tree and flat-record inputs through one validated normalizer.
- Added squarified, resquarified, slice, dice, alternating slice/dice, strip,
  binary-by-weight, binary-by-count, multilevel rules, sorting, origins, axes,
  spacing, padding, explicit minimum dimensions, and generated aggregate reveal.
- Added keyed animations, safe focus preservation, selection/multi-selection,
  hover, long press, tooltip lifecycle, breadcrumbs, and controller commands.
- Added exact, categorical, numeric-range, interpolated, and saturation color
  scales; discrete/bar legends; gradients; state styling; and virtualized
  tile/label builders.
- Added canvas semantics, keyboard navigation, RTL, locale formatter hooks,
  text scaling, reduced motion, platform behavior documentation,
  diagnostics, optional isolate layout, and benchmark budgets.
- Added property, unit, widget, gesture, accessibility, golden, public-extension,
  example-catalog, dependency-boundary, and feature-coverage validation.
- Removed all mutable legacy chart symbols, `GlobalKey` commands, private
  `fl_chart` integration, and `fl_chart`/`equatable` dependencies. No deprecated
  aliases, forwarding constructors, or compatibility adapters are included.
