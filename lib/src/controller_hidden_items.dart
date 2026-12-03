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

  void removeEntries(Set<TreemapKey<K>> keys) {
    final before = _controller._selected.length;
    _controller._selected.removeAll(keys);
    _notifyTrim(before);
  }

  bool _trimScheduled = false;
  void _notifyTrim(int before) {
    if (before == _controller._selected.length || _trimScheduled) return;
    _trimScheduled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _trimScheduled = false;
      if (!_controller._disposed) _controller._notifyAttachmentChange();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  TreemapFocus<K>? focusFor(TreemapKey<K> key) {
    if (!_controller._validKey(key)) return null;
    if (key.isSource) return TreemapFocus.source(key.sourceKey as K);
    final path = _controller._sourcePath(key.aggregateParent!.sourceKey as K);
    return TreemapFocus.aggregate(
      key: key,
      members: _controller._members(key),
      path: [
        ...path,
        TreemapPathEntry(key: key, depth: path.length),
      ],
    );
  }

  void leaveDissolvedAggregate(TreemapKey<K> key) {
    if (_controller.focusKey != key) return;
    _controller._fallbackToNearestAncestor(
      _controller._tree!,
      _controller._path,
    );
    _controller._selected.remove(key);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_controller._disposed && identical(_controller._attachment, this)) {
        _controller._notifyAttachmentChange();
      }
    });
  }

  bool contains(TreemapKey<K> key) => _controller._validKey(key);
  void trim(Set<TreemapKey<K>> entries) => _controller._trim(entries);
  void setLimit(int? limit) {
    _controller._effectiveLimit = limit;
    final before = _controller._selected.length;
    _controller._trim(_controller._selected);
    _notifyTrim(before);
  }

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
          _controller._notifyAttachmentChange();
        }
      });
    }
  }

  void detach() {
    if (!identical(_controller._attachment, this)) return;
    setLimit(_controller.maximumSelections);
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
