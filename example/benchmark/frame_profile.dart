// Dedicated profile target. The showcase routes and datasets stay independent.
import 'dart:convert';
import 'dart:js_interop';

import 'package:any_treemap/any_treemap.dart';
import 'package:flutter/widgets.dart';

@JS('treemapProfileCommand')
external set _command(JSFunction callback);
@JS('treemapProfileProjection')
external set _projection(JSFunction callback);

TreemapData<int> fixture(int revision) => TreemapNormalizer.prepare(
  TreemapNode<int>(
    key: -1,
    children: [
      for (var group = 0; group < 10; group++)
        TreemapNode(
          key: -2 - group,
          children: [
            for (var i = 0; i < 100; i++)
              TreemapNode(
                key: group * 100 + i,
                label: 'Item $i',
                weight: ((i * 17 + revision) % 97 + 1).toDouble(),
              ),
          ],
        ),
    ],
  ),
);

String measureProjection() {
  var root = TreemapNode<int>(key: 1000, weight: 1);
  for (var i = 999; i >= 0; i--) {
    root = TreemapNode(key: i, children: [root]);
  }
  final data = TreemapNormalizer.prepare(root);
  final target = TreemapLayoutEngine<int>().layout(
    tree: data.tree!,
    viewport: const TreemapBounds.fromLTWH(0, 0, 900, 600),
  );
  final samples = <int>[];
  for (var i = -10; i < 50; i++) {
    final snapshot = TreemapGeometrySnapshot<int>(
      viewport: target.viewport,
      nodes: target.nodes,
      path: target.path,
      focusKey: target.focusKey,
    );
    final timer = Stopwatch()..start();
    final state = TreemapPresentationState.fromData(
      data: data,
      targetSnapshot: snapshot,
    );
    timer.stop();
    if (state.details.length != 1000) throw StateError('Unexpected depth');
    if (i >= 0) samples.add(timer.elapsedMicroseconds);
  }
  return jsonEncode(samples);
}

void main() {
  WidgetsFlutterBinding.ensureInitialized().ensureSemantics();
  runApp(
    const Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(data: MediaQueryData(), child: _Profile()),
    ),
  );
}

class _Profile extends StatefulWidget {
  const _Profile();
  @override
  State<_Profile> createState() => _ProfileState();
}

class _ProfileState extends State<_Profile> {
  final controller = TreemapController<int>();
  final appearance = TreemapAppearanceResolver<int>(
    colorScale: TreemapColorScale.categorical(const [
      Color(0xff4568ab),
      Color(0xff208a79),
    ], fallback: const Color(0xff446688)),
  );
  var revision = 0;
  late var data = fixture(revision);
  var narrow = false, widgets = false;
  @override
  void initState() {
    super.initState();
    _projection = (() => measureProjection().toJS).toJS;
    _command = ((JSString name) {
      switch (name.toDart) {
        case 'resize':
          setState(() => narrow = !narrow);
        case 'update':
          setState(() => data = fixture(++revision));
        case 'drill':
          controller.zoomTo(-2);
        case 'reset':
          controller.reset();
        case 'widgets':
          setState(() => widgets = true);
        case 'canvas':
          setState(() => widgets = false);
      }
    }).toJS;
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: narrow ? 680 : 900,
      height: 600,
      child: DefaultTextStyle(
        style: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 10,
          color: Color(0xffffffff),
        ),
        child: TreemapChart<int>(
          data: data,
          tiles: TreemapTiles(appearance: appearance),
          controller: controller,
          semantics: const TreemapSemantics<int>(),
          transition: TreemapTransitions.standard,
          labels: widgets
              ? TreemapWidgetLabels<int>(
                  builder: (_, d, s) => Text(d.label ?? '', maxLines: 1),
                )
              : TreemapCanvasLabels<int>(
                  config: const TreemapLabelConfig<int>(
                    showValue: false,
                    titleStyle: TextStyle(fontFamily: 'Inter', fontSize: 10),
                  ),
                ),
        ),
      ),
    ),
  );
}
