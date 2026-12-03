import 'dart:collection';

/// Identifies either a caller-owned node or a collision-free generated node.
final class TreemapKey<K> {
  const TreemapKey.source(this.sourceKey)
    : aggregateParent = null,
      _membership = null;

  TreemapKey.aggregate({
    required TreemapKey<K> aggregateParent,
    required Iterable<K> memberKeys,
  }) : sourceKey = null,
       aggregateParent = aggregateParent,
       _membership = _Membership(memberKeys) {
    if (!aggregateParent.isSource || _membership!.keys.length < 2) {
      throw ArgumentError(
        'An aggregate requires a source parent and at least two distinct members.',
      );
    }
  }

  final K? sourceKey;
  final TreemapKey<K>? aggregateParent;
  final _Membership<K>? _membership;
  Set<K> get memberKeys => _membership?.keys ?? const {};
  bool get isSource => _membership == null;
  bool get isAggregate => !isSource;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TreemapKey<Object?> &&
          isSource == other.isSource &&
          sourceKey == other.sourceKey &&
          aggregateParent == other.aggregateParent &&
          (isSource ||
              (memberKeys.length == other.memberKeys.length &&
                  other.memberKeys.containsAll(memberKeys)));

  @override
  int get hashCode =>
      Object.hash(sourceKey, aggregateParent, _membership?.hash);

  @override
  String toString() => isSource
      ? 'TreemapKey.source($sourceKey)'
      : 'TreemapKey.aggregate(parent: $aggregateParent, members: $memberKeys)';
}

final class _Membership<K> {
  _Membership(Iterable<K> source) : keys = Set.unmodifiable(source);
  final Set<K> keys;
  late final int hash = Object.hashAllUnordered(keys);
}

/// Immutable caller-owned hierarchy input.
final class TreemapNode<K> {
  /// Creates one immutable node in the caller-owned hierarchy.
  TreemapNode({
    required this.key,
    this.weight = 0,
    this.label,
    this.valueLabel,
    this.semanticLabel,
    this.color,
    this.data,
    Iterable<TreemapNode<K>> children = const [],
  }) : children = List.unmodifiable(children);

  /// Stable identity used for indexing, navigation, selection, and visual
  /// state.
  ///
  /// Keys must be non-null and globally unique within the hierarchy. Unlike
  /// [label], a key is application data and does not need to be human-readable.
  final K key;

  /// Non-negative finite value that determines a leaf node's relative area.
  ///
  /// For a branch, layout uses the sum of descendant leaf weights instead of
  /// this stored value. Use [valueLabel] when the displayed value should differ
  /// from the numeric weight.
  final double weight;

  /// Optional human-readable title used by built-in labels, breadcrumbs, and
  /// other visual presentation.
  ///
  /// This does not identify the node; [key] is used for identity and state.
  final String? label;

  /// Optional preformatted value shown by the built-in canvas label layer.
  ///
  /// This affects only displayed text. It does not change layout, which uses
  /// [weight], or the default accessibility value, which is derived from the
  /// resolved numeric weight.
  final String? valueLabel;

  /// Optional accessibility label announced for this node by the standard
  /// semantics layer.
  ///
  /// This can be more descriptive than [label] and has no visual or layout
  /// effect. When absent, the semantics layer falls back to [label] or [key].
  final String? semanticLabel;

  /// Optional direct Flutter `Color` or input for a color scale.
  ///
  /// The treemap core does not interpret this value. The included appearance
  /// resolver uses a Flutter `Color` directly, passes any other non-null value
  /// to its configured color scale, and uses [weight] when this is null.
  final Object? color;

  /// Optional opaque application payload retained with the node.
  ///
  /// The treemap does not interpret this value. Builders and callbacks can
  /// access it through the node in their `TreemapNodeDetails`.
  final Object? data;

