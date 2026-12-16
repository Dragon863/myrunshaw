import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/notification_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/logging.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:runshaw/utils/notifications/notification_service.dart';

class SplashPage extends StatefulWidget {
  final String? nextRoute;
  final NotificationDestination? notificationDestination;
  const SplashPage({super.key, this.nextRoute, this.notificationDestination});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  String loadingStageText = "";

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      //Just in case the map page is opened which on android can cause the app to stay landscape. weird.
    ]);
    _navigateToHome();
  }

  @override
  void didChangeDependencies() {
    precacheImage(const AssetImage('assets/img/splash-dark.png'), context);
    precacheImage(const AssetImage('assets/img/logo-muted.png'), context);
    super.didChangeDependencies();
  }

  Future<void> _setupAnalytics() async {
    final config = PostHogConfig(MyRunshawConfig.posthogApiKey);
    // configure posthog to capture all errors, including native ones, and lifecycle events
    config.captureApplicationLifecycleEvents = true;
    config.errorTrackingConfig.captureFlutterErrors = true;
    config.errorTrackingConfig.capturePlatformDispatcherErrors = true;
    config.errorTrackingConfig.captureIsolateErrors = true;
    config.errorTrackingConfig.captureNativeExceptions = true;
    config.errorTrackingConfig.captureSilentFlutterErrors = false;
    config.preloadFeatureFlags = true;
    config.host = 'https://eu.i.posthog.com';
    await Posthog().setup(config);

    final prefs = await SharedPreferences.getInstance();
    final optOut = prefs.getBool("analytics_opt_out");
    if (optOut == true) {
      await Posthog().optOut();
      debugLog("Analytics explicitly disabled from prefs");
    } else if (optOut == false) {
      await Posthog().optIn();
    }

    // This is generally too verbose even for debug mode. Uncomment if needed.
    // if (kDebugMode) {
    //   Posthog().debug(true);
    // }
    debugLog("Analytics ready", level: 0);
  }

  Future<bool> isOnBoarded() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return prefs.getBool("onboarding_complete") ?? false;
  }

  Future<void> _navigateToHome() async {
    final sync = context.read<SyncCoordinator>();
    final session = context.read<SessionManager>();
    final notifications = context.read<NotificationRepository>();
    try {
      await sync.restore();
      final onboarded = await isOnBoarded();
      if (!mounted) return;
      if (session.jwt != null) {
        if (sync.data == null || !onboarded) {
          await sync.refresh();
        } else {
          unawaited(sync.refresh());
        }
      }
      if (!mounted) return;
      if (session.jwt == null) {
        context.go('/login');
      } else if (sync.data == null) {
        context.go('/server-issues');
        return;
      } else if (!onboarded) {
        context.go('/onboarding');
      } else {
        context.go('/home', extra: {
          'nextRoute': widget.nextRoute,
          'notificationDestination': widget.notificationDestination,
        });
      }
      unawaited(_startServices(session, notifications));
    } catch (e) {
      if (mounted) context.go('/server-issues');
    }
  }

  Future<void> _startServices(
      SessionManager session, NotificationRepository notifications) async {
    if (session.user != null) {
      unawaited(notifications
          .registerCurrentDeviceForNotifications()
          .catchError((Object e) {
        debugLog('Could not register device: $e');
      }));
    }
    try {
      await _setupAnalytics();
      final user = session.user;
      if (user != null && !kIsWeb && !Platform.isLinux) {
        await Posthog().identify(userId: user.id, userProperties: {
          'name': user.name,
          'email': user.email,
          'student_id': user.id,
        }, userPropertiesSetOnce: {
          'date_of_first_log_in': DateTime.now().toIso8601String()
        });
        await Posthog().reloadFeatureFlags();
        await Posthog().capture(eventName: 'app_opened');
      }
    } catch (e) {
      debugLog('Could not initialise analytics: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.read<ThemeProvider>().isDarkMode
          ? const Color.fromARGB(255, 30, 30, 30)
          : Colors.red,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Spacer(flex: 4),
            context.read<ThemeProvider>().isDarkMode
                ? const CircleAvatar(
                    radius: 130,
                    backgroundImage: AssetImage('assets/img/splash-dark.png'),
                    backgroundColor: Colors.transparent,
                    foregroundColor: Colors.transparent,
                  )
                : const CircleAvatar(
                    radius: 130,
                    backgroundImage: AssetImage('assets/img/logo-muted.png'),
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.red,
                  ),
            SizedBox.square(
              dimension: 56,
              child: LoadingIndicator(
                color: context.read<ThemeProvider>().isLightMode
                    ? Colors.white
                    : null,
              ),
            ),
            const Spacer(flex: 3),
            Text(
              loadingStageText,
              style: TextStyle(
                color: Colors.white,
              ),
            ),
            if (kDebugMode)
              Text(
                "Debug mode!",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            const SizedBox(height: 25),
          ],
        ),
      ),
    );
  }
}
