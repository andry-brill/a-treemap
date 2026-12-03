import 'package:flutter/foundation.dart';
import 'package:any_treemap/any_treemap.dart';

import 'data.dart';
import 'location.dart';
import 'settings.dart';

enum HistoryIntent { push, replace }

class ShowcaseStore extends ChangeNotifier {
  ShowcaseStore({ShowcaseLocation? initial}) {
    final location = initial ?? decodeLocation(Uri(path: '/'));
    settings = location.settings;
    base = location.base;
    notice = location.notice;
  }
  late ShowcaseSettings settings;
  late Uri base;
  String? notice;
  int resetGeneration = 0;
  HistoryIntent historyIntent = HistoryIntent.replace;
  (Demo, int, DataCheck)? _dataKey;
  TreemapData<String>? _data;
  TreemapData<String> get data {
    final key = (
      settings.demo,
      settings.demo == Demo.sales ? settings.sales.period : 0,
      settings.checks.data,
    );
    if (_dataKey != key) {
      _data = TreemapNormalizer.prepare(
        applyDataCheck(demoSource(key.$1, period: key.$2), key.$3),
      );
      _dataKey = key;
    }
    return _data!;
  }

  ShowcaseLocation get location =>
      ShowcaseLocation(settings, base, notice: notice);
  void update(ShowcaseSettings value) {
    if (value.demo != settings.demo || value.checks != settings.checks) {
      resetGeneration++;
    }
    settings = value;
    historyIntent = HistoryIntent.push;
    notifyListeners();
  }

  void reset() {
    resetGeneration++;
    settings = ShowcaseSettings(demo: settings.demo);
    historyIntent = HistoryIntent.push;
    notifyListeners();
  }

  void restore(ShowcaseLocation location) {
    // Only the active demo is in a URL. Keep other session preferences.
    final incoming = location.settings;
    settings = incoming.copyWith(
      spending: incoming.demo == Demo.spending
          ? incoming.spending
          : settings.spending,
      sales: incoming.demo == Demo.sales ? incoming.sales : settings.sales,
      storage: incoming.demo == Demo.storage
          ? incoming.storage
          : settings.storage,
      screenshot: incoming.demo == Demo.screenshot
          ? incoming.screenshot
          : settings.screenshot,
    );
    base = location.base;
    notice = location.notice;
    resetGeneration++;
    historyIntent = HistoryIntent.replace;
    notifyListeners();
  }

  void dismissNotice() {
    notice = null;
    notifyListeners();
  }
}
