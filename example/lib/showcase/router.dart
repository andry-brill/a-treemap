import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'location.dart';
import 'page.dart';
import 'store.dart';

class ShowcaseRouteParser extends RouteInformationParser<ShowcaseLocation> {
  const ShowcaseRouteParser();
  @override
  Future<ShowcaseLocation> parseRouteInformation(
    RouteInformation routeInformation,
  ) => SynchronousFuture(decodeLocation(routeInformation.uri));
  @override
  RouteInformation restoreRouteInformation(ShowcaseLocation configuration) =>
      RouteInformation(uri: configuration.uri);
}

class ShowcaseRouteProvider extends PlatformRouteInformationProvider {
  ShowcaseRouteProvider({
    required super.initialRouteInformation,
    required this.store,
  });
  final ShowcaseStore store;
  @override
  void routerReportsNewRouteInformation(
    RouteInformation routeInformation, {
    RouteInformationReportingType type = RouteInformationReportingType.none,
  }) {
    final intent = store.historyIntent;
    store.historyIntent = HistoryIntent.replace;
    super.routerReportsNewRouteInformation(
      routeInformation,
      type: intent == HistoryIntent.push
          ? RouteInformationReportingType.navigate
          : RouteInformationReportingType.neglect,
    );
  }
}

class ShowcaseRouterDelegate extends RouterDelegate<ShowcaseLocation>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<ShowcaseLocation> {
  ShowcaseRouterDelegate(this.store) {
    store.addListener(notifyListeners);
  }
  final ShowcaseStore store;
  @override
  final navigatorKey = GlobalKey<NavigatorState>();
  @override
  ShowcaseLocation get currentConfiguration => store.location;
  @override
  Future<void> setNewRoutePath(ShowcaseLocation configuration) {
    store.restore(configuration);
    return SynchronousFuture(null);
  }

  @override
  Widget build(BuildContext context) => Navigator(
    key: navigatorKey,
    pages: [
      MaterialPage<void>(
        key: const ValueKey('showcase'),
        child: ShowcasePage(store: store),
      ),
    ],
    onDidRemovePage: (_) {},
  );
  @override
  void dispose() {
    store.removeListener(notifyListeners);
    super.dispose();
  }
}
