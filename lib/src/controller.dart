import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import 'presentation/hidden_items_state.dart';

import 'geometry.dart';
import 'layout.dart';
import 'model.dart';

part 'controller_hidden_items.dart';

/// Describes the outcome of a controller navigation command.
enum TreemapCommandStatus {
  /// The command changed controller state successfully.
  completed,

  /// The requested state was already active.
  unchanged,

  /// No usable target key was supplied or found.
  missingKey,

  /// The target has no children and therefore cannot become the focus.
  leafCannotBeFocused,

  /// The current focus has no parent to navigate to.
  noAncestor,
}

/// Returns a typed command outcome with optional target and explanation.
final class TreemapCommandResult<K> {
  const TreemapCommandResult(this.status, {this.key, this.message});

  final TreemapCommandStatus status;
  final TreemapKey<K>? key;
  final String? message;
  bool get succeeded => status == TreemapCommandStatus.completed;
}

/// Combines node geometry and navigation path for callbacks and visual layers.
final class TreemapNodeDetails<K> {
  TreemapNodeDetails({
    required this.geometry,
    required Iterable<TreemapPathEntry<K>> path,
  }) : _path = List.unmodifiable(path),
       _resolvePath = null;

  @internal
  TreemapNodeDetails.withLazyPath({
    required this.geometry,
    required this._resolvePath,
  });

  List<TreemapPathEntry<K>>? _path;
  final List<TreemapPathEntry<K>> Function()? _resolvePath;
  @visibleForTesting
  bool get isPathMaterialized => _path != null;

  final TreemapGeometryNode<K> geometry;
  List<TreemapPathEntry<K>> get path =>
      _path ??= List.unmodifiable(_resolvePath!());

  TreemapKey<K> get key => geometry.key;
  TreemapNode<K>? get node => geometry.node;
  List<TreemapNode<K>> get aggregateMembers => geometry.aggregateMembers;
  TreemapBounds get bounds => geometry.bounds;

  /// Reserved label region for an expanded parent, including label padding.
  TreemapBounds? get headerBounds => geometry.headerBounds;
  double get weight => geometry.weight;
  int get depth => geometry.depth;
  String? get label => geometry.label;

  /// Direct color or color-scale input retained from the source node.
  Object? get color => node?.color;
  bool get isAggregate => geometry.isAggregate;
  bool get hasChildren => geometry.hasChildren;
}

