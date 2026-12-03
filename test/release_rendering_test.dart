import 'dart:ui' as ui;

import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap/src/painters/canvas_label_painter.dart';
import 'package:any_treemap/src/painters/semantics_painter.dart';
import 'package:any_treemap/src/painters/tile_painter.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';

const red = Color(0xffff0000),
    blue = Color(0xff0000ff),
    white = Color(0xffffffff),
    black = Color(0xff000000);
T painter<T>(WidgetTester t) => t
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<T>()
    .single;
TreemapData<int> fixture(int count) => TreemapNormalizer.prepare(
  TreemapNode(
    key: -1,
    children: [
      for (var i = 0; i < count; i++)
        TreemapNode(key: i, label: 'Tile $i', weight: 1),
    ],
  ),
);
Offset tileCenter(TreemapGeometryNode<int> n) =>
    Offset(n.bounds.centerX, n.bounds.centerY);

Future<List<int>> pixel(ui.Image image, int x, int y) async {
  final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  return List.generate(4, (c) => bytes.getUint8(4 * (image.width * y + x) + c));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'fill, border, gradient stops and transition each contribute alpha once',
    () async {
      final tree = fixture(1).tree!;
      const viewport = TreemapBounds.fromLTWH(0, 0, 32, 32);
      final full = TreemapLayoutEngine<int>().layout(
        tree: tree,
        viewport: viewport,
      );
      for (final alpha in [0.0, .25, 1.0]) {
        for (final transition in [1.0, .5]) {
          final snapshot = TreemapGeometrySnapshot<int>(
            viewport: viewport,
            nodes: [full.nodes.first.copyWith(opacity: transition)],
            path: full.path,
            focusKey: full.focusKey,
          );
          for (final gradient in [false, true]) {
            final recorder = ui.PictureRecorder();
            final color = blue.withValues(alpha: alpha);
            TreemapTilePainter(
              snapshot: snapshot,
              backgroundColor: white,
              appearances: {
                full.nodes.first.key: TreemapAppearance(
                  color: color,
                  opacity: .5,
                  gradient: gradient
                      ? LinearGradient(colors: [color, color])
                      : null,
                  border: BorderSide(
                    width: 6,
                    color: red.withValues(alpha: alpha),
                  ),
                ),
              },
            ).paint(Canvas(recorder), const Size(32, 32));
            final picture = recorder.endRecording();
            final image = await picture.toImage(32, 32);
            final fill = await pixel(image, 16, 16),
                edge = await pixel(image, 3, 16);
            final effective = alpha * .5 * transition;
            final expected = Color.alphaBlend(
              blue.withValues(alpha: effective),
              white,
            );
            final expectedEdge = Color.alphaBlend(
              red.withValues(alpha: effective),
              expected,
            );
            for (final e in [(fill, expected), (edge, expectedEdge)]) {
              final channels = [e.$2.r, e.$2.g, e.$2.b];
              for (var i = 0; i < 3; i++) {
                expect(e.$1[i], closeTo(255 * channels[i], 2));
              }
            }
            image.dispose();
            picture.dispose();
          }
        }
      }
    },
  );
  test(
    'contrast maximizes black/white ratio on grayscale and known backdrops',
    () {
      expect(treemapContrastingTextColor(const Color(0xff999999)), black);
      for (var i = 0; i < 256; i++) {
        final color = Color.fromARGB(255, i, i, i),
            l = color.computeLuminance();
        expect(
          treemapContrastingTextColor(color),
          (l + .05) / .05 >= 1.05 / (l + .05) ? black : white,
        );
      }
      expect(
        treemapContrastingTextColor(const Color(0x11000000), background: white),
        black,
      );
      expect(
        treemapContrastingTextColor(const Color(0x11ffffff), background: black),
        white,
      );
    },
  );
  testWidgets(
    'semantics lets widgets receive taps and exposes only eligible actions',
    (tester) async {
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: -1,
          children: [
            TreemapNode(
              key: 0,
              label: 'Branch',
              children: [TreemapNode(key: 1, weight: 1)],
            ),
          ],
        ),
      );
      var childTaps = 0, chartTaps = 0;
      Future<void> show(
        bool semantics, {
        bool enabled = true,
        bool builtIn = true,
      }) async {
        await tester.pumpTreemapApp(
          TreemapChart<int>(
            data: data,
            tiles: TreemapBuilderTileLayer(
              builder: (_, d, s) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => childTaps++,
              ),
            ),
            layout: const TreemapLayoutConfig(maxVisibleDepth: 1),
            semantics: semantics ? const TreemapSemantics() : null,
            interaction: TreemapInteractionConfig(
              enabled: enabled,
              enableBuiltInBehavior: builtIn,
              onNodeTap: (_) => chartTaps++,
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      List<CustomPainterSemantics> entries() =>
          painter<TreemapSemanticsPainter<int>>(tester)
              .semanticsBuilder(const Size(800, 600));
      await show(false, builtIn: false);
      await tester.tapAt(const Offset(50, 50));
      expect(childTaps, 1);
      await show(true, builtIn: false);
      await tester.tapAt(const Offset(50, 50));
      expect(childTaps, 2);
      expect(entries().single.properties.onExpand, isNull);
      final before = chartTaps;
      entries().single.properties.onTap!();
      expect(chartTaps, before + 1);
      await show(true);
      final branch = entries().single;
      expect(branch.key, const ValueKey(TreemapKey<int>.source(0)));
      expect(branch.properties.onExpand, isNotNull);
      await show(true, enabled: false);
      final disabled = entries().single.properties;
      expect([
        disabled.onExpand,
        disabled.onFocus,
        disabled.onTap,
      ], everyElement(isNull));
    },
  );
  testWidgets('outgoing semantics tracks displayed bounds and loses actions', (
    tester,
  ) async {
    final tiles = testTreemapTiles<int>();
    Future<void> show(List<int> keys) async {
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: -1,
          children: [for (final k in keys) TreemapNode(key: k, weight: 1)],
        ),
      );
      await tester.pumpTreemapApp(
        TreemapChart<int>(
          data: data,
          tiles: tiles,
          semantics: const TreemapSemantics(),
          transition: const TreemapTransitionSpec(
            duration: Duration(seconds: 1),
            curve: Curves.linear,
          ),
          interaction: TreemapInteractionConfig(onNodeTap: (_) {}),
        ),
      );
    }

    await show([0, 1]);
    await tester.pumpAndSettle();
    await show([0, 2]);
    await tester.pump(const Duration(milliseconds: 250));
    final semantics = painter<TreemapSemanticsPainter<int>>(tester);
    final outgoing = semantics
        .semanticsBuilder(const Size(800, 600))
        .singleWhere((e) => e.key == const ValueKey(TreemapKey<int>.source(1)));
    final node =
        semantics.visual.presentation.details[const TreemapKey.source(1)]!;
    expect(
      outgoing.rect,
      Rect.fromLTWH(
        node.bounds.left,
        node.bounds.top,
        node.bounds.width,
        node.bounds.height,
      ),
    );
    expect(outgoing.properties.onTap, isNull);
    expect(outgoing.properties.onFocus, isNull);
  });
  testWidgets('exact width, active paragraph lifetime and font invalidation', (
    tester,
  ) async {
    const style = TextStyle(fontFamily: 'Ahem', fontSize: 10);
    final cache = TreemapTextLayoutCache();
    TextPainter measure(TreemapTextLayoutCache c, double width) => c.layout(
      text: 'abcd',
      style: style,
      maxWidth: width,
      maxLines: 3,
      direction: TextDirection.ltr,
      scaler: TextScaler.noScaling,
      locale: null,
      ellipsis: null,
    );
    final fresh = TreemapTextLayoutCache();
    final wide = measure(cache, 41), narrow = measure(cache, 39);
    expect(narrow.height, greaterThan(wide.height));
    expect(narrow.height, measure(fresh, 39).height);
    expect(measure(cache, 41), same(wide));
    expect(measure(fresh, 41).height, wide.height);
    cache.dispose();
    fresh.dispose();
    expect(wide.debugDisposed, isTrue);
    final data = fixture(300), tiles = testTreemapTiles<int>();
    Future<void> show() async {
      await tester.pumpTreemapApp(
        TreemapChart<int>(
          data: data,
          tiles: tiles,
          labels: TreemapCanvasLabels(
            config: const TreemapLabelConfig(
              showValue: false,
              titleStyle: TextStyle(fontSize: 3),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show();
    final first = painter<TreemapCanvasLabelPainter<int>>(tester);
    final paragraphs = first.prepare().entries.map((e) => e.painter).toList();
    expect(paragraphs.length, greaterThan(256));
    expect(paragraphs.every((p) => !p.debugDisposed), isTrue);
    await show();
    expect(
      painter<TreemapCanvasLabelPainter<int>>(tester).textCache,
      same(first.textCache),
    );
    final reused = painter<TreemapCanvasLabelPainter<int>>(tester)
        .prepare()
        .entries;
    expect(reused.map((e) => e.painter), paragraphs);
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/system',
      const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
      (_) {},
    );
    await tester.pumpAndSettle();
    final last = painter<TreemapCanvasLabelPainter<int>>(tester)
        .prepare()
        .entries
        .map((e) => e.painter)
        .toList();
    expect(last.every((p) => !p.debugDisposed), isTrue);
    expect(identical(last.first, paragraphs.first), isFalse);
    expect(paragraphs.every((p) => p.debugDisposed), isTrue);
    await tester.pumpWidget(const SizedBox());
    expect([...paragraphs, ...last].every((p) => p.debugDisposed), isTrue);
  });
  testWidgets(
    'settled hover, selection and focus resolve only affected local appearances',
    (tester) async {
      final data = fixture(1000);
      final hits = <int>[];
      final resolver = TreemapAppearanceResolver<int>(
        colorScale: TreemapColorScale.exact({}, fallback: blue),
        localNodeStyleResolver: (d, s) {
          hits.add(d.key.sourceKey!);
          return null;
        },
      );
      await tester.pumpTreemapApp(
        TreemapChart<int>(
          data: data,
          tiles: TreemapTiles(appearance: resolver),
        ),
      );
      await tester.pumpAndSettle();
      final surroundings = find.byType(TreemapSurroundingLayout);
      final originalSurroundings = tester.widget(surroundings);
      final tiles = painter<TreemapTilePainter<int>>(tester);
      final ctx = tester.element(find.byType(CustomPaint).last);
      final actions = TreemapPresentationScope.actionsOf<int>(ctx);
      expect(hits, hasLength(1000));
      hits.clear();
      const a = TreemapKey<int>.source(0), b = TreemapKey<int>.source(1);
      actions.hover(a);
      await tester.pumpAndSettle();
      expect(tester.widget(surroundings), same(originalSurroundings));
      expect(hits, [0]);
      hits.clear();
      actions.hover(b);
      await tester.pumpAndSettle();
      expect(hits.toSet(), {0, 1});
      expect(hits, hasLength(2));
      hits.clear();
      actions.hover(null);
      await tester.pumpAndSettle();
      expect(hits, [1]);
      hits.clear();
      actions.select(a);
      await tester.pumpAndSettle();
      expect(hits, [0]);
      hits.clear();
      actions.focus(b);
      await tester.pumpAndSettle();
      expect(hits, [1]);
      expect(
        tiles.snapshot,
        same(painter<TreemapTilePainter<int>>(tester).snapshot),
      );
    },
  );
  testWidgets(
    'legend hard boundaries, gaps, endpoints and pointer share direction',
    (tester) async {
      final scale = TreemapColorScale.numericRange(const [
        TreemapNumericColorRange(
          minimum: 0,
          maximum: 2,
          color: red,
          label: 'Low',
        ),
        TreemapNumericColorRange(
          minimum: 4,
          maximum: 10,
          color: blue,
          label: 'High',
        ),
      ], fallback: black);
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: -1,
          children: [TreemapNode(key: 0, color: 2.5, weight: 1)],
        ),
      );
      final snapshot = TreemapLayoutEngine<int>().layout(
        tree: data.tree!,
        viewport: const TreemapBounds.fromLTWH(0, 0, 100, 100),
      );
      final state = TreemapPresentationState.fromData(
        data: data,
        targetSnapshot: snapshot,
        hoveredKey: const TreemapKey.source(0),
      );
      for (final direction in TextDirection.values) {
        for (final axis in Axis.values) {
          late TreemapLegendBarData seen;
          final boundary = GlobalKey(), marker = GlobalKey();
          await tester.pumpTreemapApp(
            Center(
              child: TreemapLegendView(
                scale: scale,
                presentation: state,
                config: TreemapLegendConfig.bar(
                  segmented: true,
                  direction: axis,
                  horizontalBarSize: const Size(200, 20),
                  verticalBarSize: const Size(20, 200),
                  pointerExtent: 4,
                  titleBuilder: (_, s) => Text(s),
                  labelBuilder: (_, e) =>
                      Text(e.label, style: const TextStyle(fontSize: 12)),
                  pointerBuilder: (_, c, f) =>
                      SizedBox(key: marker, width: 4, height: 4),
                  barBuilder: (_, d) {
                    seen = d;
                    return RepaintBoundary(
                      key: boundary,
                      child: TreemapLegendBar(
                        colors: d.colors,
                        stops: d.stops,
                        direction: d.direction,
                        textDirection: d.textDirection,
                      ),
                    );
                  },
                ),
              ),
            ),
            textDirection: direction,
          );
          await tester.pumpAndSettle();
          expect(seen.stops, [0, .2, .2, .4, .4, 1]);
          expect(seen.colors, [red, red, black, black, blue, blue]);
          final rect = tester.getRect(find.byKey(boundary)),
              point = tester.getCenter(find.byKey(marker));
          final rtl = direction == TextDirection.rtl,
              horizontal = axis == Axis.horizontal;
          final low = tester.getCenter(find.text('Low')),
              high = tester.getCenter(find.text('High'));
          expect(
            horizontal
                ? (rtl ? low.dx > high.dx : low.dx < high.dx)
                : low.dy > high.dy,
            isTrue,
          );
          expect(
            horizontal
                ? (point.dx - rect.left) / rect.width
                : (rect.bottom - point.dy) / rect.height,
            closeTo(horizontal && rtl ? .75 : .25, .01),
          );
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = render.toImageSync();
          await tester.runAsync(() async {
            for (final entry in [
              (0.15, red),
              (.25, black),
              (.35, black),
              (.45, blue),
            ]) {
              final x = horizontal
                  ? ((rtl ? 1 - entry.$1 : entry.$1) * 200).floor()
                  : 10;
              final y = horizontal ? 10 : ((1 - entry.$1) * 200).floor();
              expect((await pixel(image, x, y)).take(3), [
                entry.$2.r * 255,
                entry.$2.g * 255,
                entry.$2.b * 255,
              ]);
            }
          });
          image.dispose();
        }
      }
    },
  );
  testWidgets('single-entry and continuous bars expose valid paint stops', (
    tester,
  ) async {
    const mid = Color(0xff800080);
    for (final segmented in [true, false]) {
      late TreemapLegendBarData bar;
      final scale = segmented
          ? TreemapColorScale.exact({'only': red}, fallback: black)
          : TreemapColorScale.interpolated(
              minimum: 0,
              maximum: 1,
              colors: const [red, blue],
              fallback: black,
            );
      await tester.pumpTreemapApp(
        Center(
          child: TreemapLegendView<int>(
            scale: scale,
            config: TreemapLegendConfig.bar(
              segmented: segmented,
              sampleCount: 3,
              showLabels: false,
              titleBuilder: (_, s) => Text(s),
              labelBuilder: (_, _) => const SizedBox(),
              pointerBuilder: (_, _, _) => const SizedBox(),
              barBuilder: (_, data) {
                bar = data;
                return TreemapLegendBar(
                  colors: data.colors,
                  stops: data.stops,
                  direction: data.direction,
                  textDirection: data.textDirection,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(bar.colors.first, red);
      expect(bar.colors.last, segmented ? red : blue);
      expect(bar.stops, segmented ? [0, 1] : [0, .5, 1]);
      if (!segmented) {
        expect(bar.colors[1].r, closeTo(mid.r, .005));
        expect(bar.colors[1].b, closeTo(mid.b, .005));
      }
    }
  });
  testWidgets(
    'default contrast composites a translucent leaf over its parent and respects explicit colors',
    (tester) async {
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: -1,
          children: [
            TreemapNode(
              key: 0,
              color: white,
              children: [
                TreemapNode(
                  key: 1,
                  label: 'Child',
                  weight: 1,
                  color: const Color(0x22000000),
                ),
              ],
            ),
          ],
        ),
      );
      final appearance = TreemapAppearanceResolver<int>(
        colorScale: TreemapColorScale.exact({}, fallback: black),
        style: const TreemapStyle(backgroundColor: black),
      );
      for (final explicit in [false, true]) {
        await tester.pumpTreemapApp(
          TreemapChart<int>(
            data: data,
            tiles: TreemapTiles(appearance: appearance),
            labels: TreemapCanvasLabels(
              config: TreemapLabelConfig(
                showValue: false,
                titleStyle: TextStyle(color: explicit ? red : null),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final paragraph = painter<TreemapCanvasLabelPainter<int>>(tester)
            .prepare()
            .entries
            .single
            .painter;
        expect(paragraph.text!.style!.color, explicit ? red : black);
      }
    },
  );
  testWidgets(
    'mounted label fit and reservation are independent of the resize direction',
    (tester) async {
      final data = TreemapNormalizer.prepare(
        TreemapNode(
          key: 0,
          children: [TreemapNode(key: 1, label: 'abcd', weight: 1)],
        ),
      );
      final tiles = testTreemapTiles<int>();
      Future<(int, int)> measure(double width, Key key) async {
        await tester.pumpTreemapApp(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 15,
              child: TreemapChart<int>(
                key: key,
                data: data,
                tiles: tiles,
                labels: TreemapCanvasLabels(
                  config: const TreemapLabelConfig(
                    maxLines: 2,
                    padding: EdgeInsets.zero,
                    showValue: false,
                    titleStyle: TextStyle(fontFamily: 'Ahem', fontSize: 10),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final placement = painter<TreemapCanvasLabelPainter<int>>(tester)
            .prepare();
        return (placement.entries.length, placement.contentBounds.length);
      }

      const key = ValueKey('retained'), fresh = ValueKey('fresh');
      expect(await measure(41, key), (1, 1));
      expect(await measure(39, key), (0, 0));
      expect(await measure(41, key), (1, 1));
      expect(await measure(39, fresh), (0, 0));
      expect(await measure(41, fresh), (1, 1));
    },
  );
}
