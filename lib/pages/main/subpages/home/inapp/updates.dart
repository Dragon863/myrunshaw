import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:runshaw/data/repositories/notice_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/models/notice_response.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'inapp.dart';
import 'update_sheet.dart';

const _lastSeen = 'lastSeenVersion';

class NoticeGate extends StatefulWidget {
  const NoticeGate({required this.child, super.key});
  final Widget child;

  static Future<void> initializeChangelog(SharedPreferences prefs) async {
    if (prefs.containsKey(_lastSeen)) return;
    // 2.4.2 was the last release without version tracking. Check before
    // onboarding so fresh installs start at their actual installed version.
    final onboarded = prefs.getBool('onboarding_complete') ?? false;
    try {
      final baseline =
          onboarded ? '2.4.2' : (await PackageInfo.fromPlatform()).version;
      await prefs.setString(_lastSeen, baseline);
    } catch (error) {
      debugPrint('Could not initialize changelog: $error');
    }
  }

  static Future<void> simulateUpdate(BuildContext context) async {
    if (!kDebugMode) return;
    final gate = context.findAncestorStateOfType<_NoticeGateState>();
    await gate?._check(forceChangelog: true);
  }

  @override
  State<NoticeGate> createState() => _NoticeGateState();
}

class _NoticeGateState extends State<NoticeGate> {
  static const _required = 'criticalUpdate';
  late final SharedPreferences _prefs;
  late final String _version;
  UpdatePrompt? _critical;
  bool _ready = false;
  bool _checked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _version = (await PackageInfo.fromPlatform()).version;
      final saved = _prefs.getString(_required);
      if (saved != null) {
        final update = UpdatePrompt.fromJson(jsonDecode(saved));
        if (update.critical &&
            Version.parse(_version) < Version.parse(update.version)) {
          _critical = update;
        } else {
          await _prefs.remove(_required);
        }
      }
    } catch (error) {
      debugPrint('Could not restore update settings: $error');
      _checked = true;
    }
    if (mounted) setState(() => _ready = true);
  }

  Future<void> _check({bool forceChangelog = false}) async {
    void feedback(String message) {
      if (mounted && forceChangelog) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    }

    if (!mounted) return;
    if (_busy) {
      feedback('Already checking notices.');
      return;
    }
    _busy = true;
    try {
      final result = await context.read<NoticeRepository>().getInAppNotices(
            _version,
            Platform.operatingSystem,
          );
      if (!mounted) return;
      final update = result.update;
      if (result.supported != null) {
        setState(() => _critical = update?.critical == true ? update : null);
        if (_critical != null) {
          await _prefs.setString(_required, jsonEncode(_critical));
          return;
        }
        await _prefs.remove(_required);
      }
      if (!mounted || _critical != null) return;
      if (update?.level == 2) {
        await showDialog<void>(
            context: context, builder: (_) => UpdateDialog(update!));
      }
      if (!mounted) return;
      final release = result.changelog;
      if (release != null &&
          release.version == _version &&
          (forceChangelog ||
              release.shouldShow(_prefs.getString(_lastSeen), _version))) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          backgroundColor: Colors.transparent,
          showDragHandle: false,
          builder: (_) => ChangelogSheet(release),
        );
      } else {
        feedback('No changelog available for version $_version.');
      }
      if (!forceChangelog && result.supported != null) {
        await _prefs.setString(_lastSeen, _version);
      }
      if (mounted) {
        await showInAppAlerts(context, result.notices, Version.parse(_version));
      }
    } catch (error) {
      feedback('Could not check notices. Please try again.');
      debugPrint('Could not check notices: $error');
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stale = context.select<SyncCoordinator, bool>((sync) => sync.stale);
    if (!_ready) return const SizedBox.shrink();
    if (!_checked && !stale) {
      _checked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
    if (_critical != null) {
      return Scaffold(body: UpdateDialog(_critical!, retry: _check));
    }
    return widget.child;
  }
}