  /// Immutable direct descendants that define hierarchy and navigation.
  ///
  /// An empty list makes this a leaf. For a branch, descendant leaf weights
  /// determine its effective layout weight; the constructor defensively copies
  /// this iterable into an unmodifiable list.
  final List<TreemapNode<K>> children;

  /// Whether this node has no [children].
  bool get isLeaf => children.isEmpty;

  /// Builds an immutable hierarchy by grouping flat [records] through [levels].
  static TreemapNode<K2> fromRecords<T, K2>({
    required K2 rootKey,
    required Iterable<T> records,
    required TreemapRecordMapper<T, K2> leafKey,
    required TreemapRecordMapper<T, double> weight,
    required List<TreemapRecordLevel<T, K2>> levels,
    TreemapRecordMapper<T, String?>? leafLabel,
    TreemapRecordMapper<T, String?>? leafValueLabel,
    TreemapRecordMapper<T, String?>? leafSemanticLabel,
    TreemapRecordMapper<T, Object?>? leafColor,
    TreemapRecordMapper<T, Object?>? leafData,
    String? rootLabel,
  }) {
    final source = List<T>.unmodifiable(records);

    List<TreemapNode<K2>> buildLevel(List<T> values, int levelIndex) {
      if (levelIndex >= levels.length) {
        return List.unmodifiable(
          values.map(
            (record) => TreemapNode<K2>(
              key: leafKey(record),
              weight: weight(record),
              label: leafLabel?.call(record),
              valueLabel: leafValueLabel?.call(record),
              semanticLabel: leafSemanticLabel?.call(record),
              color: leafColor?.call(record),
              data: leafData?.call(record) ?? record,
            ),
          ),
        );
      }

      final level = levels[levelIndex];
      final groups = <K2, List<T>>{};
      for (final record in values) {
        groups.putIfAbsent(level.key(record), () => <T>[]).add(record);
      }
      return List.unmodifiable(
        groups.entries.map((entry) {
          final first = entry.value.first;
          return TreemapNode<K2>(
            key: entry.key,
            label: level.label?.call(first),
            semanticLabel: level.semanticLabel?.call(first),
            color: level.color?.call(first),
            children: buildLevel(entry.value, levelIndex + 1),
          );
        }),
      );
    }

    return TreemapNode<K2>(
      key: rootKey,
      label: rootLabel,
      children: buildLevel(source, 0),
    );
  }

  TreemapNode<K> copyWith({
    K? key,
    double? weight,
    String? label,
    String? valueLabel,
    String? semanticLabel,
    Object? color,
    Object? data,
    Iterable<TreemapNode<K>>? children,
  }) {
    return TreemapNode<K>(
      key: key ?? this.key,
      weight: weight ?? this.weight,
      label: label ?? this.label,
      valueLabel: valueLabel ?? this.valueLabel,
      semanticLabel: semanticLabel ?? this.semanticLabel,
      color: color ?? this.color,
      data: data ?? this.data,
      children: children ?? this.children,
    );
  }

  @override
  String toString() =>
      'TreemapNode(key: $key, weight: $weight, children: ${children.length})';
}

typedef TreemapRecordMapper<T, R> = R Function(T record);

/// Describes one grouping level used by [TreemapNode.fromRecords].
final class TreemapRecordLevel<T, K> {
  const TreemapRecordLevel({
    required this.key,
    this.label,
    this.semanticLabel,
    this.color,
  });

  final TreemapRecordMapper<T, K> key;
  final TreemapRecordMapper<T, String?>? label;
  final TreemapRecordMapper<T, String?>? semanticLabel;
  final TreemapRecordMapper<T, Object?>? color;
}

/// Categorizes source-data and chart-presentation issues.
enum TreemapValidationCode {
  /// The container has no source items to plot.
  empty(isSevere: false),

  /// Source items exist, but all contributing weights are zero.
  allZero(isSevere: false),

  /// Positive-weight items exist, but the current layout hides every tile.
  /// Derived after layout; never emitted by data normalization.
  allItemsHidden(isSevere: false),

