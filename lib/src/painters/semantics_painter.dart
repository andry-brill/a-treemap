import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../controller.dart';
import '../presentation/actions.dart';
import '../presentation/context.dart';
import '../presentation/state.dart';

/// Builds positioned accessibility nodes without adding visible canvas output.
///
/// This bridges canvas-rendered treemap geometry into Flutter's semantics tree
/// so screen readers and other assistive technologies can discover and
/// interact with individual nodes.
final class TreemapSemanticsPainter<K> extends CustomPainter {
  TreemapSemanticsPainter({
    required this.visual,
    required this.labelResolver,
    required this.valueResolver,
    required this.hintResolver,
  }) : _policy = visual.actions is TreemapActionEligibility<K>
           ? (visual.actions as TreemapActionEligibility<K>).semanticsPolicy
           : visual.actions;
  final Object _policy;

  final TreemapVisualContext<K> visual;
  final String Function(TreemapNodeDetails<K> details)? labelResolver;
  final String Function(TreemapNodeDetails<K> details)? valueResolver;
  final String Function(TreemapNodeDetails<K> details)? hintResolver;

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {}

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (Size size) => [
        for (final node in visual.presentation.displayedSnapshot!.visibleNodes)
          CustomPainterSemantics(
            key: ValueKey(node.key),
            rect: Rect.fromLTWH(
              node.bounds.left,
              node.bounds.top,
              node.bounds.width,
              node.bounds.height,
            ),
            properties: _properties(visual.presentation.details[node.key]!),
          ),
      ];

  SemanticsProperties _properties(TreemapNodeDetails<K> details) {
    final fallbackLabel = details.key.sourceKey?.toString() ?? 'Other';
    final state = visual.presentation;
    final target = state.targetDetails[details.key]?.geometry;
    final enabled =
        state.interactionEnabled &&
        target != null &&
        target.opacity > 0 &&
        !target.bounds.isEmpty;
    final actions = visual.actions;
    final policy = actions is TreemapActionEligibility<K>
        ? actions as TreemapActionEligibility<K>
        : null;
    final tap = enabled && (policy?.canActivate(details.key) ?? true);
    final expand =
        enabled && (policy?.canExpand(details.key) ?? target.hasChildren);
    return SemanticsProperties(
      label:
          labelResolver?.call(details) ??
          details.node?.semanticLabel ??
          details.label ??
          fallbackLabel,
      value: valueResolver?.call(details) ?? details.weight.toString(),
      textDirection: visual.textDirection,
      hint:
          hintResolver?.call(details) ??
          (expand
              ? 'Level ${details.depth + 1}. Activate to drill down.'
              : 'Level ${details.depth + 1}.'),
      button: tap,
      selected: visual.presentation.selectedEntries.contains(details.key),
      focused: enabled
          ? visual.presentation
                .statesFor(details.key)
                .contains(TreemapVisualState.focused)
          : null,
      headingLevel: details.hasChildren
          ? (details.depth + 1).clamp(1, 6)
          : null,
      expanded: expand ? false : null,
      onTap: tap ? () => visual.actions.activate(details.key) : null,
      onFocus: enabled ? () => visual.actions.focus(details.key) : null,
      onExpand: expand ? () => visual.actions.activate(details.key) : null,
    );
  }

  @override
  bool shouldRepaint(covariant TreemapSemanticsPainter<K> oldDelegate) => false;

  @override
  bool shouldRebuildSemantics(
    covariant TreemapSemanticsPainter<K> oldDelegate,
  ) {
    final state = visual.presentation, old = oldDelegate.visual.presentation;
    if (state != old &&
        (labelResolver != null ||
            valueResolver != null ||
            hintResolver != null)) {
      return true;
    }
    return !identical(visual.actions, oldDelegate.visual.actions) ||
        _policy != oldDelegate._policy ||
        visual.textDirection != oldDelegate.visual.textDirection ||
        state.displayedSnapshot != old.displayedSnapshot ||
        state.targetSnapshot != old.targetSnapshot ||
        state.interactionEnabled != old.interactionEnabled ||
        state.keyboardFocusedKey != old.keyboardFocusedKey ||
        !setEquals(state.selectedEntries, old.selectedEntries) ||
        labelResolver != oldDelegate.labelResolver ||
        valueResolver != oldDelegate.valueResolver ||
        hintResolver != oldDelegate.hintResolver;
  }
}
