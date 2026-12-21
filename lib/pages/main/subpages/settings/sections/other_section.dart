import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/pages/main/subpages/home/inapp/updates.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/widgets/runshaw_pay_widget_sync.dart';
import 'package:runshaw/utils/logging.dart';
import 'package:runshaw/utils/wifi/wifi_profile_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsOtherSection extends StatefulWidget {
  final String appVersion;

  const SettingsOtherSection({super.key, required this.appVersion});

  @override
  State<SettingsOtherSection> createState() => _SettingsOtherSectionState();
}

class _SettingsOtherSectionState extends State<SettingsOtherSection> {
  static const _optOutKey = 'analytics_opt_out';
  bool? _optedOut;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadAnalyticsPreference();
  }

  Future<void> _loadAnalyticsPreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Older versions only recorded this preference in PostHog.
      final value = prefs.getBool(_optOutKey) ?? await Posthog().isOptOut();
      if (mounted) setState(() => _optedOut = value);
    } catch (error) {
      debugLog('Could not read analytics preference: $error');
    }
  }

  Future<void> _setOptedOut(bool value) async {
    if (_saving || value == _optedOut) return;
    var appliedValue = _optedOut;
    _saving = true;
    setState(() => _optedOut = value);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value) {
        await Posthog().optOut();
      } else {
        await Posthog().optIn();
      }
      appliedValue = value;
      if (!await prefs.setBool(_optOutKey, value)) {
        throw StateError('Could not save analytics preference');
      }
    } catch (error) {
      debugLog('Could not update analytics preference: $error');
      if (!mounted) return;
      setState(() => _optedOut = appliedValue);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Could not save analytics settings. Please try again.')),
      );
    } finally {
      _saving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      leading: const Icon(Icons.more_horiz),
      title: const Text(
        "Other",
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      children: [
        SwitchListTile(
          title: const Text(
            "Disable Analytics",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          value: _optedOut ?? false,
          onChanged: _optedOut == null ? null : _setOptedOut,
          thumbIcon: const WidgetStateProperty<Icon?>.fromMap({
            WidgetState.selected: Icon(Icons.check),
            WidgetState.any: Icon(Icons.close),
          }),
        ),
        ListTile(
          title: const Text(
            "Reset Profile Picture Cache",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          trailing: const Icon(Icons.delete_outline),
          onTap: () {
            DefaultCacheManager().emptyCache();
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Profile pictures reset!")),
            );
          },
        ),
        if (kDebugMode)
          SwitchListTile(
            title: const Text('Simulate offline mode'),
            subtitle: const Text(
                'Block API requests until switched off or restarted.'),
            value: context.select<SyncCoordinator, bool>((s) => s.debugOffline),
            onChanged: context.read<SyncCoordinator>().setDebugOffline,
          ),
        if (kDebugMode)
          ListTile(
            title: const Text('Simulate app update'),
            subtitle: const Text(
                'Check notices again and show the changelog for this version.'),
            trailing: const Icon(Icons.system_update),
            onTap: () => NoticeGate.simulateUpdate(context),
          ),
        if (kDebugMode && !kIsWeb)
          ListTile(
            title: const Text(
              "Refresh RunshawPay Widget",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
            ),
            subtitle: const Text(
              "Runs the widget sync without using debugger.",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
            trailing: const Icon(Icons.refresh),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              messenger.showSnackBar(
                const SnackBar(
                  content: Text("Refreshing RunshawPay widget..."),
                ),
              );

              final bool success =
                  await RunshawPayWidgetSync.updateBalanceForWidget(
                trigger: 'debug_manual',
              );

              if (!context.mounted) return;
              messenger.showSnackBar(
                SnackBar(
                  content: Text(
                    success
                        ? "RunshawPay widget refresh complete."
                        : "RunshawPay widget refresh failed. Check logs.",
                  ),
                ),
              );
            },
          ),
        ListTile(
          title: const Text(
            "Join college Wi-Fi",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          trailing: const Icon(Icons.wifi),
          onTap: () async {
            final ProfileRepository api = context.read<ProfileRepository>();
            final String? email = api.currentUser?.email;
            if (email == null) {
              // should be impossible, but just in case
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("Couldn't get your email address"),
                ),
              );
              return;
            }
            final pw = await promptForNetworkPassword(context, email);
            if (pw != null && pw.isNotEmpty) {
              try {
                await WifiProfileService()
                    .configure(username: email, password: pw);
              } on WifiProfileException catch (e) {
                if (!e.cancelled && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        "Failed to configure Wi-Fi profile: ${e.message}",
                      ),
                    ),
                  );
                }
              }
            }
          },
        ),
        ListTile(
          title: const Text(
            "Report Bug",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          trailing: const Icon(Icons.bug_report_outlined),
          onTap: () async {
            final Uri emailUri = Uri(
              scheme: 'mailto',
              path: 'hi@danieldb.uk',
              query:
                  "subject=My Runshaw Bug Report&body=App version: ${widget.appVersion}\nBefore sending, please check you are on the latest version of the app from the App Store or Google Play Store. Describe the bug you encountered here:",
            );
            await launchUrl(emailUri, mode: LaunchMode.externalApplication);
          },
        ),
        ListTile(
          title: const Text(
            "Official Student Portal",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          trailing: const Icon(Icons.school_outlined),
          onTap: () async {
            Uri url = Uri.parse('https://studentportal.runshaw.ac.uk');
            if (!kIsWeb) {
              if (Platform.isAndroid) {
                url = Uri.parse(
                    'https://play.google.com/store/apps/details?id=uk.ac.runshaw.studentportal.app9173&hl=en_GB');
              } else if (Platform.isIOS) {
                url = Uri.parse(
                    'https://apps.apple.com/gb/app/runshaw-student-portal/id6446140462');
              }
            }
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
            } else {
              throw 'Could not launch $url';
            }
          },
        ),
      ],
    );
  }
}
