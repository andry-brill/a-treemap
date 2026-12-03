import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../controller.dart';
import '../geometry.dart';
import '../interaction.dart';
import '../layout.dart';
import '../model.dart';
import 'actions.dart';
import 'contracts.dart';
import 'state.dart';
import 'hidden_items_state.dart';

/// The chart's single mutable owner and ordered computation pipeline. Source
/// binding is an input operation; hidden output uses a separate listenable.
final class TreemapChartCoordinator<K> extends ChangeNotifier
    implements
        ValueListenable<TreemapPresentationState<K>>,
        TreemapActions<K>,
        TreemapActionEligibility<K> {
  TreemapChartCoordinator({
    required TreemapData<K> data,
    required TreemapController<K> controller,
    required TreemapLayoutConfig<K> layout,
    required TreemapInteractionConfig<K> interaction,
    required TreemapSelectionConfig<K> selection,
    TreemapTooltipLayer<K>? tooltip,
  }) {
    configure(
      data: data,
      controller: controller,
      layout: layout,
      interaction: interaction,
      selection: selection,
      tooltip: tooltip,
    );
    _value = _projector.project(
      data: data,
      target: null,
      frame: null,
      selectedEntries: _selected,
      currentPath: controller.currentPath,
      focusKey: controller.focusKey,
      interactionEnabled: interaction.enabled,
    );
  }

  final TreemapLayoutEngine<K> _engine = TreemapLayoutEngine<K>();
  final TreemapPresentationProjector<K> _projector =
      TreemapPresentationProjector<K>();
  TreemapNormalizedTree<K>? _tree;
  late TreemapData<K> _data;
  bool _configured = false;
  late TreemapController<K> _controller;
  late TreemapControllerAttachment<K> _attachment;
  late TreemapLayoutConfig<K> _layout;
  late TreemapInteractionConfig<K> _interaction;
  late TreemapSelectionConfig<K> _selection;
  TreemapTooltipLayer<K>? _tooltip;
  late TreemapPresentationState<K> _value;
  TreemapGeometrySnapshot<K>? _target;
  TreemapGeometrySnapshot<K>? _from;
  TreemapGeometrySnapshot<K>? _aggregateOrigin;
  _LayoutInput<K>? _lastLayout;
  Map<TreemapKey<K>, TreemapNodeDetails<K>> _targetDetails = const {};
  Set<TreemapKey<K>> _controlledSelection = {};
  TreemapKey<K>? _hoveredKey;
  TreemapKey<K>? _keyboardKey;
  TreemapKey<K>? _tooltipKey;
  Timer? _tooltipTimer;
  Timer? _longPressTimer;
  int? _activePointer;
  bool _exceededSlop = false;
  Offset? _pointerDown;
  Offset? _lastPointer;
  bool _longPressFired = false;
  int _pointerGeneration = 0;
  int _publicationGeneration = 0;
  bool _scheduled = false;
  bool _disposed = false;
  bool _hoverClearPending = false;
  Set<TreemapKey<K>>? _selectionProposal;
  int animationGeneration = 0;
  VoidCallback? onInteraction;
  ValueChanged<TreemapPresentationState<K>>? onChanged;

  @override
  TreemapPresentationState<K> get value => _value;
  TreemapGeometrySnapshot<K>? get target => _target;
  bool get canZoomOut => _controller.canZoomOut;
  double get focusWeight {
    if (_tree == null) return 0;
    final focus = _controller.layoutFocus;
    if (focus?.key.isAggregate == true) {
      return focus!.aggregateMembers.fold(
        0,
        (sum, node) => sum + (_tree!.totals[node.key] ?? 0),
      );
    }
    return _tree!.totals[focus?.key.sourceKey ?? _tree!.root.key] ?? 0;
  }

  Set<TreemapKey<K>> get _selected => _selection.selected == null
      ? _controller.selectedEntries
      : _controlledSelection;

  void configure({
    required TreemapData<K> data,
    required TreemapController<K> controller,
    required TreemapLayoutConfig<K> layout,
    required TreemapInteractionConfig<K> interaction,
    required TreemapSelectionConfig<K> selection,
    TreemapTooltipLayer<K>? tooltip,
  }) {
    final tree = data.tree;
    final dataChanged = !_configured || !identical(_data, data);
    final wasInvalid = _configured && _data.hasSevereIssues;
    final previousTree = _tree;
    final sourceChanged = !identical(previousTree, tree);
    final controllerChanged =
        _configured && !identical(_controller, controller);
    final controlledChanged =
        !_configured ||
        _selection.maximumSelections != selection.maximumSelections ||
        !listEquals(
          _selection.selected?.toList(),
          selection.selected?.toList(),
        );
    if (!_configured || controllerChanged) {
      // Claim the new controller before releasing the old one, so an invalid
      // simultaneous attachment cannot partially transfer ownership.
      final nextAttachment = TreemapControllerAttachment(controller);
      if (_configured) _attachment.detach();
      _attachment = nextAttachment;
    }
    _configured = true;
    _data = data;
    _tree = tree;
    _controller = controller;
    _layout = layout;
    _interaction = interaction;
    _selection = selection;
    if (_tooltip?.activation != tooltip?.activation ||
        _tooltip?.hideDelay != tooltip?.hideDelay) {
      _tooltipTimer?.cancel();
      _tooltipKey = null;
    }
    _tooltip = tooltip;
    if (tree == null) {
      if (dataChanged || controllerChanged || controlledChanged) {
        _publicationGeneration++;
        _scheduled = false;
        _selectionProposal = selection.selected?.isNotEmpty == true
            ? Set.unmodifiable(<TreemapKey<K>>{})
            : null;
        _controlledSelection = {};
        _clearTransient();
        _aggregateOrigin = null;
        _target = null;
        _from = null;
        _lastLayout = null;
        _targetDetails = const {};
        animationGeneration++;
        _attachment.clearSource();
        _value = _projector.project(data: data, target: null, frame: null);
        _schedulePublication();
      }
      return;
    }
    if (wasInvalid) {
      _publicationGeneration++;
      _scheduled = false;
      _selectionProposal = null;
      _hoverClearPending = false;
    }
    if (controllerChanged) {
      _aggregateOrigin = null;
      _publicationGeneration++;
      _scheduled = false;
      _hoverClearPending = false;
      _selectionProposal = null;
      _clearTransient();
      _lastLayout = null;
    }
    controller.synchronize(tree, notify: false);
    _attachment.setLimit(selection.maximumSelections);
    if (sourceChanged || controlledChanged || controllerChanged) {
      _selectionProposal = null;
      final raw = selection.selected ?? const <Never>{};
      _controlledSelection = {};
      for (final key in raw) {
        if (key.isSource && tree.nodes.containsKey(key.sourceKey)) {
          _controlledSelection.add(key);
        } else if (key.isAggregate && _attachment.contains(key)) {
          _controlledSelection.add(key);
        } else if (key.isSource &&
            selection.fallbackToNearestAncestor &&
            previousTree != null) {
          for (final ancestor
              in previousTree.pathTo(key.sourceKey as K).reversed) {
            if (tree.nodes.containsKey(ancestor.key)) {
              _controlledSelection.add(TreemapKey.source(ancestor.key));
              break;
            }
          }
        }
      }
      _attachment.trim(_controlledSelection);
      if (selection.selected != null && !setEquals(_controlledSelection, raw)) {
        _selectionProposal = Set.unmodifiable(_controlledSelection);
      }
    }
    if (!interaction.enabled) _clearTransient();
    if (sourceChanged) cancelPointer();
  }

  /// Resume an existing chart-owned frame after viewport composition changes.
  void resumeViewport() {
    _from = _value.displayedSnapshot ?? _target;
  }

  TreemapGeometrySnapshot<K> resolveTarget(
    Size size, {
    double? parentHeaderHeight,
  }) {
    final previous = _target;
    final focus = _controller.focusKey;
    if (focus?.isAggregate != true) {
      _aggregateOrigin = null;
    } else if (previous?.focusKey != focus) {
      _aggregateOrigin = previous?.index.containsKey(focus) == true
          ? previous
          : null;
    }
    TreemapGeometrySnapshot<K> compute(
      TreemapFocus<K>? focus,
      TreemapGeometrySnapshot<K>? history,
    ) => TreemapLayoutRequest<K>(
      tree: _tree!,
      viewport: TreemapBounds.fromLTWH(0, 0, size.width, size.height),
      config: _layout,
      focus: focus,
      previous: history,
      parentHeaderHeight: parentHeaderHeight,
    ).execute(_engine);
    final origin = _aggregateOrigin;
    if (origin != null &&
        previous?.focusKey == focus &&
        !_lastLayoutMatchesEnvironment(size, parentHeaderHeight) &&
        !size.isEmpty) {
      final originFocus = _attachment.focusFor(origin.focusKey!);
      final refreshed = originFocus == null
          ? null
          : compute(originFocus, origin);
      if (refreshed?.index.containsKey(focus) != true) {
        _attachment.leaveDissolvedAggregate(focus!);
        if (_controlledSelection.remove(focus)) {
          _selectionProposal = Set.unmodifiable(_controlledSelection);
        }
        _aggregateOrigin = null;
      } else {
        _aggregateOrigin = refreshed;
      }
    }
    final input = _LayoutInput(
      _tree!,
      _layout,
      size,
      _controller.layoutFocus,
      parentHeaderHeight: parentHeaderHeight,
    );
    if (_lastLayout == input && previous != null) return previous;
    final next = compute(_controller.layoutFocus, previous);
    // Regrouping within the same view retires the previous identity. Keep
    // selections outside that view when the user navigates elsewhere.
    final missingAggregates = _selected
        .where(
          (key) =>
              key.isAggregate &&
              key != next.focusKey &&
              !next.index.containsKey(key),
        )
        .toSet();
    if (missingAggregates.isNotEmpty &&
        previous?.focusKey == next.focusKey &&
        !next.viewport.isEmpty) {
      final expandedParents = <TreemapKey<K>>{
        if (next.focusKey?.isSource == true) next.focusKey!,
        for (final n in next.nodes) ?n.parentKey,
        for (final h in next.hiddenItems)
          if (_tree!.parents[h.node.key] case final parent?)
            TreemapKey.source(parent),
      };
      missingAggregates.removeWhere(
        (key) => !expandedParents.contains(key.aggregateParent),
      );
      _attachment.removeEntries(missingAggregates);
      if (_controlledSelection.any(missingAggregates.contains)) {
        _controlledSelection.removeAll(missingAggregates);
        _selectionProposal = Set.unmodifiable(_controlledSelection);
      }
    }
    _attachment.publish(
      TreemapHiddenItemsState(
        items: next.hiddenItems,
        focusWeight: focusWeight,
        currentPath: next.path,
      ),
    );
    if (!_sameGeometry(previous, next)) {
      _from = _value.displayedSnapshot ?? previous ?? next;
      animationGeneration++;
    }
    _target = next;
    _lastLayout = input;
    _targetDetails = _projector.detailsFor(next);
    _reconcileTargets();
    cancelPointer();
    return next;
  }

  bool _lastLayoutMatchesEnvironment(Size size, double? header) {
    final last = _lastLayout;
    return last != null &&
        identical(last.tree, _tree) &&
        last.layout == _layout &&
        last.size == size &&
        last.parentHeaderHeight == header;
  }

  /// Animation only projects a displayed frame; source and target computations
  /// are reused. Identical completed frames retain their presentation identity.
  TreemapPresentationState<K> displayFrame(double progress) {
    if (_data.hasSevereIssues) return _value;
    final target = _target!;
    final frame = TreemapGeometryTransition.lerp(
      _from ?? target,
      target,
      progress,
    );
    final animating = progress < 1 && !identical(_from, target);
    if (identical(_value.data.tree, _data.tree) &&
        identical(_value.targetSnapshot, target) &&
        identical(_value.displayedSnapshot, frame) &&
        _value.hoveredKey == _hoveredKey &&
        _value.keyboardFocusedKey == _keyboardKey &&
        _value.tooltipKey == _tooltipKey &&
        _value.isAnimating == animating &&
        _value.interactionEnabled == _interaction.enabled &&
        setEquals(_value.selectedEntries, _selected)) {
      if (_hoverClearPending || _selectionProposal != null) {
        _schedulePublication();
      }
      return _value;
    }
    _value = _projector.project(
      data: _data,
      target: target,
      frame: frame,
      selectedEntries: _selected,
      hoveredKey: _hoveredKey,
      keyboardFocusedKey: _keyboardKey,
      tooltipKey: _tooltipKey,
      currentPath: _controller.currentPath,
      focusKey: _controller.focusKey,
      interactionEnabled: _interaction.enabled,
      isAnimating: animating,
    );
    _schedulePublication();
    return _value;
  }

  bool _isVisible(TreemapKey<K>? key) {
    final node = _target?.index[key];
    return node != null && node.opacity > 0 && !node.bounds.isEmpty;
  }

  void _reconcileTargets() {
    if (_hoveredKey != null && !_isVisible(_hoveredKey)) {
      _hoveredKey = null;
      _hoverClearPending = true;
    }
    if (!_isVisible(_keyboardKey)) _keyboardKey = null;
    if (!_isVisible(_tooltipKey)) {
      _tooltipTimer?.cancel();
      _tooltipKey = null;
    }
  }

  void _clearTransient() {
    if (_hoveredKey != null) _hoverClearPending = true;
    _hoveredKey = null;
    _keyboardKey = null;
    _tooltipKey = null;
    _tooltipTimer?.cancel();
    cancelPointer();
  }

  void _schedulePublication() {
    if (_scheduled || _disposed) return;
    _scheduled = true;
    final generation = _publicationGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || generation != _publicationGeneration) return;
      _scheduled = false;
      final state = _value;
      final clearHover = _hoverClearPending;
      final proposal = _selectionProposal;
      _hoverClearPending = false;
      _selectionProposal = null;
      notifyListeners();
      onChanged?.call(state);
      if (_disposed || generation != _publicationGeneration) return;
      if (clearHover && _hoveredKey == null) {
        _interaction.onHoverChanged?.call(null);
      }
      if (proposal != null) {
        _interaction.onSelectionChanged?.call(proposal, null);
      }
    });
  }

  TreemapNodeDetails<K>? _details(TreemapKey<K>? key) {
    if (!_isVisible(key)) return null;
    // Actions can run immediately after a target update; project cached target
    // details rather than retaining a node from an older displayed frame.
    return _targetDetails[key];
  }

  void _invalidate() {
    if (!_disposed) onInteraction?.call();
  }

  @override
  void hover(TreemapKey<K>? key) {
    if (!_interaction.enabled || _disposed) return;
    if (!_isVisible(key)) key = null;
    if (_hoveredKey == key) return;
    _hoveredKey = key;
    _hoverClearPending = false;
    final details = _details(key);
    _interaction.onHoverChanged?.call(details);
    if (_tooltip != null &&
        _tooltip!.activation != TreemapTooltipActivation.tap) {
      _tooltipTimer?.cancel();
      _tooltipKey = key;
    }
    _invalidate();
  }

  @override
  void focus(TreemapKey<K>? key) {
    if (!_interaction.enabled || _disposed) return;
    if (!_isVisible(key)) key = null;
    if (_keyboardKey == key) return;
    _keyboardKey = key;
    _invalidate();
  }

  void activateFocused({bool zoomOutRequested = false}) {
    final key = _keyboardKey;
    if (key != null) activate(key, zoomOutRequested: zoomOutRequested);
  }

  @override
  Object get semanticsPolicy =>
      (_interaction, _tooltip?.activation, _controller.canZoomOut);

  @override
  bool canExpand(TreemapKey<K> key) =>
      _interaction.enabled &&
      _interaction.enableBuiltInBehavior &&
      _interaction.zoomOnNodeTap &&
      _details(key)?.hasChildren == true;
  @override
  bool canActivate(TreemapKey<K> key) {
    final details = _details(key);
    if (!_interaction.enabled || details == null) return false;
    if (_interaction.onNodeTap != null) return true;
    return _interaction.enableBuiltInBehavior &&
        (_interaction.selectOnNodeTap ||
            (_tooltip != null &&
                _tooltip!.activation != TreemapTooltipActivation.hover) ||
            (_interaction.zoomOnNodeTap &&
                (_drillTarget(details) != null || _controller.canZoomOut)));
  }

  @override
  void activate(TreemapKey<K> key, {bool zoomOutRequested = false}) {
    if (!_interaction.enabled || _disposed) return;
    final details = _details(key);
    if (details == null) return;
    // External tap, selection, tooltip, navigation is the public gesture order.
    _interaction.onNodeTap?.call(details);
    if (!_interaction.enableBuiltInBehavior) return;
    if (_interaction.selectOnNodeTap) {
      select(key, toggle: _selection.toggleable);
    }
    if (_tooltip != null &&
        _tooltip!.activation != TreemapTooltipActivation.hover) {
      _tooltipKey = key;
      _tooltipTimer?.cancel();
      if (_tooltip!.hideDelay case final delay?) {
        _tooltipTimer = Timer(delay, () {
          if (_disposed) return;
          _tooltipKey = null;
          _invalidate();
        });
      }
      _invalidate();
    }
    if (!_interaction.zoomOnNodeTap) return;
    if (zoomOutRequested) {
      zoomOut();
      return;
    }
    final drill = _drillTarget(details);
    if (drill?.isAggregate ?? false) {
      revealAggregate(drill!.key);
    } else if (drill?.node case final node?) {
      zoomTo(node.key);
    } else if (_interaction.onNodeTap == null && _controller.canZoomOut) {
      zoomOut();
    }
  }

  TreemapNodeDetails<K>? _drillTarget(TreemapNodeDetails<K> details) {
    if (details.isAggregate || details.hasChildren) return details;
    var key = details.geometry.parentKey;
    while (key != null && key != _controller.focusKey) {
      final parent = _details(key);
      if (parent == null) return null;
      if (parent.hasChildren) return parent;
      key = parent.geometry.parentKey;
    }
    return null;
  }

  @override
  void select(TreemapKey<K> key, {bool toggle = false}) {
    if (!_interaction.enabled || _disposed || !_validSelection(key)) return;
    final next = Set<TreemapKey<K>>.of(_selected);
    if (toggle && next.contains(key)) {
      next.remove(key);
    } else {
      next.add(key);
    }
    _applySelection(next, _details(key));
  }

  bool _validSelection(TreemapKey<K> key) => key.isSource
      ? (_tree?.nodes.containsKey(key.sourceKey) ?? false)
      : _isVisible(key) || _selected.contains(key);

  @override
  void setSelection(Iterable<TreemapKey<K>> keys) {
    if (!_interaction.enabled || _disposed) return;
    final next = keys.where(_validSelection).toSet();
    _applySelection(next, null);
  }

  void _applySelection(
    Set<TreemapKey<K>> next,
    TreemapNodeDetails<K>? changed,
  ) {
    _attachment.trim(next);
    if (_selection.selected == null) {
      _controller.setSelection(next);
      next = _controller.selectedEntries;
    }
    _interaction.onSelectionChanged?.call(Set.unmodifiable(next), changed);
    _invalidate();
  }

  @override
  void clearSelection() => setSelection(const []);
  @override
  TreemapCommandResult<K> zoomTo(K key) => _disposed
      ? const TreemapCommandResult(TreemapCommandStatus.unchanged)
      : _controller.zoomTo(key);
  @override
  TreemapCommandResult<K> zoomOut() => _disposed
      ? const TreemapCommandResult(TreemapCommandStatus.unchanged)
      : _controller.zoomOut();
  @override
  TreemapCommandResult<K> reset() => _disposed
      ? const TreemapCommandResult(TreemapCommandStatus.unchanged)
      : _controller.reset();
  @override
  TreemapCommandResult<K> revealAggregate(TreemapKey<K> key) {
    final details = _disposed ? null : _details(key);
    if (details == null || !details.isAggregate) {
      return TreemapCommandResult(TreemapCommandStatus.missingKey, key: key);
    }
    return _controller.revealAggregate(key);
  }

  void updatePointerHover(Offset? position) => hover(
    position == null
        ? null
        : _target
              ?.hitTest(
                position.dx,
                position.dy,
                padding: _interaction.hitTestPadding,
              )
              ?.key,
  );

  void pointerDown(Offset position, {int pointer = 0}) {
    if (!_interaction.enabled || _activePointer != null) return;
    cancelPointer();
    _activePointer = pointer;
    _pointerDown = position;
    _lastPointer = position;
    _longPressFired = false;
    final generation = _pointerGeneration;
    _longPressTimer = Timer(_interaction.longPressDuration, () {
      if (_disposed ||
          generation != _pointerGeneration ||
          _lastPointer == null) {
        return;
      }
      final position = _lastPointer!;
      final node = _target?.hitTest(
        position.dx,
        position.dy,
        padding: _interaction.hitTestPadding,
      );
      final details = _details(node?.key);
      if (details == null) return;
      _longPressFired = true;
      _interaction.onNodeLongPress?.call(details);
    });
  }

  void pointerMove(
    Offset position, {
    required bool hoverPointer,
    int pointer = 0,
  }) {
    if (_activePointer != null && _activePointer != pointer) return;
    _lastPointer = position;
    if (hoverPointer) updatePointerHover(position);
    if (_pointerDown != null &&
        (position - _pointerDown!).distance > _interaction.tapSlop) {
      _exceededSlop = true;
      _longPressTimer?.cancel();
    }
  }

  void pointerUp(
    Offset position, {
    bool zoomOutRequested = false,
    int pointer = 0,
  }) {
    if (pointer != _activePointer) return;
    _longPressTimer?.cancel();
    final down = _pointerDown;
    if (_interaction.enabled &&
        down != null &&
        !_longPressFired &&
        !_exceededSlop &&
        (position - down).distance <= _interaction.tapSlop) {
      final key = _target
          ?.hitTest(
            position.dx,
            position.dy,
            padding: _interaction.hitTestPadding,
          )
          ?.key;
      if (key != null) activate(key, zoomOutRequested: zoomOutRequested);
    }
    cancelPointer();
  }

  void cancelPointer({int? pointer}) {
    if (pointer != null && pointer != _activePointer) return;
    _activePointer = null;
    _exceededSlop = false;
    _pointerGeneration++;
    _longPressTimer?.cancel();
    _pointerDown = null;
    _lastPointer = null;
    _longPressFired = false;
  }

  void moveKeyboard(double dx, double dy) {
    if (!_interaction.enabled) return;
    final nodes = _target?.visibleNodes.toList() ?? [];
    if (nodes.isEmpty) return;
    final origin = _target?.index[_keyboardKey];
    if (origin == null) {
      focus(nodes.first.key);
      return;
    }
    TreemapKey<K>? best;
    var score = double.infinity;
    for (final candidate in nodes) {
      if (candidate.key == origin.key) continue;
      final x = candidate.bounds.centerX - origin.bounds.centerX;
      final y = candidate.bounds.centerY - origin.bounds.centerY;
      if ((dx < 0 && x >= 0) ||
          (dx > 0 && x <= 0) ||
          (dy < 0 && y >= 0) ||
          (dy > 0 && y <= 0)) {
        continue;
      }
      final next =
          (dx == 0 ? y.abs() : x.abs()) +
          (dx == 0 ? x.abs() : y.abs()) *
              _interaction.directionalCrossAxisWeight;
      if (next < score) {
        score = next;
        best = candidate.key;
      }
    }
    if (best != null) focus(best);
  }

  @override
  void dispose() {
    _disposed = true;
    _attachment.detach();
    _publicationGeneration++;
    _tooltipTimer?.cancel();
    cancelPointer();
    onInteraction = null;
    onChanged = null;
    super.dispose();
  }
}

