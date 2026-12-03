import 'package:flutter/foundation.dart';

/// Sizes either the complete composition or only its tile viewport.
@immutable
final class TreemapSizing {
  /// Surroundings and tiles share the finite space assigned by the parent.
  const TreemapSizing.allocated()
    : isViewport = false,
      width = null,
      height = null,
      aspectRatio = null;

  /// Surroundings add to the requested viewport's natural dimensions.
  ///
  /// Height or ratio alone uses the available width. Width alone is ambiguous.
  /// Parents own scrolling/clipping when the composition exceeds their bounds.
  const TreemapSizing.viewport({this.width, this.height, this.aspectRatio})
    : isViewport = true,
      assert(width == null || (width > 0 && width < double.infinity)),
      assert(height == null || (height > 0 && height < double.infinity)),
      assert(
        aspectRatio == null ||
            (aspectRatio > 0 && aspectRatio < double.infinity),
      ),
      assert(height != null || aspectRatio != null),
      assert(width == null || height == null || aspectRatio == null);

  final bool isViewport;
  final double? width;
  final double? height;
  final double? aspectRatio;

  @override
  bool operator ==(Object other) =>
      other is TreemapSizing &&
      isViewport == other.isViewport &&
      width == other.width &&
      height == other.height &&
      aspectRatio == other.aspectRatio;

  @override
  int get hashCode => Object.hash(isViewport, width, height, aspectRatio);
}