  /// A key is null at runtime or is an empty string.
  emptyKey(isSevere: true),

  /// The same key occurs more than once in the hierarchy.
  duplicateKey(isSevere: true),

  /// A node instance occurs more than once and would form a cycle or alias.
  cycle(isSevere: true),

  /// A weight is negative or not finite.
  invalidWeight(isSevere: true),

  /// Finite child totals add up to an unrepresentable branch total.
  weightTotalOverflow(isSevere: true);

  const TreemapValidationCode({required this.isSevere});
  final bool isSevere;
}

/// Describes one data or presentation issue and its suggested correction.
final class TreemapValidationIssue<K> {
  const TreemapValidationIssue({
    required this.code,
    required this.message,
    required this.correction,
    this.key,
  });

  final TreemapValidationCode code;
  bool get isSevere => code.isSevere;
  final K? key;
  final String message;
  final String correction;

  @override
  String toString() =>
      '${code.name}${key == null ? '' : ' ($key)'}: '
      '$message Correction: $correction';
}

/// Collects all hierarchy validation issues found during normalization.
final class TreemapValidationException<K> implements Exception {
  TreemapValidationException(Iterable<TreemapValidationIssue<K>> issues)
    : issues = List.unmodifiable(issues);

  final List<TreemapValidationIssue<K>> issues;

  @override
  String toString() =>
      'TreemapValidationException:\n${issues.map((issue) => '- $issue').join('\n')}';
}

/// Prepared chart input. A valid tree and fatal issues are mutually exclusive.
/// Prepare once when source data changes, then share with chart consumers.
final class TreemapData<K> {
  TreemapData._(this.tree, Iterable<TreemapValidationIssue<K>> issues)
    : issues = List.unmodifiable(issues);

  /// Wraps a previously validated tree and derives empty/all-zero diagnostics.
  factory TreemapData.fromTree(TreemapNormalizedTree<K> tree) =>
      TreemapData._(tree, _emptyDataIssues(tree, tree.root));

  /// Creates unusable input with all detected problems, retaining their order.
  factory TreemapData.invalid(Iterable<TreemapValidationIssue<K>> issues) {
    final values = List<TreemapValidationIssue<K>>.unmodifiable(issues);
    if (!values.any((issue) => issue.isSevere)) {
      throw ArgumentError.value(
        issues,
        'issues',
        'At least one severe issue is required.',
      );
    }
    return TreemapData._(null, values);
  }

  final TreemapNormalizedTree<K>? tree;
  final List<TreemapValidationIssue<K>> issues;
  bool get hasSevereIssues => tree == null;
  late final List<TreemapValidationIssue<K>> severeIssues = List.unmodifiable(
    issues.where((issue) => issue.isSevere),
  );
  late final List<TreemapValidationIssue<K>> nonSevereIssues =
      List.unmodifiable(issues.where((issue) => !issue.isSevere));

  /// Data conditions at a source focus; never classifies layout omissions.
  /// The original dataset diagnostics remain unchanged when navigating.
  List<TreemapValidationIssue<K>> issuesAt(K? focusKey) {
    final source = tree;
    if (source == null || focusKey == null || focusKey == source.root.key) {
      return issues;
    }
    final node = source.nodes[focusKey];
    return node == null
        ? issues
        : List.unmodifiable(_emptyDataIssues(source, node));
  }
}

List<TreemapValidationIssue<K>> _emptyDataIssues<K>(
  TreemapNormalizedTree<K> tree,
  TreemapNode<K> node,
) {
  final code = node.children.isEmpty
      ? TreemapValidationCode.empty
      : tree.totals[node.key] == 0
      ? TreemapValidationCode.allZero
      : null;
  if (code == null) return const [];
  return [
    TreemapValidationIssue(
      code: code,
      key: node.key,
      message: code == TreemapValidationCode.empty
          ? 'There are no source items to plot.'
          : 'All contributing weights are zero.',
      correction: code == TreemapValidationCode.empty
          ? 'Add source items to display tiles.'
          : 'Provide positive weights when proportional tiles are needed.',
    ),
  ];
}

