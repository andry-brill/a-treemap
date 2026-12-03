import 'package:material_ui/material_ui.dart';

import 'settings.dart';
import 'store.dart';

String optionLabel(Enum value) => switch (value) {
  SpendingLevels.one => '1 level',
  SpendingLevels.two => '2 levels',
  SpendingLevels.all => 'All levels',
  DataCheck.normal => 'Normal data',
  DataCheck.allZero => 'All zero',
  DataCheck.multipleIssues => 'Multiple issues',
  GrowthDomain.fixed => 'Fixed: −25% to +25%',
  GrowthDomain.global => 'Whole dataset',
  GrowthDomain.visible => 'Current view',
  LayoutAlgorithm.alternating => 'Alternating slice / dice',
  LayoutAlgorithm.binaryWeight => 'Binary by weight',
  LayoutAlgorithm.binaryCount => 'Binary by count',
  SortOrder.source => 'Source order',
  SmallItems.aggregate => 'Aggregate when readable',
  SmallItems.hide => 'Hide small items',
  SmallItems.show => 'Show all',
  ChartSizing.allocated => 'Inside allocated space',
  ChartSizing.square => 'Square plot + surroundings',
  ChartSizing.fixedHeight => 'Fixed plot height + surroundings',
  _ => '${value.name[0].toUpperCase()}${value.name.substring(1)}',
};

