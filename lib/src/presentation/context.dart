import 'dart:collection';

import 'package:flutter/scheduler.dart';

import '../painters/text_layout_cache.dart';
import '../appearance/color_scale.dart';

import 'package:flutter/widgets.dart';

import '../appearance/resolver.dart';
import '../appearance/style.dart';
import '../controller.dart';
import '../model.dart';
import 'actions.dart';
import 'label_placement.dart';
import 'state.dart';

/// Read-only output, commands and environment supplied to every visual layer.
/// Frame rendering resources are separate from the published immutable state.
final class TreemapVisualContext<K> {
  TreemapVisualContext({
    required this.presentation,
    required this.actions,
    required this.textDirection,
    required this.textScaler,
    this.tileAppearance,
    this.textLayoutCache,
  }) : _contentBounds = const {},
       _resources = _TreemapFrameResources<K>();

  TreemapVisualContext._withContentBounds(
    TreemapVisualContext<K> source,
    Map<TreemapKey<K>, Rect> bounds,
  ) : presentation = source.presentation,
      actions = source.actions,
      textDirection = source.textDirection,
      textScaler = source.textScaler,
      tileAppearance = source.tileAppearance,
      textLayoutCache = source.textLayoutCache,
      _resources = source._resources,
      _contentBounds = Map.unmodifiable(bounds);

  final TreemapPresentationState<K> presentation;
  final TreemapActions<K> actions;
  final TextDirection textDirection;
  final TextScaler textScaler;
  final TreemapTextLayoutCache? textLayoutCache;

  /// Background source declared by the tile layer, independent of build order.
  /// Standalone compositions forward their tile layer's source here. Resources
  /// never enter geometry or published presentation state.
  final TreemapAppearanceResolver<K>? tileAppearance;
  final _TreemapFrameResources<K> _resources;
  final Map<TreemapKey<K>, Rect> _contentBounds;

  /// Shares frame resources while applying a prepared label placement.
  /// Standalone compositions prepare labels first, then pass this context to
  /// their tiles and render [TreemapLabelPlacement.child].
  TreemapVisualContext<K> withContentBounds(Map<TreemapKey<K>, Rect> bounds) =>
      TreemapVisualContext._withContentBounds(this, bounds);

  /// Displayed content space, excluding only this node's own reservations.
  /// Children already exclude their ancestors' headers through geometry.
  Rect contentBoundsFor(
    TreemapKey<K> key, {
    TreemapContentRegion region = TreemapContentRegion.available,
  }) {
    final details = presentation.details[key]!;
    final bounds = details.bounds;
    final tile = Rect.fromLTWH(
      bounds.left,
      bounds.top,
      bounds.width,
      bounds.height,
    );
    if (region == TreemapContentRegion.tile) return tile;
    final top = (details.headerBounds?.bottom ?? tile.top).clamp(
      tile.top,
      tile.bottom,
    );
    final body = Rect.fromLTRB(tile.left, top, tile.right, tile.bottom);
    final reserved = _contentBounds[key];
    if (reserved == null) return body;
    // Clamp custom reservations to the body, including empty rectangles.
    final left = reserved.left.clamp(body.left, body.right);
    final y = reserved.top.clamp(body.top, body.bottom);
    return Rect.fromLTRB(
      left,
      y,
      reserved.right.clamp(left, body.right),
      reserved.bottom.clamp(y, body.bottom),
    );
  }

  /// Shares appearance results between layers using the same resolver.
  Map<TreemapKey<K>, TreemapAppearance> resolveAppearances(
    BuildContext context,
    TreemapAppearanceResolver<K> resolver,
  ) => _resources.resolve(context, presentation, resolver);

