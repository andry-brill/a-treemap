import 'package:material_ui/material_ui.dart';

import 'showcase/location.dart';
import 'showcase/router.dart';
import 'showcase/store.dart';
import 'showcase/url_strategy_stub.dart'
    if (dart.library.js_interop) 'showcase/url_strategy_web.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  configureUrlStrategy();
  runApp(const TreemapExampleApp());
}

class TreemapExampleApp extends StatefulWidget {
  const TreemapExampleApp({
    super.key,
    this.store,
    this.initialUri,
    this.routeProvider,
  });
  final ShowcaseStore? store;
  final Uri? initialUri;
  final RouteInformationProvider? routeProvider;
  @override
  State<TreemapExampleApp> createState() => _TreemapExampleAppState();
}

class _TreemapExampleAppState extends State<TreemapExampleApp> {
  late final ShowcaseStore _store;
  late final ShowcaseRouterDelegate _delegate;
  late final RouteInformationProvider _provider;
  bool _dark = false;
  @override
  void initState() {
    super.initState();
    final initial =
        widget.initialUri ??
        Uri.parse(WidgetsBinding.instance.platformDispatcher.defaultRouteName);
    _store = widget.store ?? ShowcaseStore(initial: decodeLocation(initial));
    _dark = _store.settings.appearance.dark;
    _delegate = ShowcaseRouterDelegate(_store);
    _provider =
        widget.routeProvider ??
        ShowcaseRouteProvider(
          store: _store,
          initialRouteInformation: RouteInformation(
            uri:
                widget.initialUri ??
                (widget.store == null ? initial : _store.location.uri),
          ),
        );
    _store.addListener(_onThemeChanged);
  }

  void _onThemeChanged() {
    final next = _store.settings.appearance.dark;
    if (_dark != next && mounted) setState(() => _dark = next);
  }

  @override
  void dispose() {
    _store.removeListener(_onThemeChanged);
    _delegate.dispose();
    if (widget.routeProvider == null) {
      (_provider as ShowcaseRouteProvider).dispose();
    }
    if (widget.store == null) _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF5061A7),
      useMaterial3: true,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: const Color(0xFFF3F5FA),
    ),
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Inter',
      scaffoldBackgroundColor: const Color(0xFF11151E),
      colorSchemeSeed: const Color(0xFF5061A7),
      useMaterial3: true,
    ),
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    routeInformationProvider: _provider,
    routeInformationParser: const ShowcaseRouteParser(),
    routerDelegate: _delegate,
  );
}
