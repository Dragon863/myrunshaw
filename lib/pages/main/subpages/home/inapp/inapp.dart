import 'package:runshaw/utils/models/api_responses.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:runshaw/pages/main/subpages/home/inapp/inapp_notice.dart';
import 'package:runshaw/data/repositories/notice_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io' show Platform;

void checkInAppAlerts(BuildContext context) async {
  final api = context.read<NoticeRepository>();
  if (context.read<SyncCoordinator>().stale) return;
  final notices =
      await api.getInAppNotices().catchError((_) => <InAppNoticeData>[]);
  if (!context.mounted) return;

  for (final notice in notices) {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String id = 'notice-${notice.id}-shown';

    debugLog("Checking notice $id");

    if (prefs.getBool(id) == null || prefs.getBool(id) == false) {
      final bool isIos = notice.ios;
      final bool isAndroid = notice.android;

      if (isAndroid == false && Platform.isAndroid) {
        debugLog("Skipping notice $id as it is not for Android");
        continue;
      } else if (isIos == false && Platform.isIOS) {
        debugLog("Skipping notice $id as it is not for iOS");
        continue;
      }

      if (notice.expires != null) {
        final DateTime date = notice.expires!;
        final DateTime now = DateTime.now();
        if (now.isAfter(date)) {
          debugLog("Skipping notice $id as it has expired");
          // Notice has expired
          continue;
        }
      }

      if (notice.maxVersion != null) {
        final PackageInfo packageInfo = await PackageInfo.fromPlatform();
        final Version currentVersion = Version.parse(packageInfo.version);

        final Version maxVersion = Version.parse(notice.maxVersion!);
        if (currentVersion > maxVersion) {
          debugLog("Skipping notice $id as the user's version is too high");
          // User's version is too high
          continue;
        }
      }

      if (notice.minVersion != null) {
        final PackageInfo packageInfo = await PackageInfo.fromPlatform();
        final Version currentVersion = Version.parse(packageInfo.version);

        final Version minVersion = Version.parse(notice.minVersion!);
        if (currentVersion < minVersion) {
          debugLog("Skipping notice $id as the user's version is too low");
          // User's version is too low
          continue;
        }
      }

      if (!context.mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.7),
        builder: (BuildContext context) {
          return InAppNotice(data: notice);
        },
      );
    } else {
      // User has already seen this notice
      continue;
    }
  }
}
