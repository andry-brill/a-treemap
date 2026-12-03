import 'package:flutter/widgets.dart';

import '../controller.dart';
import 'hidden_items_state.dart';

/// Builds application-owned content for source items omitted from the plot.
typedef TreemapHiddenItemsBuilder<K> = Widget Function(
  BuildContext context,
  TreemapHiddenItemsState<K> hidden,
);

/// Listens to a chart's hidden sources without reserving space in its viewport.
/// Place this widget anywhere in the application. When empty it occupies no
/// space and does not invoke [builder]. The caller owns [controller].
final class TreemapHiddenItems<K> extends StatelessWidget {
  const TreemapHiddenItems({
    super.key,
    required this.controller,
    required this.builder,
  });

  final TreemapController<K> controller;
  final TreemapHiddenItemsBuilder<K> builder;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TreemapHiddenItemsState<K>>(
        valueListenable: controller.hiddenItems,
        builder: (context, hidden, _) =>
            hidden.isEmpty ? const SizedBox.shrink() : builder(context, hidden),
      );
}