/// Validated, indexed, derived tree data used by the pure layout engine.
final class TreemapNormalizedTree<K> {
  TreemapNormalizedTree._({
    required this.root,
    required Map<K, TreemapNode<K>> nodes,
    required Map<K, K?> parents,
    required Map<K, int> depths,
    required Map<K, double> totals,
    required this.globalColorDomain,
  }) : nodes = UnmodifiableMapView(nodes),
       parents = UnmodifiableMapView(parents),
       depths = UnmodifiableMapView(depths),
       totals = UnmodifiableMapView(totals);

  final TreemapNode<K> root;
  final Map<K, TreemapNode<K>> nodes;
  final Map<K, K?> parents;
  final Map<K, int> depths;
  final Map<K, double> totals;

  /// Finite numeric color extrema beneath the container root. Source colors
  /// override normalized descendant weights. Prepared once with this tree.
  final (double, double)? globalColorDomain;

  List<TreemapNode<K>> pathTo(K key) {
    if (!nodes.containsKey(key)) return const [];
    final reversed = <TreemapNode<K>>[];
    K? cursor = key;
    while (cursor != null) {
      final node = nodes[cursor];
      if (node == null) break;
      reversed.add(node);
      cursor = parents[cursor];
    }
    return List.unmodifiable(reversed.reversed);
  }

  @override
  String toString() =>
      'TreemapNormalizedTree(root: ${root.key}, nodes: ${nodes.length}, '
      'depth: ${depths.values.fold<int>(0, (a, b) => a > b ? a : b)})';
}

/// Controls whether preparation removes branches with exactly one child.
enum TreemapSingleChildPolicy {
  /// Retains every source branch.
  preserve,

  /// Replaces non-root single-child branches with their children.
  ///
  /// Repeated chains collapse. Children retain their own identity and metadata;
  /// removed parents are absent from the prepared hierarchy and its indexes.
  promote,
}

/// Validates, prepares and indexes an immutable hierarchy for layout access.
abstract final class TreemapNormalizer {
  /// Returns expected validation failures as data; unrelated errors still throw.
  static TreemapData<K> prepare<K>(
    TreemapNode<K> root, {
    TreemapSingleChildPolicy singleChildPolicy =
        TreemapSingleChildPolicy.preserve,
  }) {
    try {
      return TreemapData.fromTree(
        normalize(root, singleChildPolicy: singleChildPolicy),
      );
    } on TreemapValidationException<K> catch (error) {
      return TreemapData.invalid(error.issues);
    }
  }

  /// Validates the complete input before applying [singleChildPolicy].
  ///
  /// Promotion preserves the container root and sibling order. Parent metadata
  /// is discarded, including colors; all indexes and domains describe only the
  /// resulting hierarchy. The caller-owned input is never mutated.
  static TreemapNormalizedTree<K> normalize<K>(
    TreemapNode<K> root, {
    TreemapSingleChildPolicy singleChildPolicy =
        TreemapSingleChildPolicy.preserve,
  }) {
    final issues = <TreemapValidationIssue<K>>[];
    final sourceNodes = <K, TreemapNode<K>>{};
    final identities = HashSet<TreemapNode<K>>.identity();
    final stack = [root];

    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      if (!identities.add(node)) {
        issues.add(
          TreemapValidationIssue<K>(
            code: TreemapValidationCode.cycle,
            key: node.key,
            message: 'The same node instance occurs more than once.',
            correction: 'Build an acyclic tree with one node instance per key.',
          ),
        );
        continue;
      }
      if (node.key == null ||
          (node.key is String && (node.key as String).trim().isEmpty)) {
        issues.add(
          TreemapValidationIssue<K>(
            code: TreemapValidationCode.emptyKey,
            key: node.key,
            message: 'A node key is null or an empty string.',
            correction: 'Supply a stable, non-empty key for every node.',
          ),
        );
      }
      if (sourceNodes.containsKey(node.key)) {
        issues.add(
          TreemapValidationIssue<K>(
            code: TreemapValidationCode.duplicateKey,
            key: node.key,
            message: 'The key occurs more than once in the hierarchy.',
            correction: 'Use globally unique opaque keys.',
          ),
        );
      }
      if (!node.weight.isFinite || node.weight < 0) {
        issues.add(
          TreemapValidationIssue<K>(
            code: TreemapValidationCode.invalidWeight,
            key: node.key,
            message: 'Weight ${node.weight} is negative or non-finite.',
            correction: 'Use a finite weight greater than or equal to zero.',
          ),
        );
      }

      sourceNodes[node.key] = node;
      stack.addAll(node.children.reversed);
    }