final class _LayoutInput<K> {
  _LayoutInput(
    this.tree,
    TreemapLayoutConfig<K> layout,
    this.size,
    TreemapFocus<K>? focus, {
    this.parentHeaderHeight,
  }) : layout = layout.copyWith(
         policy: TreemapLayoutPolicy(
           rootRule: layout.policy.rootRule,
           byChildDepth: Map.unmodifiable(layout.policy.byChildDepth),
           byParentKey: Map.unmodifiable(layout.policy.byParentKey),
           resolver: layout.policy.resolver,
           inheritResolvedRule: layout.policy.inheritResolvedRule,
         ),
       ),
       focusKey = focus?.key,
       members = List.unmodifiable(
         focus?.aggregateMembers.map((node) => node.key) ?? <K>[],
       );
  final TreemapNormalizedTree<K> tree;
  final TreemapLayoutConfig<K> layout;
  final Size size;
  final double? parentHeaderHeight;
  final TreemapKey<K>? focusKey;
  final List<K> members;
  @override
  bool operator ==(Object other) =>
      other is _LayoutInput<K> &&
      identical(tree, other.tree) &&
      layout == other.layout &&
      size == other.size &&
      parentHeaderHeight == other.parentHeaderHeight &&
      focusKey == other.focusKey &&
      listEquals(members, other.members);
  @override
  int get hashCode => Object.hash(
    identityHashCode(tree),
    layout,
    size,
    parentHeaderHeight,
    focusKey,
    Object.hashAll(members),
  );
}

bool _sameGeometry<K>(
  TreemapGeometrySnapshot<K>? a,
  TreemapGeometrySnapshot<K> b,
) {
  if (a == null ||
      a.viewport != b.viewport ||
      a.focusKey != b.focusKey ||
      a.nodes.length != b.nodes.length) {
    return false;
  }
  for (var i = 0; i < a.nodes.length; i++) {
    final left = a.nodes[i];
    final right = b.nodes[i];
    if (left.key != right.key ||
        left.bounds != right.bounds ||
        left.headerBounds != right.headerBounds ||
        left.opacity != right.opacity ||
        left.depth != right.depth ||
        left.kind != right.kind ||
        left.parentKey != right.parentKey) {
      return false;
    }
  }
  return true;
}
