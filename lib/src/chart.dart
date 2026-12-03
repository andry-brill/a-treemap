import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'controller.dart';
import 'painters/text_layout_cache.dart';
import 'layers/surrounding_layout.dart';
import 'presentation/sizing.dart';
import 'presentation/hidden_items_scope.dart';
import 'interaction.dart';
import 'layout.dart';
import 'model.dart';
import 'presentation/issues.dart';
import 'presentation/context.dart';
import 'presentation/contracts.dart';
import 'presentation/coordinator.dart';
import 'presentation/state.dart';
import 'presentation/transitions.dart';

const _neutralTreemapLayout = TreemapLayoutConfig<Never>();

/// Composes a prepared source with explicitly supplied presentation layers.
class TreemapChart<K> extends StatefulWidget {
  const TreemapChart({
    super.key,
    required this.data,
    this.nonSevereIssueBuilder,
    this.severeIssueBuilder,
    required this.tiles,
    this.controller,
    this._layout = const TreemapLayoutConfig(),
    this.labels,
    this.interaction = const TreemapInteractionConfig(),
    this.selection,
    this.tooltip,
    this.surrounding,
    this.sizing = const TreemapSizing.allocated(),
    this.semantics,
    this.transition,
    this.clipBehavior = Clip.none,
    this.autofocus = false,
    this.onPresentationChanged,
  });

  final TreemapData<K> data;

  /// Defaults to centered enum names for empty, all-zero, or all-hidden views.
  final TreemapIssueBuilder<K>? nonSevereIssueBuilder;

  /// Defaults to text listing the distinct severe issue codes.
  final TreemapIssueBuilder<K>? severeIssueBuilder;
  final TreemapTileLayer<K> tiles;
  final TreemapController<K>? controller;
  final TreemapLayoutConfig<K> _layout;
  TreemapLayoutConfig<K> get layout => identical(_layout, _neutralTreemapLayout)
      ? TreemapLayoutConfig<K>()
      : _layout;
  final TreemapLabelLayer<K>? labels;
  final TreemapInteractionConfig<K> interaction;
  final TreemapSelectionConfig<K>? selection;
  final TreemapTooltipLayer<K>? tooltip;
  final TreemapSurroundingLayer<K>? surrounding;
  final TreemapSizing sizing;
  final TreemapSemanticsLayer<K>? semantics;
  final TreemapTransitionSpec? transition;
  final Clip clipBehavior;
  final bool autofocus;

  /// Observes the same immutable output as the chart's visual layers. Changes
  /// are coalesced and published after the frame, never during layout/build.
  final ValueChanged<TreemapPresentationState<K>>? onPresentationChanged;

  @override
  State<TreemapChart<K>> createState() => _TreemapChartState<K>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('data', data))
      ..add(DiagnosticsProperty('tiles', tiles))
      ..add(DiagnosticsProperty('controller', controller))
      ..add(DiagnosticsProperty('layout', layout))
      ..add(DiagnosticsProperty('transition', transition));
  }
}

final class _TreemapChartState<K> extends State<TreemapChart<K>> {
  late TreemapController<K> _controller;
  late bool _ownsController;
  late final TreemapChartCoordinator<K> _coordinator;
  final GlobalKey _viewportKey = GlobalKey(debugLabel: 'Treemap viewport');
  bool _coordinatorReady = false;
  Object? _coordinatorError;
  StackTrace? _coordinatorErrorStack;

  @override
  void initState() {
    super.initState();
    _installController();
    _createCoordinator();
  }

  void _createCoordinator() {
    try {
      _coordinator = TreemapChartCoordinator(
        data: widget.data,
        controller: _controller,
        layout: widget.layout,
        interaction: widget.interaction,
        selection:
            widget.selection ??
            TreemapSelectionConfig<K>(
              maximumSelections: _controller.maximumSelections,
            ),
        tooltip: widget.tooltip,
      )..onChanged = ((state) => widget.onPresentationChanged?.call(state));
      _coordinatorReady = true;
      _coordinatorError = null;
    } catch (error, stack) {
      // Report attachment errors from build, where Flutter can retain a valid
      // element lifecycle and clean up this chart's listeners normally.
      _coordinatorError = error;
      _coordinatorErrorStack = stack;
    }
  }