  /// Resolves the source declared by the tile layer.
  /// Results share the ordinary frame/environment cache with tile painting.
  /// A missing source is an error; no background color is guessed.
  Map<TreemapKey<K>, TreemapAppearance> resolveTileAppearances(
    BuildContext context,
  ) {
    final resolver = tileAppearance;
    if (resolver == null) {
      throw FlutterError(
        'No tile appearance source is available. Use TreemapTiles, declare '
        'TreemapTileLayer.appearance on a custom tile layer, '
        'or set appearance on TreemapNoopTileLayer, TreemapCompositeTileLayer '
        'or TreemapBuilderTileLayer. Standalone compositions must forward their '
        'tile source to TreemapVisualContext.tileAppearance.',
      );
    }
    return resolveAppearances(context, resolver);
  }
}

/// Internal frame-scoped memoization. Never stored in published presentation.
final class _TreemapFrameResources<K> {
  final Map<
    BuildContext,
    Map<TreemapAppearanceResolver<K>, Map<TreemapKey<K>, TreemapAppearance>>
  >
  _contexts = HashMap.identity();
  bool _clearScheduled = false;

  Map<TreemapKey<K>, TreemapAppearance> resolve(
    BuildContext context,
    TreemapPresentationState<K> state,
    TreemapAppearanceResolver<K> resolver,
  ) {
    Map<TreemapKey<K>, TreemapAppearance> resolve() {
      final scale = state.resolveColorScale(resolver.colorScale);
      final snapshot = state.displayedSnapshot;
      if (resolver.nodeStyleResolver != null || snapshot == null) {
        return Map.unmodifiable({
          for (final e in state.details.entries)
            e.key: resolver.resolve(
              context,
              e.value,
              state.statesFor(e.key),
              resolvedScale: scale,
            ),
        });
      }
      final byResolver = _localAppearances[snapshot] ??= Expando<Object>();
      final previous = byResolver[resolver] as _LocalAppearances<K>?;
      final old = previous?.state;
      final reuse =
          previous != null &&
          identical(previous.scale, scale) &&
          identical(previous.state.data.tree, state.data.tree) &&
          old!.interactionEnabled == state.interactionEnabled;
      final changed = reuse
          ? <TreemapKey<K>>{
              if (old.hoveredKey != state.hoveredKey) ...[
                ?old.hoveredKey,
                ?state.hoveredKey,
              ],
              if (old.keyboardFocusedKey != state.keyboardFocusedKey) ...[
                ?old.keyboardFocusedKey,
                ?state.keyboardFocusedKey,
              ],
              ...old.selectedEntries.difference(state.selectedEntries),
              ...state.selectedEntries.difference(old.selectedEntries),
            }
          : state.details.keys;
      if (reuse && changed.isEmpty) return previous.values;
      final next = reuse
          ? Map.of(previous.values)
          : <TreemapKey<K>, TreemapAppearance>{};
      for (final key in changed) {
        final details = state.details[key];
        if (details != null) {
          next[key] = resolver.resolve(
            context,
            details,
            state.statesFor(key),
            resolvedScale: scale,
          );
        }
      }
      final result = UnmodifiableMapView(next);
      byResolver[resolver] = _LocalAppearances(state, scale, result);
      return result;
    }

    final binding = SchedulerBinding.instance;
    // A custom layer's descendants can rebuild without recreating their visual
    // context. Keep sharing within the frame, but never retain appearances for
    // the next build's inherited environment (or calls outside rendering).
    if (binding.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      return resolve();
    }
    if (!_clearScheduled) {
      _clearScheduled = true;
      binding.addPostFrameCallback((_) {
        _contexts.clear();
        _clearScheduled = false;
      });
    }
    return _contexts
        .putIfAbsent(context, () => HashMap.identity())
        .putIfAbsent(resolver, resolve);
  }
}

/// Tooltip target accompanied by the same visual context as other layers.
final class TreemapTooltipContext<K> {
  const TreemapTooltipContext({required this.details, required this.visual});
  final TreemapNodeDetails<K> details;
  final TreemapVisualContext<K> visual;
}

final _localAppearances = Expando<Expando<Object>>();

final class _LocalAppearances<K> {
  _LocalAppearances(this.state, this.scale, this.values);
  final TreemapPresentationState<K> state;
  final TreemapColorScale scale;
  final Map<TreemapKey<K>, TreemapAppearance> values;
}
