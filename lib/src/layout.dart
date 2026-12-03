import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

part 'layout/layout_request.dart';
part 'layout/node_strategy.dart';
part 'layout/layout_strategy.dart';

const _unspecifiedVisibleDepth = Object();

/// Determines the sibling order supplied to a layout algorithm.
enum TreemapSortPolicy {
  /// Retains the order from the source hierarchy.
  sourceOrder,

  /// Orders siblings from the smallest weight to the largest.
  ascending,

  /// Orders siblings from the largest weight to the smallest.
  descending,

  /// Uses the comparator supplied by [TreemapLayoutRule.comparator].
  custom,
}

/// Selects the corner from which an algorithm starts placing nodes.
enum TreemapLayoutDirection {
  /// Starts at the top-left corner.
  topLeft,

  /// Starts at the top-right corner.
  topRight,

  /// Starts at the bottom-left corner.
  bottomLeft,

  /// Starts at the bottom-right corner.
  bottomRight,
}

typedef TreemapNodeComparator<K> = int Function(
  TreemapNode<K> a,
  TreemapNode<K> b,
);

typedef TreemapLayoutRuleResolver<K> = TreemapLayoutRule<K>? Function(
  TreemapLayoutContext<K> context,
);

/// Describes optional layout choices that can inherit from another rule.
final class TreemapLayoutRule<K> {
  const TreemapLayoutRule({
    this.sort,
    this.comparator,
    this.direction,
    this.strategy,
  });

  final TreemapSortPolicy? sort;
  final TreemapNodeComparator<K>? comparator;
  final TreemapLayoutDirection? direction;
  final TreemapLayoutStrategy<K>? strategy;