    if (issues.isNotEmpty) throw TreemapValidationException<K>(issues);
    if (singleChildPolicy == TreemapSingleChildPolicy.promote) {
      final promoted = <K, TreemapNode<K>>{};
      // Reverse preorder visits every child before its parent without recursion.
      for (final node in sourceNodes.values.toList().reversed) {
        if (!identical(node, root) && node.children.length == 1) {
          promoted[node.key] = promoted[node.children.single.key]!;
          continue;
        }
        final children = [
          for (final child in node.children) promoted[child.key]!,
        ];
        final changed = node.children.indexed.any(
          (entry) => !identical(entry.$2, children[entry.$1]),
        );
        promoted[node.key] = changed ? node.copyWith(children: children) : node;
      }
      root = promoted[root.key]!;
    }

    final nodes = <K, TreemapNode<K>>{};
    final parents = <K, K?>{};
    final depths = <K, int>{};
    final totals = <K, double>{};
    final pending =
        <({TreemapNode<K> node, K? parent, int depth, bool visited})>[
          (node: root, parent: null, depth: 0, visited: false),
        ];
    while (pending.isNotEmpty) {
      final frame = pending.removeLast();
      if (frame.visited) {
        totals[frame.node.key] = frame.node.children.isEmpty
            ? frame.node.weight
            : frame.node.children.fold<double>(
                0,
                (sum, child) => sum + totals[child.key]!,
              );
        if (!totals[frame.node.key]!.isFinite) {
          issues.add(
            TreemapValidationIssue<K>(
              code: TreemapValidationCode.weightTotalOverflow,
              key: frame.node.key,
              message:
                  'The sum of child weights exceeds the finite double range.',
              correction:
                  'Express the entire hierarchy in smaller weight units.',
            ),
          );
        }
        continue;
      }
      nodes[frame.node.key] = frame.node;
      parents[frame.node.key] = frame.parent;
      depths[frame.node.key] = frame.depth;
      pending.add((
        node: frame.node,
        parent: frame.parent,
        depth: frame.depth,
        visited: true,
      ));
      for (final child in frame.node.children.reversed) {
        pending.add((
          node: child,
          parent: frame.node.key,
          depth: frame.depth + 1,
          visited: false,
        ));
      }
    }
    if (issues.isNotEmpty) throw TreemapValidationException<K>(issues);
    double? minimum;
    double? maximum;
    for (final node in nodes.values) {
      if (node.key == root.key) continue;
      final input = node.color ?? totals[node.key];
      if (input is! num || !input.isFinite) continue;
      final value = input.toDouble();
      if (minimum == null || value < minimum) minimum = value;
      if (maximum == null || value > maximum) maximum = value;
    }
    return TreemapNormalizedTree<K>._(
      root: root,
      nodes: nodes,
      parents: parents,
      depths: depths,
      totals: totals,
      globalColorDomain: minimum == null ? null : (minimum, maximum!),
    );
  }
}
