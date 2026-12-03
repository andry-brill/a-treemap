import 'package:any_treemap/any_treemap.dart';
import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import 'data.dart';
import 'sales.dart';
import 'screenshot.dart';
import 'settings.dart';
import 'spending.dart';
import 'storage.dart';

class DemoCard extends StatefulWidget {
  const DemoCard({super.key, required this.settings, required this.data});
  final ShowcaseSettings settings;
  final TreemapData<String> data;
  @override
  State<DemoCard> createState() => _DemoCardState();
}

class _DemoCardState extends State<DemoCard> {
  final _controller = TreemapController<String>();
  final _chartKey = GlobalKey();
  @override
  void initState() {
    super.initState();
    if (widget.settings.demo == Demo.screenshot && widget.data.tree != null) {
      _controller.synchronize(widget.data.tree!, notify: false);
      _controller.zoomTo('screenshot-level-2');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings, data = widget.data;
    final a = s.appearance, checks = s.checks;
    final tree = data.tree;
    final total = tree == null ? null : tree.totals[tree.root.key]!;
    final (title, subtitle, metricLabel) = switch (s.demo) {
      Demo.screenshot => ('Screenshot', '', ''),
      Demo.spending => (
        'Monthly spending',
        'A clear view of where your money goes.',
        'This month · USD',
      ),
      Demo.sales => (
        'Sales performance',
        'Explore revenue by region and product.',
        '${s.sales.period == 0 ? 'Q1' : 'Q2'} 2026 · USD',
      ),
      Demo.storage => (
        'Team storage',
        'Find the files taking up space on your drive.',
        '120 files · 6 folders',
      ),
    };
    Widget content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 24,
        vertical: s.demo == Demo.screenshot ? 20 : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (s.demo != Demo.screenshot)
            Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metricLabel,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(height: 16),
                  Text(
                    total == null
                        ? '—'
                        : s.demo == Demo.storage
                        ? bytes(total)
                        : money(total),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      letterSpacing: -1,
                    ),
                  ),
                ],
              ),
            ),
          switch (s.demo) {
            Demo.screenshot => screenshotChart(
              data,
              _controller,
              a,
              chartKey: _chartKey,
              animate: s.screenshot.animate,
            ),
            Demo.spending => spendingChart(
              data,
              _controller,
              a,
              s.spending,
              chartKey: _chartKey,
            ),
            Demo.sales => salesChart(
              data,
              _controller,
              a,
              s.sales,
              chartKey: _chartKey,
            ),
            Demo.storage => storageChart(
              data,
              _controller,
              a,
              s.storage,
              chartKey: _chartKey,
            ),
          },
          if (s.demo != Demo.screenshot)
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 20),
              child: Text(
                'Illustrative data',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
    content = cupertino.CupertinoTheme(
      data: cupertino.CupertinoThemeData(
        brightness: a.dark ? Brightness.dark : Brightness.light,
        primaryColor: const Color(0xFF355CDE),
        textTheme: const cupertino.CupertinoTextThemeData(
          textStyle: TextStyle(
            fontFamily: 'Inter',
            fontSize: 14,
            decoration: TextDecoration.none,
          ),
        ),
      ),
      child: content,
    );
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: checks.largeText
            ? const TextScaler.linear(1.5)
            : MediaQuery.textScalerOf(context),
        disableAnimations:
            checks.reducedMotion || MediaQuery.disableAnimationsOf(context),
      ),
      child: Directionality(
        textDirection: checks.rtl ? TextDirection.rtl : TextDirection.ltr,
        child: DefaultTextStyle.merge(
          style: const TextStyle(decoration: TextDecoration.none),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant
                    .withValues(alpha: .6),
              ),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