  void _installController() {
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? TreemapController<K>();
    _controller.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant TreemapChart<K> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _controller.removeListener(_handleControllerChanged);
      if (_ownsController) _controller.dispose();
      _installController();
    }
    if (!_coordinatorReady) {
      _createCoordinator();
      return;
    }
    _coordinator.configure(
      data: widget.data,
      controller: _controller,
      layout: widget.layout,
      interaction: widget.interaction,
      selection:
          widget.selection ??
          TreemapSelectionConfig<K>(
            maximumSelections: _controller.maximumSelections,
          ),
      tooltip: widget.tooltip,
    );
  }

  void _handleControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_handleControllerChanged);
    if (_coordinatorReady) _coordinator.dispose();
    if (_ownsController) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_coordinatorError case final error?) {
      Error.throwWithStackTrace(error, _coordinatorErrorStack!);
    }
    final viewport = _TreemapViewport<K>(
      key: _viewportKey,
      chart: widget,
      coordinator: _coordinator,
    );
    final surrounding = widget.surrounding;
    return TreemapPresentationScope<K>(
      presentation: _coordinator,
      actions: _coordinator,
      child: HiddenItemsScope<K>(
        notifier: _controller.hiddenItems,
        child: surrounding == null
            ? TreemapSurroundingLayout(treemap: viewport, sizing: widget.sizing)
            : Builder(
                builder: (context) {
                  final presentation = TreemapPresentationScope.of<K>(context);
                  final visual = TreemapVisualContext<K>(
                    presentation: presentation,
                    actions: _coordinator,
                    textDirection: Directionality.of(context),
                    textScaler: MediaQuery.textScalerOf(context),
                    tileAppearance: widget.tiles.appearance,
                  );
                  return surrounding.wrap(
                    context,
                    viewport,
                    visual,
                    sizing: widget.sizing,
                  );
                },
              ),
      ),
    );
  }
}

/// Flutter adapter: constraints and animation progress flow into the owner;
/// pointer/key events enter its command boundary; output flows into layers.
final class _TreemapViewport<K> extends StatefulWidget {
  const _TreemapViewport({
    super.key,
    required this.chart,
    required this.coordinator,
  });
  final TreemapChart<K> chart;
  final TreemapChartCoordinator<K> coordinator;
  @override
  State<_TreemapViewport<K>> createState() => _TreemapViewportState<K>();
}

final class _TreemapViewportState<K> extends State<_TreemapViewport<K>> {
  final _labelCache = TreemapTextLayoutCache();
  void _fontChanged() {
    _labelCache.clear();
    _rebuild();
  }

