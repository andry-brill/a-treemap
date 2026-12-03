import 'package:flutter/widgets.dart';

/// Reuses bounded text layouts across canvas-label paint passes.
final class TreemapTextLayoutCache {
  final _entries = <_TextCacheKey, TextPainter>{};
  final _keys = <TextPainter, _TextCacheKey>{};
  final _idle = <_TextCacheKey, TextPainter>{};
  final _leases = <TextPainter, int>{};
  static const _maximumIdleEntries = 256;

  /// Keep an active paragraph indexed while any prepared frame can paint it.
  void retain(TextPainter painter) {
    final count = _leases[painter] ?? 0;
    if (count == 0) _idle.remove(_keys[painter]);
    _leases[painter] = count + 1;
  }

  void release(TextPainter painter) {
    final count = _leases[painter];
    if (count == null) return;
    if (count > 1) {
      _leases[painter] = count - 1;
      return;
    }
    _leases.remove(painter);
    final key = _keys[painter];
    if (key == null) {
      // Fonts changed, or this cache was disposed while the frame was active.
      painter.dispose();
    } else {
      _rememberIdle(key, painter);
    }
  }

  void _rememberIdle(_TextCacheKey key, TextPainter painter) {
    _idle[key] = painter;
    if (_idle.length <= _maximumIdleEntries) return;
    final oldest = _idle.keys.first;
    final evicted = _idle.remove(oldest)!;
    _entries.remove(oldest);
    _keys.remove(evicted);
    evicted.dispose();
  }

  /// Invalidate font-dependent measurements. Active frames can finish painting.
  void clear() {
    for (final painter in _idle.values) {
      painter.dispose();
    }
    _entries.clear();
    _keys.clear();
    _idle.clear();
  }

  /// Release cached native paragraphs when the owner is unmounted.
  void dispose() => clear();

  TextPainter layout({
    required String text,
    required TextStyle style,
    required double maxWidth,
    required int maxLines,
    required TextDirection direction,
    required TextScaler scaler,
    required Locale? locale,
    required String? ellipsis,
  }) {
    final key = _TextCacheKey(
      text,
      style,
      maxWidth,
      maxLines,
      direction,
      scaler,
      locale,
      ellipsis,
    );
    final cached = _entries[key];
    if (cached != null) {
      if (!_leases.containsKey(cached)) {
        _idle.remove(key);
        _idle[key] = cached;
      }
      return cached;
    }
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: direction,
      textScaler: scaler,
      locale: locale,
      maxLines: maxLines,
      ellipsis: ellipsis,
    )..layout(maxWidth: maxWidth);
    _entries[key] = painter;
    _keys[painter] = key;
    _rememberIdle(key, painter);
    return painter;
  }
}

/// Identifies cached text by content, style, constraints, direction, and
/// locale.
final class _TextCacheKey {
  _TextCacheKey(
    this.text,
    this.style,
    this.width,
    this.maxLines,
    this.direction,
    this.scaler,
    this.locale,
    this.ellipsis,
  );

  final String text;
  final TextStyle style;
  final double width;
  final int maxLines;
  final TextDirection direction;
  final TextScaler scaler;
  final Locale? locale;
  final String? ellipsis;

  @override
  bool operator ==(Object other) =>
      other is _TextCacheKey &&
      text == other.text &&
      style == other.style &&
      width == other.width &&
      maxLines == other.maxLines &&
      direction == other.direction &&
      scaler == other.scaler &&
      locale == other.locale &&
      ellipsis == other.ellipsis;

  @override
  late final int hashCode = Object.hash(
    text,
    style,
    width,
    maxLines,
    direction,
    scaler,
    locale,
    ellipsis,
  );
}
