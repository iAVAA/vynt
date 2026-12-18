import 'package:material_ui/material_ui.dart';

class ScrollMonitor extends ChangeNotifier {
  final Map<String, ScrollController> _scrollControllers = {};
  final Map<String, double> _lastOffsets = {};

  /// Continuous hide progress in [0.0, 1.0]:
  /// 0.0 = fully visible, 1.0 = fully hidden.
  double _verticalHideProgress = 0.0;
  double _horizontalPageProgress = 0.0;

  static const double _hideDistance = 72.0;

  ScrollMonitor();

  ScrollController getScrollController(String key) {
    if (!_scrollControllers.containsKey(key)) {
      final controller = ScrollController();
      _scrollControllers[key] = controller;
      _lastOffsets[key] = 0.0;
      controller.addListener(() => _scrollListener(key));
    }
    return _scrollControllers[key]!;
  }

  double get navBarHideProgress =>
      (_verticalHideProgress > _horizontalPageProgress
              ? _verticalHideProgress
              : _horizontalPageProgress)
          .clamp(0.0, 1.0);

  bool get isScrollingDown => navBarHideProgress > 0.5;

  void setHorizontalPageProgress(double page) {
    final clamped = page.clamp(0.0, 1.0);
    if ((_horizontalPageProgress - clamped).abs() > 0.005) {
      _horizontalPageProgress = clamped;
      notifyListeners();
    }
  }

  void resetNavBar() {
    if (_verticalHideProgress != 0.0 || _horizontalPageProgress != 0.0) {
      _verticalHideProgress = 0.0;
      _horizontalPageProgress = 0.0;
      notifyListeners();
    }
  }

  Future<void> scrollToTop(String key) async {
    final controller = _scrollControllers[key];
    if (controller != null && controller.hasClients) {
      await controller.animateTo(
        0,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
      _verticalHideProgress = 0.0;
      notifyListeners();
    }
  }

  void _scrollListener(String key) {
    final controller = _scrollControllers[key];
    if (controller == null || !controller.hasClients) return;

    final double currentOffset = controller.offset;
    final double lastOffset = _lastOffsets[key] ?? currentOffset;
    _lastOffsets[key] = currentOffset;

    // Always show navbar at the very top of the scroll view
    if (currentOffset <= 4.0) {
      if (_verticalHideProgress != 0.0) {
        _verticalHideProgress = 0.0;
        notifyListeners();
      }
      return;
    }

    final double delta = currentOffset - lastOffset;
    if (delta.abs() < 0.5) return;

    final double next =
        (_verticalHideProgress + (delta / _hideDistance)).clamp(0.0, 1.0);
    if ((next - _verticalHideProgress).abs() > 0.005) {
      _verticalHideProgress = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    _scrollControllers.clear();
    _lastOffsets.clear();
    super.dispose();
  }
}
