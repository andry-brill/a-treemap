import 'dart:io';

import 'package:any_treemap/src/painters/tile_painter.dart';
import 'package:flutter_test/flutter_test.dart';

// README example begins
import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/widgets.dart';

final root = TreemapNode<String>(
  key: 'products',
  label: 'Products',
  children: [
    TreemapNode(key: 'mobile', label: 'Mobile', weight: 55, color: 'mobile'),
    TreemapNode(key: 'web', label: 'Web', weight: 30, color: 'web'),
    TreemapNode(key: 'desktop', label: 'Desktop', weight: 15, color: 'desktop'),
  ],
);

final scale = TreemapColorScale.exact(const {
  'mobile': Color(0xFF3F51B5),
  'web': Color(0xFF5C6BC0),
  'desktop': Color(0xFF9FA8DA),
}, fallback: const Color(0xFF607D8B));

final data = TreemapNormalizer.prepare(root);
final appearance = TreemapAppearanceResolver<String>(colorScale: scale);

class ProductTreemap extends StatelessWidget {
  const ProductTreemap({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 640,
      height: 400,
      child: TreemapChart<String>(
        data: data,
        tiles: TreemapTiles(appearance: appearance),
        labels: TreemapCanvasLabels(),
        tooltip: TreemapTooltip(
          builder: (context, details) => Text(
            '${details.label}: ${details.weight}',
            style: const TextStyle(color: Color(0xFFFFFFFF)),
          ),
        ),
        layout: const TreemapLayoutConfig(
          innerSpacing: 3,
          outerPadding: TreemapInsets.all(8),
        ),
      ),
    );
  }
}
// README example ends

void main() {
  testWidgets(
    'the documented quick start compiles and reuses its prepared geometry',
    (tester) async {
      final readme = File('README.md')
          .readAsStringSync()
          .replaceAll('\r\n', '\n')
          .split('## Quick start')
          .last
          .split('```dart\n')[1]
          .split('\n```')
          .first;
      final compiled = File('test/quick_start_test.dart')
          .readAsStringSync()
          .replaceAll('\r\n', '\n')
          .split('// README example begins\n')[1]
          .split('\n// README example ends')[0];
      expect(compiled.trim(), readme.trim());
      Future<void> pump() async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(),
              child: ProductTreemap(),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      TreemapTilePainter<String> painter() => tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<TreemapTilePainter<String>>()
          .single;
      await pump();
      final first = painter().snapshot;
      await pump();
      expect(
        tester
            .widget<TreemapChart<String>>(find.byType(TreemapChart<String>))
            .data,
        same(data),
      );
      expect(painter().snapshot, same(first));
    },
  );
}
