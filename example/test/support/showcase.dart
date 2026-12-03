import 'package:any_treemap/any_treemap.dart';
import 'package:any_treemap/src/painters/tile_painter.dart';
import 'package:any_treemap_example/showcase/demo_card.dart';
import 'package:any_treemap_example/showcase/settings.dart';
import 'package:any_treemap_example/showcase/store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> loadShowcaseFont() async {
  final loader = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
  await loader.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final cupertino = FontLoader('CupertinoIcons')
    ..addFont(
      rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
    );
  await cupertino.load();
}

Future<void> pumpDemo(
  WidgetTester tester,
  ShowcaseSettings settings, {
  double width = 800,
  Key? cardKey,
}) async {
  await tester.binding.setSurfaceSize(Size(width, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final store = ShowcaseStore()..update(settings);
  final data = store.data;
  store.dispose();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        fontFamily: 'Inter',
        colorSchemeSeed: const Color(0xFF5061A7),
        brightness: settings.appearance.dark
            ? Brightness.dark
            : Brightness.light,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: RepaintBoundary(
            key: const ValueKey('golden'),
            child: DemoCard(key: cardKey, settings: settings, data: data),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

TreemapChart<String> chartOf(WidgetTester tester) =>
    tester.widget<TreemapChart<String>>(find.byType(TreemapChart<String>));
TreemapTilePainter<String> tilesOf(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((w) => w.painter)
    .whereType<TreemapTilePainter<String>>()
    .single;