  TreemapResolvedLayoutRule<K> resolve([
    TreemapResolvedLayoutRule<K>? fallback,
  ]) {
    final base = fallback ?? TreemapResolvedLayoutRule<K>.defaults();
    return TreemapResolvedLayoutRule<K>(
      sort: sort ?? base.sort,
      comparator: comparator ?? base.comparator,
      direction: direction ?? base.direction,
      strategy: strategy ?? base.strategy,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TreemapLayoutRule<K> &&
      sort == other.sort &&
      identical(comparator, other.comparator) &&
      direction == other.direction &&
      strategy == other.strategy;
  @override
  int get hashCode => Object.hash(sort, comparator, direction, strategy);
}

/// Contains the complete, non-null layout choices used by the engine.
final class TreemapResolvedLayoutRule<K> {
  const TreemapResolvedLayoutRule({
    required this.sort,
    required this.direction,
    this.comparator,
    required this.strategy,
  });

  factory TreemapResolvedLayoutRule.defaults() => TreemapResolvedLayoutRule<K>(
    strategy: TreemapLayoutStrategy<K>.squarified(),
    sort: TreemapSortPolicy.descending,
    direction: TreemapLayoutDirection.topLeft,
  );

  final TreemapSortPolicy sort;
  final TreemapNodeComparator<K>? comparator;
  final TreemapLayoutDirection direction;
  final TreemapLayoutStrategy<K> strategy;
}

/// Supplies branch-specific state to a layout-rule resolver.
final class TreemapLayoutContext<K> {
  TreemapLayoutContext({
    required this.parent,
    required Iterable<TreemapNode<K>> children,
    required this.childDepth,
    required this.bounds,
    required this.focusKey,
    required this.inheritedRule,
  }) : children = List.unmodifiable(children);

  final TreemapNode<K> parent;
  final List<TreemapNode<K>> children;
  final int childDepth;
  final TreemapBounds bounds;
  final TreemapKey<K>? focusKey;
  final TreemapResolvedLayoutRule<K> inheritedRule;
}

/// Resolves layout rules by root, depth, parent key, and callback.
final class TreemapLayoutPolicy<K> {
  const TreemapLayoutPolicy({
    this._rootRule,
    this.byChildDepth = const {},
    this.byParentKey = const {},
    this.resolver,
    this.inheritResolvedRule = true,
  });

  final TreemapLayoutRule<K>? _rootRule;
  TreemapLayoutRule<K> get rootRule => _rootRule ?? TreemapLayoutRule<K>();
  final Map<int, TreemapLayoutRule<K>> byChildDepth;
  final Map<K, TreemapLayoutRule<K>> byParentKey;
  final TreemapLayoutRuleResolver<K>? resolver;
  final bool inheritResolvedRule;

  TreemapResolvedLayoutRule<K> resolve(TreemapLayoutContext<K> context) {
    var resolved = inheritResolvedRule
        ? context.inheritedRule
        : rootRule.resolve();
    resolved = (byChildDepth[context.childDepth] ?? TreemapLayoutRule<K>())
        .resolve(resolved);
    resolved = (byParentKey[context.parent.key] ?? TreemapLayoutRule<K>())
        .resolve(resolved);
    resolved = (resolver?.call(context) ?? TreemapLayoutRule<K>()).resolve(
      resolved,
    );
    return resolved;
  }

  @override
  bool operator ==(Object other) =>
      other is TreemapLayoutPolicy<K> &&
      rootRule == other.rootRule &&
      _mapsEqual(byChildDepth, other.byChildDepth) &&
      _mapsEqual(byParentKey, other.byParentKey) &&
      identical(resolver, other.resolver) &&
      inheritResolvedRule == other.inheritResolvedRule;
  @override
  int get hashCode => Object.hash(
    rootRule,
    Object.hashAllUnordered(
      byChildDepth.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    Object.hashAllUnordered(
      byParentKey.entries.map((e) => Object.hash(e.key, e.value)),
    ),
    resolver,
    inheritResolvedRule,
  );
}

/// Configures geometry, visible depth, minimum-node handling, and rule resolution.
final class TreemapLayoutConfig<K> {
  const TreemapLayoutConfig({
    this._policy,
    this.outerPadding = TreemapInsets.zero,
    this.levelPadding = TreemapInsets.zero,
    this.innerSpacing = 0,
    this.maxVisibleDepth,
    this.minimumWidth = 0,
    this.minimumHeight = 0,
    this.minimumArea = 0,
    this._nodeStrategy,
  });

  final TreemapLayoutPolicy<K>? _policy;
  TreemapLayoutPolicy<K> get policy => _policy ?? TreemapLayoutPolicy<K>();
  final TreemapInsets outerPadding;
  final TreemapInsets levelPadding;
  final double innerSpacing;

  /// Maximum number of hierarchy levels below the current focus to lay out.
  ///
  /// Null shows every level. A positive value of 1 shows immediate children;
  /// 2 also shows grandchildren. The limit restarts when the focus changes,
  /// including when revealing an aggregate. Branches at the limit retain
  /// their source children and full descendant weight for drill-down.
  /// Geometry depths and depth-based layout rules remain absolute.
  final int? maxVisibleDepth;

  /// Global minimum visible width and height for a node.
  ///
  /// Built-in strategies evaluate final dimensions after spacing. Custom
  /// strategies can inspect these thresholds through their context.
  final double minimumWidth;
  final double minimumHeight;
  final double minimumArea;
  final TreemapNodeStrategy<K>? _nodeStrategy;

  /// Decides which siblings are individual, aggregated, or hidden.
  TreemapNodeStrategy<K> get nodeStrategy =>
      _nodeStrategy ?? TreemapNodeStrategy<K>.showAll();

  /// Copies this configuration, preserving omitted values.
  ///
  /// Pass an int or null for [maxVisibleDepth]. Explicit null restores
  /// unlimited depth; omitting it preserves the current limit.
  TreemapLayoutConfig<K> copyWith({
    TreemapLayoutPolicy<K>? policy,
    TreemapInsets? outerPadding,
    TreemapInsets? levelPadding,
    double? innerSpacing,
    Object? maxVisibleDepth = _unspecifiedVisibleDepth,
    double? minimumWidth,
    double? minimumHeight,
    double? minimumArea,
    TreemapNodeStrategy<K>? nodeStrategy,
  }) {
    return TreemapLayoutConfig<K>(
      policy: policy ?? this.policy,
      outerPadding: outerPadding ?? this.outerPadding,
      levelPadding: levelPadding ?? this.levelPadding,
      innerSpacing: innerSpacing ?? this.innerSpacing,
      maxVisibleDepth: identical(maxVisibleDepth, _unspecifiedVisibleDepth)
          ? this.maxVisibleDepth
          : maxVisibleDepth as int?,
      minimumWidth: minimumWidth ?? this.minimumWidth,
      minimumHeight: minimumHeight ?? this.minimumHeight,
      minimumArea: minimumArea ?? this.minimumArea,
      nodeStrategy: nodeStrategy ?? this.nodeStrategy,
    );
  }

  void validate() {
    if (maxVisibleDepth != null && maxVisibleDepth! < 1) {
      throw const TreemapLayoutException(
        'maxVisibleDepth must be null or greater than zero.',
      );
    }
    final values = {
      'innerSpacing': innerSpacing,
      'minimumWidth': minimumWidth,
      'minimumHeight': minimumHeight,
      'minimumArea': minimumArea,
    };
    for (final entry in values.entries) {
      if (!entry.value.isFinite || entry.value < 0) {
        throw TreemapLayoutException(
          '${entry.key} must be finite and greater than or equal to zero.',
        );
      }
    }
    if (!outerPadding.isFinite ||
        !outerPadding.isNonNegative ||
        !levelPadding.isFinite ||
        !levelPadding.isNonNegative) {
      throw const TreemapLayoutException(
        'Padding must contain finite, non-negative values.',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is TreemapLayoutConfig<K> &&
      policy == other.policy &&
      outerPadding == other.outerPadding &&
      levelPadding == other.levelPadding &&
      innerSpacing == other.innerSpacing &&
      maxVisibleDepth == other.maxVisibleDepth &&
      minimumWidth == other.minimumWidth &&
      minimumHeight == other.minimumHeight &&
      minimumArea == other.minimumArea &&
      nodeStrategy == other.nodeStrategy;
  @override
  int get hashCode => Object.hash(
    policy,
    outerPadding,
    levelPadding,
    innerSpacing,
    maxVisibleDepth,
    minimumWidth,
    minimumHeight,
    minimumArea,
    nodeStrategy,
  );

  @override
  String toString() =>
      'TreemapLayoutConfig(spacing: $innerSpacing, padding: $outerPadding, '
      'maxVisibleDepth: $maxVisibleDepth, '
      'minimum: ${minimumWidth}x$minimumHeight/$minimumArea, '
      'nodeStrategy: $nodeStrategy)';
}

/// Reports invalid layout configuration or geometry that cannot be resolved.
final class TreemapLayoutException implements Exception {
  const TreemapLayoutException(this.message);
  final String message;
  @override
  String toString() => 'TreemapLayoutException: $message';
}

/// Identifies the source or generated aggregate branch to lay out as the root.
final class TreemapFocus<K> {
  TreemapFocus.source(K key)
    : key = TreemapKey<K>.source(key),
      aggregateMembers = const [],
      path = const [];

  TreemapFocus.aggregate({
    required this.key,
    required Iterable<TreemapNode<K>> members,
    required Iterable<TreemapPathEntry<K>> path,
  }) : aggregateMembers = List.unmodifiable(members),
       path = List.unmodifiable(path);

  final TreemapKey<K> key;
  final List<TreemapNode<K>> aggregateMembers;
  final List<TreemapPathEntry<K>> path;
}

/// Adapts a source or generated node for an immediate-children strategy.
final class TreemapLayoutItem<K> {
  const TreemapLayoutItem({
    required this.key,
    required this.weight,
    required this.sourceIndex,
    this.node,
  });

  final TreemapKey<K> key;
  final TreemapNode<K>? node;
  final double weight;
  final int sourceIndex;
}

/// Immutable sibling input shared by built-in and custom layout strategies.
/// Previous geometry is the committed target, never another tentative preview.
final class TreemapStrategyInput<K> {
  TreemapStrategyInput({
    required Iterable<TreemapLayoutItem<K>> items,
    required this.bounds,
    required this.childDepth,
    this.previous,
    this.direction = TreemapLayoutDirection.topLeft,
    this.parentKey,
  }) : items = List.unmodifiable(items);

  final List<TreemapLayoutItem<K>> items;
  final TreemapBounds bounds;
  final int childDepth;
  final TreemapGeometrySnapshot<K>? previous;
  final TreemapLayoutDirection direction;
  final TreemapKey<K>? parentKey;
}

/// Converts validated hierarchical data into an immutable geometry snapshot.
final class TreemapLayoutEngine<K> {
  int _revision = 0;

  TreemapGeometrySnapshot<K> layout({
    required TreemapNormalizedTree<K> tree,
    required TreemapBounds viewport,
    TreemapLayoutConfig<K>? config,
    TreemapFocus<K>? focus,
    TreemapGeometrySnapshot<K>? previous,
  }) => TreemapLayoutRequest<K>(
    tree: tree,
    viewport: viewport,
    config: config,
    focus: focus,
    previous: previous,
  ).execute(this);

  TreemapGeometrySnapshot<K> _layout(
    TreemapLayoutRequest<K> request,
    int revision,
  ) {
    final TreemapLayoutRequest<K>(
      :tree,
      :viewport,
      :config,
      :focus,
      :previous,
      :parentHeaderHeight,
    ) = request;
    if (parentHeaderHeight != null &&
        (!parentHeaderHeight.isFinite || parentHeaderHeight < 0)) {
      throw const TreemapLayoutException(
        'Resolved parent header height must be finite and non-negative.',
      );
    }
    final effectiveConfig = config ?? TreemapLayoutConfig<K>();
    effectiveConfig.validate();
    if (!viewport.isFinite || viewport.width < 0 || viewport.height < 0) {
      throw const TreemapLayoutException(
        'Viewport coordinates and dimensions must be finite and non-negative.',
      );
    }
    final resolvedFocus = _resolveFocus(tree, focus);
    final contentBounds = viewport.inset(effectiveConfig.outerPadding);
    final nodes = <TreemapGeometryNode<K>>[];
    final hidden = <TreemapHiddenItem<K>>[];
    final defaultRule = effectiveConfig.policy.rootRule.resolve();
    final stack = <_LayoutWork<K>>[
      _LayoutWork(
        parent: resolvedFocus.parent,
        children: resolvedFocus.children,
        bounds: contentBounds,
        parentGeometryKey: null,
        childDepth: resolvedFocus.childDepth,
        inheritedRule: defaultRule,
      ),
    ];

    while (stack.isNotEmpty) {
      final work = stack.removeLast();
      if (work.children.isEmpty) continue;
      final context = TreemapLayoutContext<K>(
        parent: work.parent,
        children: work.children,
        childDepth: work.childDepth,
        bounds: work.bounds,
        focusKey: resolvedFocus.key,
        inheritedRule: work.inheritedRule,
      );
      final rule = effectiveConfig.policy.resolve(context);
      final partition = _partition(
        parent: work.parent,
        children: work.children,
        bounds: work.bounds,
        depth: work.childDepth,
        rule: rule,
        config: effectiveConfig,
        totals: tree.totals,
        previous: previous,
        parentGeometryKey: work.parentGeometryKey,
        focusKey: resolvedFocus.key,
        isAggregateFocus:
            work.parentGeometryKey == null && resolvedFocus.key.isAggregate,
      );

      for (final node in partition.hidden) {
        hidden.add(
          TreemapHiddenItem(
            node: node,
            weight: tree.totals[node.key]!,
            path: tree
                .pathTo(node.key)
                .map(
                  (ancestor) => TreemapPathEntry(
                    key: TreemapKey.source(ancestor.key),
                    label: ancestor.label,
                    depth: tree.depths[ancestor.key]!,
                  ),
                ),
          ),
        );
      }

      final visibleDepth = work.childDepth - resolvedFocus.childDepth + 1;
      final canExpand =
          effectiveConfig.maxVisibleDepth == null ||
          visibleDepth < effectiveConfig.maxVisibleDepth!;
      final childBounds = <TreemapKey<K>, TreemapBounds>{};
      for (final item in partition.items) {
        final bounds = partition.bounds[item.key] ?? TreemapBounds.zero();
        final aggregate = partition.aggregates[item.key];
        TreemapBounds? headerBounds;
        if (canExpand && item.node?.children.isNotEmpty == true) {
          var content = bounds.inset(effectiveConfig.levelPadding);
          final requestedHeight = parentHeaderHeight;
          if (requestedHeight != null) {
            final height = math.min(requestedHeight, content.height);
            headerBounds = TreemapBounds.fromLTWH(
              content.left,
              content.top,
              content.width,
              height,
            );
            content = TreemapBounds.fromLTWH(
              content.left,
              content.top + height,
              content.width,
              content.height - height,
            );
          }
          childBounds[item.key] = content;
        }
        final geometry = TreemapGeometryNode<K>(
          key: item.key,
          node: item.node,
          bounds: bounds,
          headerBounds: headerBounds,
          weight: item.weight,
          depth: work.childDepth,
          kind: aggregate == null
              ? TreemapGeometryKind.source
              : TreemapGeometryKind.aggregate,
          label: aggregate == null ? item.node?.label : null,
          parentKey: work.parentGeometryKey,
          opacity: bounds.isEmpty ? 0 : 1,
          aggregateMembers: aggregate ?? const [],
        );
        nodes.add(geometry);
      }

      if (!canExpand) continue;
      for (final item in partition.items.reversed) {
        final node = item.node;
        final bounds = childBounds[item.key];
        if (node == null || node.children.isEmpty || bounds == null) continue;
        stack.add(
          _LayoutWork(
            parent: node,
            children: node.children,
            bounds: bounds,
            parentGeometryKey: item.key,
            childDepth: work.childDepth + 1,
            inheritedRule: rule,
          ),
        );
      }
    }

    // Normalize reporting order independently of geometry sorting.
    if (hidden.length > 1) {
      final sourceOrder = {
        for (final entry in tree.nodes.keys.indexed) entry.$2: entry.$1,
      };
      hidden.sort(
        (a, b) => sourceOrder[a.node.key]!.compareTo(sourceOrder[b.node.key]!),
      );
    }
    final snapshot = TreemapGeometrySnapshot<K>(
      viewport: viewport,
      nodes: nodes,
      hiddenItems: hidden,
      path: resolvedFocus.path,
      focusKey: resolvedFocus.key,
      hasLogicalOrder: true,
      revision: revision,
    );
    final issue = TreemapGeometryDiagnostics.firstIssue(snapshot);
    if (issue != null) {
      throw TreemapLayoutException(
        'Generated invalid geometry: ${issue.message}',
      );
    }
    return snapshot;
  }

  Future<TreemapGeometrySnapshot<K>> layoutAsync({
    required TreemapNormalizedTree<K> tree,
    required TreemapBounds viewport,
    TreemapLayoutConfig<K>? config,
    TreemapFocus<K>? focus,
    TreemapGeometrySnapshot<K>? previous,
    bool fallbackToSynchronous = true,
  }) => TreemapLayoutRequest<K>(
    tree: tree,
    viewport: viewport,
    config: config,
    focus: focus,
    previous: previous,
  ).executeAsync(this, fallbackToSynchronous: fallbackToSynchronous);

  _ResolvedFocus<K> _resolveFocus(
    TreemapNormalizedTree<K> tree,
    TreemapFocus<K>? focus,
  ) {
    if (focus?.key.isAggregate == true && focus!.aggregateMembers.isNotEmpty) {
      final path = focus.path.isEmpty
          ? [
              TreemapPathEntry<K>(
                key: TreemapKey.source(tree.root.key),
                label: tree.root.label,
                depth: 0,
              ),
              TreemapPathEntry<K>(key: focus.key, depth: 1),
            ]
          : focus.path;
      return _ResolvedFocus(
        key: focus.key,
        // The generated focus contains a subset of source siblings. Preserve
        // their real parent so parent-key rules and strategy callbacks keep
        // the same branch context when opening Other.
        parent:
            tree.nodes[tree.parents[focus.aggregateMembers.first.key]] ??
            tree.root,
        children: focus.aggregateMembers,
        childDepth: path.last.depth + 1,
        path: path,
      );
    }

    final requested = focus?.key.sourceKey;
    final node = requested == null
        ? tree.root
        : tree.nodes[requested] ?? tree.root;
    final sourcePath = tree.pathTo(node.key);
    final path = List<TreemapPathEntry<K>>.unmodifiable(
      sourcePath.indexed.map(
        (entry) => TreemapPathEntry(
          key: TreemapKey.source(entry.$2.key),
          label: entry.$2.label,
          depth: entry.$1,
        ),
      ),
    );
    return _ResolvedFocus(
      key: TreemapKey.source(node.key),
      parent: node,
      children: node.children,
      childDepth: tree.depths[node.key]! + 1,
      path: path,
    );
  }

  _PartitionResult<K> _partition({
    required TreemapNode<K> parent,
    required List<TreemapNode<K>> children,
    required TreemapBounds bounds,
    required int depth,
    required TreemapResolvedLayoutRule<K> rule,
    required TreemapLayoutConfig<K> config,
    required Map<K, double> totals,
    required TreemapGeometrySnapshot<K>? previous,
    required TreemapKey<K>? parentGeometryKey,
    required bool isAggregateFocus,
    required TreemapKey<K> focusKey,
  }) {
    var sources = _sort([
      for (final entry in children.indexed)
        TreemapLayoutItem<K>(
          key: TreemapKey.source(entry.$2.key),
          node: entry.$2,
          weight: totals[entry.$2.key] ?? entry.$2.weight,
          sourceIndex: entry.$1,
        ),
    ], rule);
    final strategy = rule.strategy;
    if (strategy is TreemapLayoutOrdering<K>) {
      final ordered = (strategy as TreemapLayoutOrdering<K>).orderItems(
        TreemapStrategyInput<K>(
          items: sources,
          direction: rule.direction,
          parentKey: TreemapKey.source(parent.key),
          bounds: bounds,
          childDepth: depth,
          previous: previous,
        ),
      );
      final originals = {for (final item in sources) item.key: item};
      if (ordered.length != sources.length ||
          ordered.map((item) => item.key).toSet().length != sources.length ||
          ordered.any((item) => !identical(originals[item.key], item))) {
        throw const TreemapLayoutException(
          'Layout ordering must return a permutation of the original item instances.',
        );
      }
      sources = List.of(ordered);
    }
    var previewCount = 0;
    (String, TreemapNodePreview<K>)? initial, latest;
    TreemapNodePreview<K> preview(
      Map<TreemapKey<K>, TreemapNodeDisposition> decisions,
    ) {
      if (decisions.length != sources.length ||
          sources.any((item) => !decisions.containsKey(item.key))) {
        throw const TreemapLayoutException(
          'Node decisions must cover exactly the source siblings.',
        );
      }
      final signature = sources
          .map((item) => decisions[item.key]!.index)
          .join();
      if (initial?.$1 == signature) return initial!.$2;
      if (latest?.$1 == signature) return latest!.$2;
      previewCount++;
      final grouped = sources
          .where(
            (item) => decisions[item.key] == TreemapNodeDisposition.aggregate,
          )
          .toList();
      if (grouped.length == 1) {
        throw const TreemapLayoutException(
          'An aggregate requires at least two source siblings.',
        );
      }
      final items = sources
          .where((item) => decisions[item.key] == TreemapNodeDisposition.show)
          .toList();
      final aggregates = <TreemapKey<K>, List<TreemapNode<K>>>{};
      if (grouped.isNotEmpty) {
        // Membership identity is independent of placement order.
        grouped.sort((a, b) => a.sourceIndex.compareTo(b.sourceIndex));
        final members = grouped.map((item) => item.node!).toList();
        final key = TreemapKey<K>.aggregate(
          aggregateParent: TreemapKey.source(parent.key),
          memberKeys: members.map((node) => node.key),
        );
        items.add(
          TreemapLayoutItem<K>(
            key: key,
            weight: grouped.fold<double>(0, (sum, item) => sum + item.weight),
            sourceIndex: grouped.first.sourceIndex,
          ),
        );
        aggregates[key] = members;
      }
      final raw = bounds.isEmpty
          ? {
              for (final item in items)
                item.key: TreemapBounds.fromLTWH(bounds.left, bounds.top, 0, 0),
            }
          : _layoutItems(
              items,
              bounds,
              depth,
              rule,
              previous,
              TreemapKey.source(parent.key),
            );
      if (raw.length != items.length ||
          items.any((item) => !raw.containsKey(item.key))) {
        throw const TreemapLayoutException(
          'A layout strategy must return exactly the candidate keys.',
        );
      }
      // Validate before clamping so invalid custom geometry is not concealed.
      List<TreemapGeometryNode<K>> geometry(
        Map<TreemapKey<K>, TreemapBounds> rectangles,
      ) => [
        for (final item in items)
          TreemapGeometryNode<K>(
            key: item.key,
            node: item.node,
            bounds: rectangles[item.key]!,
            weight: item.weight,
            depth: depth,
            kind: item.node == null
                ? TreemapGeometryKind.aggregate
                : TreemapGeometryKind.source,
            label: item.node?.label,
            parentKey: null,
            opacity: rectangles[item.key]!.isEmpty ? 0 : 1,
            aggregateMembers: aggregates[item.key] ?? const [],
          ),
      ];
      if (rule.strategy is! _BuiltinLayout<K>) {
        final issue = TreemapGeometryDiagnostics.firstIssue(
          TreemapGeometrySnapshot<K>(
            viewport: bounds,
            nodes: geometry(raw),
            path: const [],
            focusKey: null,
          ),
        );
        if (issue != null) {
          throw TreemapLayoutException(
            'Generated invalid preview geometry: ${issue.message}',
          );
        }
      }
      final adjusted = {
        for (final entry in raw.entries)
          entry.key: _applySpacing(
            entry.value,
            bounds,
            config.innerSpacing,
          ).clampTo(bounds),
      };
      final hidden = sources
          .where((item) => decisions[item.key] == TreemapNodeDisposition.hide)
          .map((item) => item.node!)
          .toList();
      final result = TreemapNodePreview<K>._(
        geometry(adjusted),
        !(isAggregateFocus && grouped.length == sources.length),
        _PartitionResult(items, adjusted, aggregates, hidden),
      );
      latest = (signature, result);
      initial ??= latest;
      return result;
    }

    if (config.nodeStrategy is _ShowAllNodes<K> &&
        (bounds.isEmpty || sources.every((item) => item.weight <= 0))) {
      return _PartitionResult(const [], const {}, const {}, const []);
    }
    final context = TreemapNodeStrategyContext<K>._(
      items: sources,
      bounds: bounds,
      parent: parent,
      childDepth: depth,
      focusKey: focusKey,
      minimumWidth: config.minimumWidth,
      minimumHeight: config.minimumHeight,
      minimumArea: config.minimumArea,
      splitVertically: switch (strategy) {
        _SliceLayout<K>() => true,
        _DiceLayout<K>() => false,
        _AlternatingLayout<K>() =>
          depth.isEven == (strategy.axis == TreemapAxis.horizontal),
        _ => null,
      },
      proportional: rule.strategy is TreemapProportionalLayoutStrategy<K>,
      preview: preview,
      countPreviews: () => previewCount,
    );
    final result = preview(config.nodeStrategy.resolve(context));
    if (!result.makesNavigationProgress) {
      throw const TreemapLayoutException(
        'A revealed aggregate cannot recreate its complete membership.',
      );
    }
    return result._partition;
  }

  List<TreemapLayoutItem<K>> _sort(
    List<TreemapLayoutItem<K>> source,
    TreemapResolvedLayoutRule<K> rule,
  ) {
    final result = List<TreemapLayoutItem<K>>.of(source);
    int compare(TreemapLayoutItem<K> a, TreemapLayoutItem<K> b) {
      var value = switch (rule.sort) {
        TreemapSortPolicy.sourceOrder => a.sourceIndex.compareTo(b.sourceIndex),
        TreemapSortPolicy.ascending => a.weight.compareTo(b.weight),
        TreemapSortPolicy.descending => b.weight.compareTo(a.weight),
        TreemapSortPolicy.custom => rule.comparator!(a.node!, b.node!),
      };
      if (value == 0) value = a.key.toString().compareTo(b.key.toString());
      return value;
    }

    if (rule.sort == TreemapSortPolicy.custom && rule.comparator == null) {
      throw const TreemapLayoutException(
        'TreemapSortPolicy.custom requires a comparator.',
      );
    }
    result.sort(compare);
    return result;
  }

  Map<TreemapKey<K>, TreemapBounds> _layoutItems(
    List<TreemapLayoutItem<K>> items,
    TreemapBounds bounds,
    int depth,
    TreemapResolvedLayoutRule<K> rule,
    TreemapGeometrySnapshot<K>? previous,
    TreemapKey<K> parentKey,
  ) {
    if (items.isEmpty) return const {};
    final output = rule.strategy.layout(
      TreemapStrategyInput<K>(
        items: items,
        bounds: bounds,
        childDepth: depth,
        previous: previous,
        parentKey: parentKey,
        direction: rule.direction,
      ),
    );
    return {
      for (final entry in output.entries)
        entry.key: _mirror(entry.value, bounds, rule.direction),
    };
  }

  TreemapBounds _mirror(
    TreemapBounds value,
    TreemapBounds parent,
    TreemapLayoutDirection direction,
  ) {
    final mirrorX =
        direction == TreemapLayoutDirection.topRight ||
        direction == TreemapLayoutDirection.bottomRight;
    final mirrorY =
        direction == TreemapLayoutDirection.bottomLeft ||
        direction == TreemapLayoutDirection.bottomRight;
    return TreemapBounds.fromLTWH(
      mirrorX ? parent.right - (value.right - parent.left) : value.left,
      mirrorY ? parent.bottom - (value.bottom - parent.top) : value.top,
      value.width,
      value.height,
    );
  }

  TreemapBounds _applySpacing(
    TreemapBounds value,
    TreemapBounds parent,
    double spacing,
  ) {
    if (spacing <= 0 || value.isEmpty) return value;
    final half = spacing / 2;
    // Squarified arithmetic can leave an edge infinitesimally inside its
    // parent. Treating that edge as internal would create a visible half-gap.
    final edgeTolerance =
        math.max(1.0, math.max(parent.width, parent.height)) * 1e-9;
    final left = value.left <= parent.left + edgeTolerance
        ? parent.left
        : value.left + half;
    final top = value.top <= parent.top + edgeTolerance
        ? parent.top
        : value.top + half;
    final right = value.right >= parent.right - edgeTolerance
        ? parent.right
        : value.right - half;
    final bottom = value.bottom >= parent.bottom - edgeTolerance
        ? parent.bottom
        : value.bottom - half;
    return TreemapBounds.fromLTWH(
      left,
      top,
      math.max(0, right - left),
      math.max(0, bottom - top),
    );
  }
}

/// Captures one pending branch in the engine's iterative traversal.
final class _LayoutWork<K> {
  const _LayoutWork({
    required this.parent,
    required this.children,
    required this.bounds,
    required this.parentGeometryKey,
    required this.childDepth,
    required this.inheritedRule,
  });

  final TreemapNode<K> parent;
  final List<TreemapNode<K>> children;
  final TreemapBounds bounds;
  final TreemapKey<K>? parentGeometryKey;
  final int childDepth;
  final TreemapResolvedLayoutRule<K> inheritedRule;
}

/// Groups the items, rectangles, and aggregate membership from one partition.
final class _PartitionResult<K> {
  const _PartitionResult(this.items, this.bounds, this.aggregates, this.hidden);
  final List<TreemapLayoutItem<K>> items;
  final Map<TreemapKey<K>, TreemapBounds> bounds;
  final Map<TreemapKey<K>, List<TreemapNode<K>>> aggregates;
  final List<TreemapNode<K>> hidden;
}

/// Holds the normalized branch and path selected as the current layout focus.
final class _ResolvedFocus<K> {
  const _ResolvedFocus({
    required this.key,
    required this.parent,
    required this.children,
    required this.childDepth,
    required this.path,
  });
  final TreemapKey<K> key;
  final TreemapNode<K> parent;
  final List<TreemapNode<K>> children;
  final int childDepth;
  final List<TreemapPathEntry<K>> path;
}

bool _mapsEqual<K, V>(Map<K, V> a, Map<K, V> b) =>
    a.length == b.length &&
    a.entries.every(
      (entry) => b.containsKey(entry.key) && b[entry.key] == entry.value,
    );