class DemoControls extends StatelessWidget {
  const DemoControls({super.key, required this.store});
  final ShowcaseStore store;
  @override
  Widget build(BuildContext context) {
    final s = store.settings, a = s.appearance, c = s.checks;
    void appearance(Appearance next) =>
        store.update(s.copyWith(appearance: next));
    void checks(Checks next) => store.update(s.copyWith(checks: next));
    final demoControls = switch (s.demo) {
      Demo.screenshot => [
        const Text(
          'The original blue/pink composition: paired opacity scales, '
          'rounded tiles, and small items grouped into Other. '
          'Use the breadcrumbs to navigate and Appearance to adjust the styling.',
        ),
      ],
      Demo.spending => [
        Choice(
          label: 'Visible levels',
          value: s.spending.levels,
          values: SpendingLevels.values,
          onChanged: (v) => store.update(
            s.copyWith(spending: s.spending.copyWith(levels: v)),
          ),
        ),
        Choice(
          label: 'Values',
          value: s.spending.values,
          values: ValueDisplay.values,
          onChanged: (v) => store.update(
            s.copyWith(spending: s.spending.copyWith(values: v)),
          ),
        ),
        Toggle(
          label: 'Center labels',
          value: s.spending.centered,
          onChanged: (v) => store.update(
            s.copyWith(spending: s.spending.copyWith(centered: v)),
          ),
        ),
        Toggle(
          label: 'Selection details',
          value: s.spending.selectionDetails,
          onChanged: (v) => store.update(
            s.copyWith(spending: s.spending.copyWith(selectionDetails: v)),
          ),
        ),
      ],
      Demo.sales => [
        Toggle(
          label: 'Q2 2026',
          value: s.sales.period == 1,
          onChanged: (v) => store.update(
            s.copyWith(sales: s.sales.copyWith(period: v ? 1 : 0)),
          ),
        ),
        Toggle(
          label: 'Banded colors',
          value: s.sales.banded,
          onChanged: (v) =>
              store.update(s.copyWith(sales: s.sales.copyWith(banded: v))),
        ),
        Choice(
          label: 'Growth scale',
          value: s.sales.domain,
          values: GrowthDomain.values,
          onChanged: (v) =>
              store.update(s.copyWith(sales: s.sales.copyWith(domain: v))),
        ),
        Toggle(
          label: 'Show product groups',
          value: s.sales.depth == 2,
          onChanged: (v) => store.update(
            s.copyWith(sales: s.sales.copyWith(depth: v ? 2 : 1)),
          ),
        ),
      ],
      Demo.storage => _storage(s),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ControlSection(
          title: '${optionLabel(s.demo)} settings',
          initiallyExpanded: true,
          children: [
            ...demoControls,
            Toggle(
              label: 'Animation',
              value: s.animate,
              onChanged: (value) => store.update(s.withAnimation(value)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ControlSection(
          title: 'Appearance',
          children: [
            Choice(
              label: 'Design',
              value: a.design,
              values: Design.values,
              onChanged: (v) => appearance(a.copyWith(design: v)),
            ),
            Toggle(
              label: 'Dark theme',
              value: a.dark,
              onChanged: (v) => appearance(a.copyWith(dark: v)),
            ),
            NumberControl(
              label: 'Chart padding',
              value: a.padding,
              max: 32,
              onChanged: (v) => appearance(a.copyWith(padding: v)),
            ),
            NumberControl(
              label: 'Tile gap',
              value: a.gap,
              max: 16,
              onChanged: (v) => appearance(a.copyWith(gap: v)),
            ),
            NumberControl(
              label: 'Corner radius',
              value: a.radius,
              max: 24,
              onChanged: (v) => appearance(a.copyWith(radius: v)),
            ),
            NumberControl(
              label: 'Label padding',
              value: a.labelPadding,
              max: 24,
              onChanged: (v) => appearance(a.copyWith(labelPadding: v)),
            ),
            NumberControl(
              label: 'Label size',
              value: a.labelSize,
              min: 10,
              max: 20,
              onChanged: (v) => appearance(a.copyWith(labelSize: v)),
            ),
            Toggle(
              label: 'Show labels',
              value: a.labels,
              onChanged: (v) => appearance(a.copyWith(labels: v)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ControlSection(
          title: c.active ? 'Checks · active' : 'Checks',
          children: [
            Choice(
              label: 'Data state',
              value: c.data,
              values: DataCheck.values,
              onChanged: (v) => checks(c.copyWith(data: v)),
            ),
            Toggle(
              label: 'Right-to-left',
              value: c.rtl,
              onChanged: (v) => checks(c.copyWith(rtl: v)),
            ),
            Toggle(
              label: '150% text',
              value: c.largeText,
              onChanged: (v) => checks(c.copyWith(largeText: v)),
            ),
            Toggle(
              label: 'Reduced motion',
              value: c.reducedMotion,
              onChanged: (v) => checks(c.copyWith(reducedMotion: v)),
            ),
            Toggle(
              label: '320px preview',
              value: c.narrow,
              onChanged: (v) => checks(c.copyWith(narrow: v)),
            ),
            if (c.active)
              TextButton(
                onPressed: () => checks(const Checks()),
                child: const Text('Clear checks'),
              ),
            if (store.data.issues.isNotEmpty)
              ExpansionTile(
                title: Text('${store.data.issues.length} data issues'),
                tilePadding: EdgeInsets.zero,
                children: [
                  for (final issue in store.data.issues)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: SelectableText(
                          '${issue.code.name} · ${issue.key ?? 'root'}\n${issue.message}\n${issue.correction}',
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  List<Widget> _storage(ShowcaseSettings s) {
    final o = s.storage;
    void change(StorageOptions next) => store.update(s.copyWith(storage: next));
    return [
      const ControlLabel('Layout'),
      Choice(
        label: 'Algorithm',
        value: o.algorithm,
        values: LayoutAlgorithm.values,
        onChanged: (v) => change(o.copyWith(algorithm: v)),
      ),
      Choice(
        label: 'Sort',
        value: o.sort,
        values: SortOrder.values,
        onChanged: (v) => change(o.copyWith(sort: v)),
      ),
      if (o.supportsAxis)
        Toggle(
          label: switch (o.algorithm) {
            LayoutAlgorithm.strip => 'Vertical flow',
            LayoutAlgorithm.alternating => 'Vertical axis at odd depths',
            _ => 'Vertical split for squares',
          },
          value: o.vertical,
          onChanged: (v) => change(o.copyWith(vertical: v)),
        ),
      const ControlLabel('Small items'),
      Choice(
        label: 'Handling',
        value: o.smallItems,
        values: SmallItems.values,
        onChanged: (v) => change(o.copyWith(smallItems: v)),
      ),
      NumberControl(
        label: 'Minimum width',
        value: o.minWidth,
        max: 120,
        onChanged: (v) => change(o.copyWith(minWidth: v)),
      ),
      NumberControl(
        label: 'Minimum height',
        value: o.minHeight,
        max: 80,
        onChanged: (v) => change(o.copyWith(minHeight: v)),
      ),
      const ControlLabel('Composition'),
      Choice(
        label: 'Sizing',
        value: o.sizing,
        values: ChartSizing.values,
        onChanged: (v) => change(o.copyWith(sizing: v)),
      ),
      if (o.sizing != ChartSizing.square)
        NumberControl(
          label: o.sizing == ChartSizing.allocated
              ? 'Allocated height'
              : 'Plot height',
          value: o.height,
          min: 240,
          max: 720,
          onChanged: (v) => change(o.copyWith(height: v)),
        ),
      Toggle(
        label: 'Hidden files in separate section',
        value: o.separateHidden,
        onChanged: (v) => change(o.copyWith(separateHidden: v)),
      ),
    ];
  }
}

class ControlSection extends StatelessWidget {
  const ControlSection({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
  });
  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      color: Theme.of(context).colorScheme.surface,
    ),
    child: ExpansionTile(
      key: PageStorageKey(title.split(' ·').first),
      initiallyExpanded: initiallyExpanded,
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: children,
    ),
  );
}

class ControlLabel extends StatelessWidget {
  const ControlLabel(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(label, style: Theme.of(context).textTheme.labelLarge),
    ),
  );
}

class Choice<T extends Enum> extends StatelessWidget {
  const Choice({
    super.key,
    required this.label,
    required this.value,
    required this.values,
    required this.onChanged,
  });
  final String label;
  final T value;
  final List<T> values;
  final ValueChanged<T> onChanged;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: DropdownButtonFormField<T>(
      key: ValueKey('$label-${value.name}'),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      items: [
        for (final v in values)
          DropdownMenuItem(
            value: v,
            child: Text(
              optionLabel(v),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    ),
  );
}

class Toggle extends StatelessWidget {
  const Toggle({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
    value: value,
    onChanged: onChanged,
  );
}

/// A drag is local until released: one completed browser-history entry per edit.
class NumberControl extends StatefulWidget {
  const NumberControl({
    super.key,
    required this.label,
    required this.value,
    this.min = 0,
    required this.max,
    required this.onChanged,
  });
  final String label;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  @override
  State<NumberControl> createState() => _NumberControlState();
}

class _NumberControlState extends State<NumberControl> {
  double? _draft;
  @override
  void didUpdateWidget(NumberControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    _draft = null;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              widget.label,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Text('${(_draft ?? widget.value).round()}'),
        ],
      ),
      Slider(
        value: _draft ?? widget.value,
        min: widget.min,
        max: widget.max,
        divisions: (widget.max - widget.min).round(),
        label: '${(_draft ?? widget.value).round()}',
        semanticFormatterCallback: (v) => '${widget.label}: ${v.round()}',
        onChanged: (v) => setState(() => _draft = v),
        onChangeEnd: (v) {
          setState(() => _draft = null);
          widget.onChanged(v);
        },
      ),
    ],
  );
}
