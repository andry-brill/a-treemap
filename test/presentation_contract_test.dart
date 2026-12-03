import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _RecordingTiles implements TreemapTileLayer<String> {
  TreemapVisualContext<String>? latest;

  @override
  TreemapAppearanceResolver<String>? get appearance => null;

  @override
  Widget build(BuildContext context, TreemapVisualContext<String> visual) {
    latest = visual;
    return Stack(
      children: [
        for (final node in visual.presentation.visibleLeafNodes)
          Positioned(
            left: node.bounds.left,
            top: node.bounds.top,
            width: node.bounds.width,
            height: node.bounds.height,
            child: const ColoredBox(color: Color(0xFF123456)),
          ),
      ],
    );
  }
}

TreemapNode<String> _tree() => TreemapNode(
  key: 'root',
  label: 'Root',
  children: [
    TreemapNode(
      key: 'branch',
      label: 'Branch',
      children: [
        TreemapNode(key: 'a', label: 'Alpha', weight: 2),
        TreemapNode(key: 'b', label: 'Beta', weight: 1),
      ],
    ),
  ],
);

void main() {
  testWidgets('core chart renders only the explicitly supplied tile layer', (
    tester,
  ) async {
    final tiles = _RecordingTiles();
    final chart = TreemapChart<String>(
      data: TreemapData.fromTree(TreemapNormalizer.normalize(_tree())),
      tiles: tiles,
    );

    expect(chart.labels, isNull);
    expect(chart.tooltip, isNull);
    expect(chart.surrounding, isNull);
    expect(chart.semantics, isNull);
    expect(chart.transition, isNull);
    expect(chart.clipBehavior, Clip.none);
    expect(chart.layout.minimumWidth, 0);
    expect(chart.layout.minimumHeight, 0);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(width: 300, height: 200, child: chart),
        ),
      ),
    );

    expect(tiles.latest, isNotNull);
    expect(
      tiles.latest!.presentation.visibleLeafNodes.map(
        (node) => node.key.sourceKey,
      ),
      unorderedEquals(['a', 'b']),
    );
    expect(find.byType(ColoredBox), findsNWidgets(2));
    expect(find.text('Alpha'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('explicit no-op layer supports a geometry-only chart', (
    tester,
  ) async {
    TreemapGeometrySnapshot<String>? snapshot;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 300,
            height: 200,
            child: TreemapChart<String>(
              data: TreemapData.fromTree(TreemapNormalizer.normalize(_tree())),
              tiles: const TreemapNoopTileLayer(),
              onPresentationChanged: (presentation) =>
                  snapshot = presentation.targetSnapshot!,
            ),
          ),
        ),
      ),
    );

    expect(snapshot?.visibleNodes, isNotEmpty);
    expect(find.text('Alpha'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('widget labels accept arbitrary clipped widgets', (tester) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 300,
            height: 200,
            child: TreemapChart<String>(
              data: TreemapData.fromTree(TreemapNormalizer.normalize(_tree())),
              tiles: const TreemapNoopTileLayer(),
              labels: TreemapWidgetLabels(
                builder: (context, details, states) => CustomPaint(
                  key: ValueKey('custom-${details.key.sourceKey}'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('custom-a')), findsOneWidget);
    expect(find.byKey(const ValueKey('custom-b')), findsOneWidget);
    expect(find.byType(ClipRect), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('layout minimum dimensions reserve widget-label geometry', (
    tester,
  ) async {
    TreemapGeometrySnapshot<String>? snapshot;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 180,
              height: 80,
              child: TreemapChart<String>(
                data: TreemapData.fromTree(
                  TreemapNormalizer.normalize(
                    TreemapNode<String>(
                      key: 'root',
                      children: [
                        for (final entry in [70.0, 25.0, 3.0, 2.0].indexed)
                          TreemapNode(
                            key: 'leaf-${entry.$1}',
                            weight: entry.$2,
                          ),
                      ],
                    ),
                  ),
                ),
                tiles: const TreemapNoopTileLayer(),
                layout: TreemapLayoutConfig(
                  minimumWidth: 40,
                  minimumHeight: 30,
                  nodeStrategy: const TreemapNodeStrategy<String>.readable(),
                ),
                onPresentationChanged: (presentation) =>
                    snapshot = presentation.targetSnapshot!,
              ),
            ),
          ),
        ),
      ),
    );

    expect(snapshot!.nodes.any((node) => node.isAggregate), isTrue);
    expect(
      snapshot!.nodes.every(
        (node) => node.bounds.width >= 40 && node.bounds.height >= 30,
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });
}
