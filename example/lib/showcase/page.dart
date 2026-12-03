import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'controls.dart';
import 'demo_card.dart';
import 'settings.dart';
import 'store.dart';

class ShowcasePage extends StatelessWidget {
  const ShowcasePage({super.key, required this.store});
  final ShowcaseStore store;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final s = store.settings;
      return Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, bounds) {
              final desktop = bounds.maxWidth >= 1000;
              return SingleChildScrollView(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1440),
                    child: Padding(
                      padding: EdgeInsets.all(bounds.maxWidth < 600 ? 12 : 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 16,
                            runSpacing: 12,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Treemap',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Make room for the bigger picture.',
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 4,
                                children: [
                                  TextButton.icon(
                                    onPressed: () async {
                                      final uri = Uri.base.resolveUri(
                                        store.location.uri,
                                      );
                                      await Clipboard.setData(
                                        ClipboardData(text: '$uri'),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              const SnackBar(
                                                content: Text('Link copied'),
                                              ),
                                            );
                                      }
                                    },
                                    icon: const Icon(Icons.link, size: 18),
                                    label: const Text('Copy link'),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => showDialog<void>(
                                      context: context,
                                      builder: (_) =>
                                          SourceDialog(demo: s.demo),
                                    ),
                                    icon: const Icon(Icons.code, size: 18),
                                    label: const Text('View code'),
                                  ),
                                  TextButton(
                                    onPressed: store.reset,
                                    child: const Text('Reset all'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final demo in Demo.values)
                                ChoiceChip(
                                  label: Text(optionLabel(demo)),
                                  selected: s.demo == demo,
                                  showCheckmark: false,
                                  onSelected: (_) {
                                    if (s.demo != demo) {
                                      store.update(s.copyWith(demo: demo));
                                    }
                                  },
                                ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (store.notice case final notice?)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: Text(notice)),
                                  IconButton(
                                    onPressed: store.dismissNotice,
                                    tooltip: 'Dismiss notice',
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                            ),
                          if (s.checks.active)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 12,
                                children: [
                                  const Text('Checks active'),
                                  TextButton(
                                    onPressed: () => store.update(
                                      s.copyWith(checks: const Checks()),
                                    ),
                                    child: const Text('Clear checks'),
                                  ),
                                ],
                              ),
                            ),
                          if (desktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _preview(s)),
                                const SizedBox(width: 24),
                                SizedBox(
                                  width: 300,
                                  child: DemoControls(store: store),
                                ),
                              ],
                            )
                          else ...[
                            _preview(s),
                            const SizedBox(height: 20),
                            ControlSection(
                              title: 'Customize this demo',
                              children: [DemoControls(store: store)],
                            ),
                          ],
                          const SizedBox(height: 20),
                          Text(
                            'any_treemap · Flutter',
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
  Widget _preview(ShowcaseSettings settings) => LayoutBuilder(
    builder: (context, bounds) => Align(
      alignment: Alignment.topCenter,
      child: SizedBox(
        width: settings.checks.narrow
            ? math.min(320, bounds.maxWidth)
            : bounds.maxWidth,
        child: RepaintBoundary(
          key: const ValueKey('demo-image'),
          child: DemoCard(
            key: ValueKey('${settings.demo.name}-${store.resetGeneration}'),
            settings: settings,
            data: store.data,
          ),
        ),
      ),
    ),
  );
}

class SourceDialog extends StatefulWidget {
  const SourceDialog({super.key, required this.demo});
  final Demo demo;
  @override
  State<SourceDialog> createState() => _SourceDialogState();
}

class _SourceDialogState extends State<SourceDialog> {
  late String _file = 'lib/showcase/${widget.demo.name}.dart';
  late Future<String> _source = rootBundle.loadString(_file);
  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 960, maxHeight: 720),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Demo source',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  tooltip: 'Close source',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'The actual composition and its helpers. Use Copy link to share your current settings.',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButton<String>(
              value: _file,
              isExpanded: true,
              items: [
                for (final file in [
                  'lib/showcase/${widget.demo.name}.dart',
                  'lib/showcase/chart_parts.dart',
                  'lib/showcase/data.dart',
                  'lib/showcase/settings.dart',
                  'lib/showcase/demo_card.dart',
                  'lib/recipes/material.dart',
                  'lib/recipes/cupertino.dart',
                ])
                  DropdownMenuItem(value: file, child: Text(file)),
              ],
              onChanged: (file) {
                if (file != null) {
                  setState(() {
                    _file = file;
                    _source = rootBundle.loadString(file);
                  });
                }
              },
            ),
            const SizedBox(height: 12),
            Expanded(
              child: FutureBuilder<String>(
                future: _source,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text(
                      'Source could not be loaded. See example/lib/showcase in the repository.',
                    );
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  return SingleChildScrollView(
                    child: SelectableText(
                      snapshot.data!,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
