import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/utils/models/notice_response.dart';
import 'package:url_launcher/url_launcher.dart';

class UpdateDialog extends StatelessWidget {
  const UpdateDialog(this.update, {super.key, this.retry});
  final UpdatePrompt update;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !update.critical,
        child: AlertDialog(
          scrollable: true,
          title: Text(update.critical ? 'Update required' : 'Update available'),
          content: Text(
              "Version ${update.version}\n\n${update.reason ?? 'Please update My Runshaw.'}"),
          actions: [
            if (!update.critical)
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Maybe later')),
            if (retry != null)
              TextButton(onPressed: retry, child: const Text('Check again')),
            FilledButton(
              onPressed: () async {
                final store = Uri.parse(Platform.isIOS
                    ? 'https://apps.apple.com/gb/app/my-runshaw/id6739817271'
                    : 'https://play.google.com/store/apps/details?id=com.daniel.runshaw');
                try {
                  if (await launchUrl(store,
                      mode: LaunchMode.externalApplication)) {
                    return;
                  }
                } catch (_) {
                  // The device may not have a store or browser installed.
                }
                if (context.mounted) {
                  await showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                            content: SelectableText(
                                'Could not open the store. Try this link:\n$store'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('OK'))
                            ],
                          ));
                }
              },
              child: const Text('Update now'),
            ),
          ],
        ),
      );
}

class ChangelogSheet extends StatelessWidget {
  const ChangelogSheet(this.release, {super.key});
  final Changelog release;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? Theme.of(context).colorScheme.surface : Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            bottom: 0,
            left: 0,
            child: CustomPaint(
              size: const Size(144, 196),
              painter: _ChangelogAccent(
                  dark ? const Color(0x22FF665C) : const Color(0xFFFFF0EF)),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(25, 0, 25, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: _notes(dark),
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 69),
                    shape: const StadiumBorder(),
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text(
                    'Got it!',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _notes(bool dark) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 280),
        child: Padding(
          padding: const EdgeInsets.only(top: 27, bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _versionBadge(),
              const SizedBox(height: 6),
              Text(release.title,
                  style: TextStyle(
                    color: dark ? Colors.white : Colors.black,
                    fontSize: 28,
                    fontWeight: FontWeight.w500,
                    height: 33 / 28,
                    letterSpacing: 0,
                  )),
              const SizedBox(height: 16),
              Text(release.description,
                  style: TextStyle(
                    color: dark
                        ? Colors.white.withValues(alpha: .87)
                        : const Color(0xFF212121),
                    fontSize: 16,
                    height: 1.2,
                    letterSpacing: 0,
                  )),
            ],
          ),
        ),
      );

  Widget _versionBadge() => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: DecoratedBox(
          decoration: const ShapeDecoration(
            color: Color(0xFFFFEDC2),
            shape: StadiumBorder(),
          ),
          child: Padding(
            padding:
                const EdgeInsets.only(left: 11, right: 16, top: 5, bottom: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome, size: 14, color: Colors.black),
                const SizedBox(width: 5),
                Flexible(
                    child: Text('Version ${release.version}',
                        style: const TextStyle(
                            fontSize: 12,
                            height: 14 / 12,
                            color: Colors.black,
                            letterSpacing: 0))),
              ],
            ),
          ),
        ),
      );
}

class _ChangelogAccent extends CustomPainter {
  const _ChangelogAccent(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..cubicTo(16, 17, 15, 43, 39, 35)
      ..lineTo(66, 24)
      ..cubicTo(79, 18, 93, 28, 91, 43)
      ..lineTo(88, 70)
      ..quadraticBezierTo(87, 86, 103, 90)
      ..lineTo(132, 97)
      ..cubicTo(170, 108, 82, 136, 126, 176)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ChangelogAccent oldDelegate) =>
      color != oldDelegate.color;
}