  final FocusNode _focusNode = FocusNode(debugLabel: 'TreemapChart');
  // Restart the animation controller without discarding stateful visual layers
  // and their rendering resources when geometry changes.
  final GlobalKey _frameKey = GlobalKey(debugLabel: 'Treemap frame');

  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_fontChanged);
    widget.coordinator
      ..resumeViewport()
      ..onInteraction = _rebuild;
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    if (widget.coordinator.onInteraction == _rebuild) {
      widget.coordinator.onInteraction = null;
    }
    widget.coordinator.cancelPointer();
    PaintingBinding.instance.systemFonts.removeListener(_fontChanged);
    _labelCache.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focusNode,
    autofocus: widget.chart.autofocus,
    onKeyEvent: (_, event) => _handleKey(event),
    child: LayoutBuilder(
      builder: (context, constraints) {
        if (!constraints.hasBoundedWidth || !constraints.hasBoundedHeight) {
          throw FlutterError.fromParts([
            ErrorSummary('TreemapChart requires finite width and height.'),
            ErrorDescription(
              'Place it in SizedBox, Expanded, or another widget with bounded constraints.',
            ),
          ]);
        }
        final owner = widget.coordinator;
        if (widget.chart.data.hasSevereIssues) {
          return _buildFrame(context, owner.value);
        }
        final labels = widget.chart.labels;
        final parentHeaderHeight = labels?.resolveParentHeaderHeight(context);
        owner.resolveTarget(
          constraints.biggest,
          parentHeaderHeight: parentHeaderHeight,
        );
        final media = MediaQuery.of(context);
        final reduceMotion =
            media.disableAnimations || media.accessibleNavigation;
        final plot = TweenAnimationBuilder<double>(
          key: ValueKey(owner.animationGeneration),
          tween: Tween(begin: 0, end: 1),
          duration: reduceMotion
              ? Duration.zero
              : widget.chart.transition?.duration ?? Duration.zero,
          curve: widget.chart.transition?.curve ?? Curves.linear,
          builder: (context, progress, _) => KeyedSubtree(
            key: _frameKey,
            child: _buildFrame(context, owner.displayFrame(progress)),
          ),
        );
        return plot;
      },
    ),
  );

  Widget _buildFrame(BuildContext context, TreemapPresentationState<K> state) {
    final chart = widget.chart;
    final owner = widget.coordinator;
    if (state.data.hasSevereIssues) {
      return SizedBox.expand(
        child: Center(
          child: (chart.severeIssueBuilder ?? defaultSevereIssueBuilder<K>)(
            context,
            state.data.severeIssues,
          ),
        ),
      );
    }
    if (state.issues.any((issue) => !issue.isSevere)) {
      return SizedBox.expand(
        child: Center(
          child:
              (chart.nonSevereIssueBuilder ?? defaultNonSevereIssueBuilder<K>)(
                context,
                state.issues,
              ),
        ),
      );
    }
    if (state.targetSnapshot!.nodes.isEmpty) return const SizedBox.shrink();
    var visual = TreemapVisualContext<K>(
      presentation: state,
      actions: owner,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      tileAppearance: chart.tiles.appearance,
      textLayoutCache: _labelCache,
    );
    final labels = chart.labels;
    final placement = labels is TreemapLabelPlacementProvider<K>
        ? (labels as TreemapLabelPlacementProvider<K>).preparePlacement(
            context,
            visual,
          )
        : null;
    if (placement != null) {
      visual = visual.withContentBounds(placement.contentBounds);
    }
    final tooltip = chart.tooltip;
    final details = state.tooltipDetails;
    final tooltipWidget =
        details != null &&
            tooltip != null &&
            !(state.isAnimating && tooltip.suppressDuringAnimation)
        ? tooltip.build(
            context,
            TreemapTooltipContext(details: details, visual: visual),
          )
        : null;
    final cursor =
        chart.interaction.cursorResolver?.call(
          state.targetDetails[state.hoveredKey],
        ) ??
        MouseCursor.defer;
    return MouseRegion(
      cursor: cursor,
      onHover: (event) => owner.updatePointerHover(event.localPosition),
      onExit: (_) => owner.updatePointerHover(null),
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          if (!chart.interaction.enabled) return;
          _focusNode.requestFocus();
          owner.pointerDown(event.localPosition, pointer: event.pointer);
        },
        onPointerMove: (event) => owner.pointerMove(
          event.localPosition,
          pointer: event.pointer,
          hoverPointer: event.kind != PointerDeviceKind.mouse,
        ),
        onPointerUp: (event) => owner.pointerUp(
          event.localPosition,
          pointer: event.pointer,
          zoomOutRequested: _zoomOutModifier,
        ),
        onPointerCancel: (e) => owner.cancelPointer(pointer: e.pointer),
        child: Stack(
          clipBehavior: chart.clipBehavior,
          children: [
            Positioned.fill(child: chart.tiles.build(context, visual)),
            if (labels != null)
              Positioned.fill(
                child: placement?.child ?? labels.build(context, visual),
              ),
            if (chart.semantics case final semantics?)
              Positioned.fill(child: semantics.build(context, visual)),
            ?tooltipWidget,
          ],
        ),
      ),
    );
  }

  bool get _zoomOutModifier {
    final keys = HardwareKeyboard.instance;
    return keys.isControlPressed ||
        keys.isMetaPressed ||
        keys.isAltPressed ||
        keys.isShiftPressed;
  }

  KeyEventResult _handleKey(KeyEvent event) {
    if (!widget.chart.interaction.enabled || event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }
    final owner = widget.coordinator;
    if (event.logicalKey == LogicalKeyboardKey.escape ||
        event.logicalKey == LogicalKeyboardKey.backspace) {
      if (!owner.canZoomOut) return KeyEventResult.ignored;
      owner.zoomOut();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      owner.activateFocused(zoomOutRequested: _zoomOutModifier);
      return KeyEventResult.handled;
    }
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
      LogicalKeyboardKey.arrowRight => const Offset(1, 0),
      LogicalKeyboardKey.arrowUp => const Offset(0, -1),
      LogicalKeyboardKey.arrowDown => const Offset(0, 1),
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;
    owner.moveKeyboard(direction.dx, direction.dy);
    return KeyEventResult.handled;
  }
}
