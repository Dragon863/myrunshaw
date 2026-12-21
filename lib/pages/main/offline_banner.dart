import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:timeago/timeago.dart' as timeago;

class OfflineBanner extends StatefulWidget {
  const OfflineBanner({
    super.key,
    required this.savedAt,
    required this.onRetry,
    required this.onDismiss,
  });

  final DateTime savedAt;
  final VoidCallback onRetry;
  final VoidCallback onDismiss;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner>
    with SingleTickerProviderStateMixin {
  late final Timer _clock;
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();
  bool _dragging = false;
  static const _hintStart = .5;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  void _replayHint() {
    if (!_dragging) {
      _animation.forward(from: _hintStart);
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    _clock.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final age = timeago.format(widget.savedAt.toLocal(), locale: 'en_short');
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Dismissible(
      key: const Key('stale_data'),
      onUpdate: (details) {
        final dragging = details.progress > 0;
        if (_dragging == dragging) return;
        if (dragging) _animation.value = 1;
        setState(() => _dragging = dragging);
      },
      onDismissed: (_) => widget.onDismiss(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: reducedMotion ? null : _replayHint,
        child: AnimatedBuilder(
          animation: _animation,
          builder: (context, child) {
            final t = reducedMotion ? 1.0 : _animation.value;
            final enter =
                const Interval(0, .15, curve: Curves.easeOut).transform(t);
            final nudge = const Interval(
                  _hintStart,
                  .68,
                  curve: Curves.easeInOut,
                ).transform(t) -
                const Interval(.74, 1, curve: Curves.easeOutBack).transform(t);
            return Transform.translate(
              offset: Offset(18 * nudge, -10 * (1 - enter)),
              child: Opacity(
                opacity: enter,
                child: Material(
                  color: const Color(0xff322f30),
                  animationDuration: reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 150),
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(_dragging || nudge != 0 ? 12 : 0),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: child,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 14, right: 4),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded,
                    color: Colors.white, size: 18),
                const SizedBox(width: 9),
                Expanded(
                  child: Semantics(
                      onDismiss: widget.onDismiss,
                      child: Text(
                        age == 'now'
                            ? 'Offline, updated just now'
                            : 'Offline, updated $age ago',
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13),
                      )),
                ),
                TextButton(
                  onPressed: widget.onRetry,
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xffffb4ab),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(60, 40),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
