import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'hidden_items_state.dart';

/// Internal binding for content built by the chart's surrounding composition.
class HiddenItemsScope<K>
    extends InheritedNotifier<ValueListenable<TreemapHiddenItemsState<K>>> {
  const HiddenItemsScope({
    super.key,
    required super.notifier,
    required super.child,
  });

  static TreemapHiddenItemsState<K> of<K>(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<HiddenItemsScope<K>>();
    if (scope == null) {
      throw FlutterError(
        'Hidden-items surrounding content requires a TreemapChart ancestor. '
        'Use TreemapHiddenItems(controller: ..., builder: ...) outside a chart.',
      );
    }
    return scope.notifier!.value;
  }
}