/// Owns navigation and uncontrolled selection against a prepared source tree.
final class TreemapController<K> extends ChangeNotifier
    with DiagnosticableTreeMixin {
  TreemapController({this.maximumSelections = 1})
    : _effectiveLimit = maximumSelections {
    if (maximumSelections != null && maximumSelections! < 1) {
      throw ArgumentError.value(maximumSelections, 'maximumSelections');
    }
  }

  final _hiddenNotifier = ValueNotifier<TreemapHiddenItemsState<K>>(
    TreemapHiddenItemsState<K>.empty(),
  );
  late final ValueListenable<TreemapHiddenItemsState<K>> _hiddenView =
      _HiddenItemsView(_hiddenNotifier);
  TreemapControllerAttachment<K>? _attachment;
  TreemapHiddenItemsState<K>? _pendingHidden;
  bool _hiddenScheduled = false;
  bool _disposed = false;

  /// Destination-layout output of the attached chart. Read-only and independent
  /// of navigation/selection notifications. Empty before layout or after detach.
  /// One chart may attach at a time; any number of widgets may listen.
  ValueListenable<TreemapHiddenItemsState<K>> get hiddenItems => _hiddenView;

  void _notifyAttachmentChange() => notifyListeners();

  void _queueHidden(TreemapHiddenItemsState<K> state) {
    if (_disposed) return;
    _pendingHidden = state;
    if (_hiddenScheduled) return;
    _hiddenScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed) return;
      _hiddenScheduled = false;
      final next = _pendingHidden;
      _pendingHidden = null;
      if (next != null) _hiddenNotifier.value = next;
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _disposed = true;
    _attachment = null;
    _pendingHidden = null;
    _hiddenNotifier.dispose();
    super.dispose();
  }

  final int? maximumSelections;
  int? _effectiveLimit;
  TreemapNormalizedTree<K>? _tree;
  TreemapFocus<K>? _focus;
  List<TreemapPathEntry<K>> _path = const [];
  final LinkedHashSet<TreemapKey<K>> _selected = LinkedHashSet();
  TreemapKey<K>? get focusKey => _focus?.key;
  List<TreemapPathEntry<K>> get currentPath => List.unmodifiable(_path);
  Set<TreemapKey<K>> get selectedEntries => Set.unmodifiable(_selected);
  Set<K> get selectedKeys => Set.unmodifiable(
    _selected.where((key) => key.isSource).map((key) => key.sourceKey as K),
  );
  bool get canZoomOut => _path.length > 1;

  TreemapFocus<K>? get layoutFocus => _focus;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<TreemapKey<K>?>('focusKey', focusKey))
      ..add(IntProperty('pathLength', _path.length))
      ..add(IntProperty('selectionCount', _selected.length))
      ..add(IntProperty('nodeCount', _tree?.nodes.length ?? 0));
  }

  /// Synchronizes state after a caller supplies a new immutable tree.
  void synchronize(TreemapNormalizedTree<K> next, {bool notify = true}) {
    if (identical(next, _tree)) return;
    final oldFocus = _focus;
    _tree = next;
    if (oldFocus?.key.isAggregate == true) {
      final key = oldFocus!.key;
      if (_validKey(key)) {
        _setAggregateFocus(key, _members(key));
      } else {
        _fallbackToNearestAncestor(next, oldFocus.path);
      }
    } else {
      final sourceKey = oldFocus?.key.sourceKey;
      if (sourceKey != null &&
          (next.nodes[sourceKey]?.children.isNotEmpty == true ||
              sourceKey == next.root.key)) {
        _setSourceFocus(next.nodes[sourceKey]!, notify: false);
      } else {
        _fallbackToNearestAncestor(next, _path);
      }
    }

    _selected.removeWhere((key) => !_validKey(key));
    if (notify) {
      notifyListeners();
    }
  }

  TreemapCommandResult<K> zoomTo(K key) {
    final node = _tree?.nodes[key];
    if (node == null) {
      return TreemapCommandResult(
        TreemapCommandStatus.missingKey,
        key: TreemapKey.source(key),
        message: 'No node with key $key exists in the current tree.',
      );
    }
    if (node.children.isEmpty) {
      return TreemapCommandResult(
        TreemapCommandStatus.leafCannotBeFocused,
        key: TreemapKey.source(key),
        message: 'Leaf nodes cannot be used as a drill-down focus.',
      );
    }
    if (_focus?.key == TreemapKey<K>.source(key)) {
      return TreemapCommandResult(
        TreemapCommandStatus.unchanged,
        key: TreemapKey.source(key),
      );
    }
    _setSourceFocus(node);
    return TreemapCommandResult(
      TreemapCommandStatus.completed,
      key: TreemapKey.source(key),
    );
  }

  /// Reveals source members of a generated aggregate without retaining geometry.
  TreemapCommandResult<K> revealAggregate(TreemapKey<K> key) {
    if (!key.isAggregate || !_validKey(key)) {
      return TreemapCommandResult(
        TreemapCommandStatus.missingKey,
        key: key,
        message: 'An aggregate requires valid sibling source member keys.',
      );
    }
    _setAggregateFocus(key, _members(key));
    notifyListeners();
    return TreemapCommandResult(TreemapCommandStatus.completed, key: key);
  }

  TreemapCommandResult<K> zoomOut() {
    if (_path.length <= 1) {
      return const TreemapCommandResult(TreemapCommandStatus.noAncestor);
    }
    final target = _path[_path.length - 2];
    if (target.key.isSource) return zoomTo(target.key.sourceKey as K);
    return reset();
  }

  TreemapCommandResult<K> reset() {
    final root = _tree?.root;
    if (root == null) {
      return const TreemapCommandResult(TreemapCommandStatus.missingKey);
    }
    if (_focus?.key == TreemapKey<K>.source(root.key)) {
      return TreemapCommandResult(
        TreemapCommandStatus.unchanged,
        key: TreemapKey.source(root.key),
      );
    }
    _setSourceFocus(root);
    return TreemapCommandResult(
      TreemapCommandStatus.completed,
      key: TreemapKey.source(root.key),
    );
  }

  bool _validKey(TreemapKey<K> key) {
    final tree = _tree;
    if (tree == null) return false;
    if (key.isSource) return tree.nodes.containsKey(key.sourceKey);
    final parent = key.aggregateParent!.sourceKey;
    return tree.nodes.containsKey(parent) &&
        key.memberKeys.every(
          (k) => tree.nodes.containsKey(k) && tree.parents[k] == parent,
        );
  }

  List<TreemapNode<K>> _members(TreemapKey<K> key) => _tree!
      .nodes[key.aggregateParent!.sourceKey]!
      .children
      .where((n) => key.memberKeys.contains(n.key))
      .toList();

  void select(K key, {bool toggle = false}) {
    selectEntry(TreemapKey.source(key), toggle: toggle);
  }

  void selectEntry(TreemapKey<K> key, {bool toggle = false}) {
    if (_tree == null) return;
    if (!_validKey(key)) {
      return;
    }
    if (toggle && _selected.remove(key)) {
      notifyListeners();
      return;
    }
    if (_selected.contains(key)) return;
    _selected.add(key);
    _trim(_selected);
    notifyListeners();
  }

  void setSelection(Iterable<TreemapKey<K>> keys) {
    if (_tree == null) return;
    final next = LinkedHashSet<TreemapKey<K>>.of(keys.where(_validKey));
    _trim(next);
    if (listEquals(next.toList(), _selected.toList())) return;
    _selected
      ..clear()
      ..addAll(next);
    notifyListeners();
  }

  void _trim(Set<TreemapKey<K>> entries) {
    final limit = _effectiveLimit;
    if (limit != null && entries.length > limit) {
      entries.removeAll(entries.take(entries.length - limit).toList());
    }
  }

  void clearSelection() {
    if (_selected.isEmpty) return;
    _selected.clear();
    notifyListeners();
  }

  List<TreemapPathEntry<K>> _sourcePath(K key) => List.unmodifiable(
    _tree!
        .pathTo(key)
        .indexed
        .map(
          (entry) => TreemapPathEntry(
            key: TreemapKey.source(entry.$2.key),
            label: entry.$2.label,
            depth: entry.$1,
          ),
        ),
  );

  void _setAggregateFocus(TreemapKey<K> key, List<TreemapNode<K>> members) {
    // Rebuild source ancestry from the current tree, including changed labels
    // and depths. A revealed aggregate belongs to its source members' parent,
    // even when it was activated from a more distant chart focus.
    final path = _sourcePath(_tree!.parents[members.first.key] as K);
    _path = List.unmodifiable([
      ...path,
      TreemapPathEntry(key: key, depth: path.length),
    ]);
    _focus = TreemapFocus.aggregate(key: key, members: members, path: _path);
  }

  void _setSourceFocus(TreemapNode<K> node, {bool notify = true}) {
    _path = _sourcePath(node.key);
    _focus = TreemapFocus.source(node.key);
    if (notify) notifyListeners();
  }

  void _fallbackToNearestAncestor(
    TreemapNormalizedTree<K> tree,
    Iterable<TreemapPathEntry<K>> previousPath,
  ) {
    for (final entry in previousPath.toList().reversed) {
      final key = entry.key.sourceKey;
      if (key != null && tree.nodes[key]?.children.isNotEmpty == true) {
        _setSourceFocus(tree.nodes[key]!, notify: false);
        return;
      }
    }
    _setSourceFocus(tree.root, notify: false);
  }
}
