import 'package:runshaw/data/repositories/bus_repository.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/utils/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_core.dart';
import 'package:runshaw/utils/models/sync_response.dart';
import 'package:runshaw/utils/models/api_responses.dart';

mixin ApiAuth on ApiCore {
  BusRepository get buses;

  Future<void> loadUser() async {
    await session.restore();
    if (jwt == null) {
      notifyListeners();
      return;
    }
    try {
      final response = await client.get('/api/sync');
      if (response.statusCode != 200) throw Exception('Could not sync account');
      final sync = SyncResponse.fromJson(
        Map<String, dynamic>.from(jsonDecode(response.body) as Map),
      );

      cachedNames = {};
      cachedPfpVersions = {};

      cachedNames[sync.me.id] = sync.me.name;
      cachedPfpVersions[sync.me.id] = sync.me.profilePicVersion;

      cachedFriends = sync.friends.map((friend) {
        final String fId = friend.studentId;
        cachedNames[fId] = friend.name;
        cachedPfpVersions[fId] = friend.profilePicVersion;

        return {
          "userid": fId,
          "status": "accepted",
        };
      }).toList();

      cachedTimetables = sync.timetables;

      buses.seed(sync.subscribedBusStatuses);
      session.authenticated(sync.me);
    } on SessionExpired {
      return;
    }

    try {
      if (!kIsWeb && !Platform.isLinux && currentUser != null) {
        await Posthog().identify(userId: currentUser!.$id, userProperties: {
          "name": currentUser!.name,
          "email": currentUser!.email,
          "student_id": currentUser!.id,
        }, userPropertiesSetOnce: {
          "date_of_first_log_in": DateTime.now().toIso8601String(),
        });
        await Posthog().reloadFeatureFlags();
      }
    } catch (e) {
      debugLog('Could not identify analytics user: $e');
    }
  }

  // Both sign-in screens navigate to SplashPage, which performs the sync once.
  Future<void> loginWithMicrosoft() => session.loginWithMicrosoft();
  Future<void> loginWithBypassSecret(String secret) =>
      session.loginWithBypassSecret(secret);

  Future<void> signOut() async {
    await session.signOut();
    if (!kIsWeb && !Platform.isLinux) await Posthog().reset();
  }

  Future<void> refreshUser() async {
    await loadUser();
  }

  Future<bool> shouldSendNotification() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool("send_notifications") ?? true;
  }

  Future<void> onboardComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("onboarding_complete", true);
    await Posthog().capture(eventName: 'onboard_complete');
  }

  Future<void> closeAccount() async {
    final response = await client.post('/api/auth/close_account');
    if (response.statusCode != 200) throw humanResponse(response.body);
    try {
      await Posthog().capture(eventName: 'account_closed');
    } finally {
      await signOut();
    }
  }

  Future<String> getCode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("code") ?? "000000";
  }

  Future<void> setCode(String code) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString("code", code);
  }

  Future<List<InAppNoticeData>> getInAppNotices() async {
    final response = await apiGet('/api/notices');
    if (response.statusCode != 200) {
      throw "Error fetching in-app notices: ${response.body}";
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((notice) =>
            InAppNoticeData.fromJson(Map<String, dynamic>.from(notice)))
        .toList(growable: false);
  }
}
