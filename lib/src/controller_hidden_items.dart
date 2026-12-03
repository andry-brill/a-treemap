part of 'controller.dart';

/// Package-internal lease for a chart's layout output; not exported publicly.
final class TreemapControllerAttachment<K> {
  TreemapControllerAttachment(this._controller) {
    if (_controller._disposed) {
      throw FlutterError('Cannot attach a disposed TreemapController.');
    }
    if (_controller._attachment != null) {
      throw FlutterError(
        'A TreemapController can attach to only one mounted chart at a time. Use a separate controller for each chart.',
      );
    }
    _controller._attachment = this;
    _controller._queueHidden(TreemapHiddenItemsState<K>.empty());
  }
  final TreemapController<K> _controller;

  void publish(TreemapHiddenItemsState<K> state) {
    if (identical(_controller._attachment, this)) {
      _controller._queueHidden(state);
    }
  }

  void clearSource() {
    if (!identical(_controller._attachment, this)) return;
    final changed =
        _controller._tree != null || _controller._selected.isNotEmpty;
    _controller._tree = null;
    _controller._focus = null;
    _controller._path = const [];
    _controller._selected.clear();
    publish(TreemapHiddenItemsState<K>.empty());
    if (changed) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_controller._disposed &&
            identical(_controller._attachment, this) &&
            _controller._tree == null) {
          _controller._notifySourceCleared();
        }
      });
    }
  }

  void detach() {
    if (!identical(_controller._attachment, this)) return;
    _controller._attachment = null;
    _controller._queueHidden(TreemapHiddenItemsState<K>.empty());
  }
}

final class _HiddenItemsView<K>
    implements ValueListenable<TreemapHiddenItemsState<K>> {
  const _HiddenItemsView(this._source);
  final ValueListenable<TreemapHiddenItemsState<K>> _source;
  @override
  TreemapHiddenItemsState<K> get value => _source.value;
  @override
  void addListener(VoidCallback listener) => _source.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _source.removeListener(listener);
}
