import 'package:material_ui/material_ui.dart';

/// pull-to-refresh alternative to RefreshIndicator for vertical lists, using new m3e LoadingIndicator
class LoadingRefreshIndicator extends StatefulWidget {
  const LoadingRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  State<LoadingRefreshIndicator> createState() =>
      _LoadingRefreshIndicatorState();
}

class _LoadingRefreshIndicatorState extends State<LoadingRefreshIndicator>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  double _distance = 0;
  bool _dragging = false;
  bool _refreshing = false;

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  void _onStatusChange(RefreshIndicatorStatus? status) {
    switch (status) {
      case RefreshIndicatorStatus.drag:
        if (!_dragging) {
          _dragging = true;
          _distance = 0;
          _refreshing = false;
        }
      case RefreshIndicatorStatus.armed:
        _progress.value = 1;
      case RefreshIndicatorStatus.snap:
      case RefreshIndicatorStatus.refresh:
        _dragging = false;
        setState(() => _refreshing = true);
      case RefreshIndicatorStatus.canceled:
      case RefreshIndicatorStatus.done:
      case null:
        _dragging = false;
        _progress.reverse();
    }
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (!_dragging ||
        notification.depth != 0 ||
        metrics.axis != Axis.vertical ||
        metrics.viewportDimension <= 0) {
      return false;
    }
    // clamping physics reports overscroll, bouncing physics scrolls past zero.
    _distance -= switch (notification) {
      OverscrollNotification() => notification.overscroll,
      ScrollUpdateNotification() => notification.scrollDelta ?? 0.0,
      _ => 0.0,
    };
    // material_ui arms at 25% of the viewport divided by its 1.5 drag limit.
    _progress.value = _distance / (metrics.viewportDimension / 6);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _onScroll,
          child: RefreshIndicator.noSpinner(
            onRefresh: widget.onRefresh,
            onStatusChange: _onStatusChange,
            child: widget.child,
          ),
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _progress,
              builder: (context, _) {
                final progress = _progress.value;
                if (progress == 0) return const SizedBox.shrink();
                return ClipRect(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    heightFactor: progress,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: LoadingIndicator.contained(
                        value: _refreshing ? null : progress,
                        semanticsLabel: MaterialLocalizations.of(context)
                            .refreshIndicatorSemanticLabel,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
