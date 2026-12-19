import 'subpages/home/inapp/updates.dart';
import 'package:go_router/go_router.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_slider_drawer/flutter_slider_drawer.dart';
import 'package:gaimon/gaimon.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/slider/slider_view.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';
import 'package:runshaw/utils/notifications/notification_service.dart';
import 'main_helpers.dart';

class MainPage extends StatefulWidget {
  final String? nextRoute;
  final NotificationDestination? notificationDestination;
  const MainPage({super.key, this.nextRoute, this.notificationDestination});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  final GlobalKey<SliderDrawerState> _sliderDrawerKey =
      GlobalKey<SliderDrawerState>();

  // Replaces _currentIndex and title
  AppDestination _currentDest = AppDestination.home;

  late final AppLifecycleListener _lifecycle;
  bool showNotifs = true;
  bool isDraggable = false;
  bool _isDraggingBanner = false;
  bool _bannerDismissed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      if (mounted) context.read<SyncCoordinator>().refresh();
    });
    _updateDraggable();
    nextRoute();
    _openNotificationDestination();
  }

  void _updateDraggable() {
    // Avoids Platform exception crash on Web
    if (kIsWeb) {
      isDraggable = false;
      return;
    }
    isDraggable = Platform.isIOS && !_currentDest.disableDrag;
  }

  void nextRoute() {
    if (widget.nextRoute != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          switch (widget.nextRoute) {
            case "/bus":
              _currentDest = AppDestination.buses;
            case "/friends":
              _currentDest = AppDestination.friends;
            case "/pay":
              _currentDest = AppDestination.pay;
            default:
              _currentDest = AppDestination.home;
          }
          _updateDraggable();
        });
      });
    }
  }

  void _openNotificationDestination() {
    final destination = widget.notificationDestination;
    if (destination == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        switch (destination.section) {
          case 'bus':
            _currentDest = AppDestination.buses;
          case 'friends':
            _currentDest = AppDestination.friends;
          case 'pay':
            _currentDest = AppDestination.pay;
          default:
            _currentDest = AppDestination.home;
        }
        _updateDraggable();
      });
    });
  }

  String formatSaved(DateTime saved) {
    final raw = timeago.format(saved.toLocal(), locale: 'en_short');
    return raw == 'now' ? 'Last updated just now' : 'Last updated $raw ago';
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncCoordinator>();
    if (sync.data == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && sync.data == null) context.go('/login');
      });
      return const SizedBox.shrink();
    }
    final count = sync.data!.pendingRequests.length;
    final notification = count == 0 ? '' : ' ($count)';
    final themeProvider = context.watch<ThemeProvider>();
    final backgroundColor = themeProvider.isLightMode
        ? Colors.red
        : (themeProvider.amoledEnabled
            ? Colors.black
            : Theme.of(context).colorScheme.surface);

    final main = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            themeProvider.isLightMode ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            if (sync.stale && sync.savedAt != null && !_bannerDismissed)
              Dismissible(
                key: const Key('stale_data'),
                onDismissed: (direction) {
                  sync.refresh();
                  setState(() {
                    _bannerDismissed = true;
                    _isDraggingBanner = false;
                  });
                },
                onUpdate: (details) {
                  final dragging = details.progress > 0;
                  if (dragging != _isDraggingBanner) {
                    setState(() => _isDraggingBanner = dragging);
                  }
                },
                child: Material(
                  color: Colors.white24,
                  borderRadius:
                      BorderRadius.circular(_isDraggingBanner ? 12 : 0),
                  child: Row(
                    children: [
                      const SizedBox(width: 12),
                      Icon(Icons.cloud_off, color: Colors.white, size: 18),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          formatSaved(sync.savedAt!),
                          style: TextStyle(
                            color: Colors.white,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: sync.refresh,
                        child: const Text(
                          'Retry',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ),
                ),
              ),
            Expanded(
                child: Stack(
              children: [
                SliderDrawer(
                  key: _sliderDrawerKey,
                  sliderOpenSize: 200,
                  isDraggable: isDraggable,
                  slider: SliderView(
                    currentDest: _currentDest,
                    notification: notification,
                    showNotifs: showNotifs,
                    drawerAnimationController:
                        _sliderDrawerKey.currentState?.animationController,
                    onItemClick: (destination) async {
                      if (!kIsWeb && !Platform.isLinux) {
                        if (await Gaimon.canSupportsHaptic) Gaimon.selection();
                      }
                      _sliderDrawerKey.currentState?.closeSlider();
                      setState(() {
                        _currentDest = destination;
                        _updateDraggable();
                      });
                    },
                  ),
                  appBar: _currentDest.hideAppBar
                      ? const SizedBox.shrink()
                      : SliderAppBar(
                          config: SliderAppBarConfig(
                            title: Text(
                              _currentDest.getTitle(notification),
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            trailing: Visibility(
                                visible: sync.stale && _bannerDismissed,
                                maintainSize: true,
                                maintainAnimation: true,
                                maintainState: true,
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _bannerDismissed = false),
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 12),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: const ShapeDecoration(
                                      color: Colors.white24,
                                      shape: StadiumBorder(),
                                    ),
                                    child: const Icon(Icons.cloud_off,
                                        size: 16, color: Colors.white),
                                  ),
                                )),
                            backgroundColor: backgroundColor,
                            padding: const EdgeInsets.only(top: 4),
                            drawerIconColor: Colors.white,
                          ),
                        ),
                  child: _currentDest.page,
                ),
                Visibility(
                  visible: _currentDest
                      .hideAppBar, // Menu button handled automatically!
                  child: Positioned(
                    top: 16,
                    left: 16,
                    child: FloatingActionButton(
                      heroTag: "menubtn",
                      tooltip: "Open menu",
                      mini: true,
                      shape: const CircleBorder(),
                      onPressed: () => _sliderDrawerKey.currentState?.toggle(),
                      child: const Icon(Icons.menu, semanticLabel: "Open menu"),
                    ),
                  ),
                ),
              ],
            )),
          ]),
        ),
      ),
    );
    return NoticeGate(child: main);
  }
}
