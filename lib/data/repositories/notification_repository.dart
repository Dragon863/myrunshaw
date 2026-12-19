import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:runshaw/core/network/api_client.dart';

class CurrentDeviceNotificationPreference {
  final bool notificationsEnabled;
  final bool busNotificationsEnabled;

  const CurrentDeviceNotificationPreference({
    required this.notificationsEnabled,
    required this.busNotificationsEnabled,
  });

  factory CurrentDeviceNotificationPreference.fromJson(
      Map<String, dynamic> json) {
    return CurrentDeviceNotificationPreference(
      notificationsEnabled: json['notificationsEnabled'] != false,
      busNotificationsEnabled: json['busNotificationsEnabled'] != false,
    );
  }
}

class NotificationRepository {
  NotificationRepository(this._client, {FirebaseMessaging? messaging})
      : _messaging = messaging;
  final ApiClient _client;
  final FirebaseMessaging? _messaging;

  StreamSubscription<void>? _registration;

  void dispose() {
    _registration?.cancel();
    _registration = null;
  }

  Future<void> registerCurrentDeviceForNotifications() async {
    if (_client.session.jwt == null) return;
    if (_messaging == null &&
        (kIsWeb || !(Platform.isAndroid || Platform.isIOS))) {
      return;
    }

    final messaging = _messaging ?? FirebaseMessaging.instance;
    // Listen first. register() also replays an already registered installation.
    _registration ??= messaging.onRegistered.asyncMap(_uploadFid).listen(
      (_) {},
      onError: (Object error) {
        debugPrint('FCM registration failed: ${error.runtimeType}');
      },
    );
    await messaging.register();
  }

  Future<void> _uploadFid(String fid) async {
    if (fid.isEmpty || _client.session.jwt == null) return;
    final generation = _client.session.generation;
    final deviceId = await _deviceId();
    final details = await _deviceDetails();
    if (generation != _client.session.generation || _registration == null) {
      return;
    }
    final response = await _client.put('/api/notifications/devices/$deviceId',
        body: {'fid': fid, ...details});
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw humanResponse(response.body);
    }
  }

  Future<CurrentDeviceNotificationPreference>
      getCurrentDeviceNotificationPreference() async {
    final deviceId = await _deviceId();
    final response =
        await _client.get('/api/notifications/devices/$deviceId/preferences');
    if (response.statusCode == 404) {
      // device has no existing notification preferences, so use defaults.
      return const CurrentDeviceNotificationPreference(
        notificationsEnabled: true,
        busNotificationsEnabled: true,
      );
    }
    if (response.statusCode != 200) throw humanResponse(response.body);
    return CurrentDeviceNotificationPreference.fromJson(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
  }

  Future<void> setCurrentDeviceBusNotifications(bool enabled) async {
    final deviceId = await _deviceId();
    final response = await _client
        .put('/api/notifications/devices/$deviceId/preferences', body: {
      'busNotificationsEnabled': enabled,
    });
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw humanResponse(response.body);
    }
  }

  Future<String> _deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'notification_device_id';
    final existing = prefs.getString(key);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final id = List.generate(24, (_) => random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    await prefs.setString(key, id);
    return id;
  }

  Future<Map<String, dynamic>> _deviceDetails() async {
    final package = await PackageInfo.fromPlatform();
    final info = DeviceInfoPlugin();
    String name = 'Unknown device';
    String platform = defaultTargetPlatform.name;

    if (Platform.isAndroid) {
      final android = await info.androidInfo;
      name = '${android.manufacturer} ${android.model}'.trim();
      platform = 'android';
    } else if (Platform.isIOS) {
      final ios = await info.iosInfo;
      name = ios.name;
      platform = 'ios';
    }

    return {
      'name': name,
      'platform': platform,
      'appVersion': '${package.version}+${package.buildNumber}',
    };
  }
}
