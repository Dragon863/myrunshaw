import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/models/current_user.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ProfileRepository {
  ProfileRepository(this._client, this._sync);
  final ApiClient _client;
  final SyncCoordinator _sync;
  CurrentUser? get currentUser => _sync.data?.me;

  String getPfpUrl(String id) {
    final version = _sync.data?.profileVersions[id];
    return 'https://s3.danieldb.uk/profiles/$id.webp?v=${version ?? 0}';
  }

  Future<void> updateName(String name) async {
    final response =
        await _client.post('/api/users/me/name', body: {'new_name': name});
    if (response.statusCode != 200) throw humanResponse(response.body);
    await _sync.afterChange();
  }

  Future<void> uploadPhoto(String path) async {
    final response = await http.Response.fromStream(
        await _client.multipart('/api/users/me/profile-pic', path));
    if (response.statusCode != 200) throw humanResponse(response.body);
    await _sync.afterChange();
  }

  Future<void> deletePhoto() async {
    final response = await _client.delete('/api/users/me/profile-pic');
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw humanResponse(response.body);
    }
    await _sync.afterChange();
  }

  Future<void> signOut() async {
    final id = currentUser?.id;
    await _client.session.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('code');
    if (id != null) await prefs.remove('code.$id');
    if (!kIsWeb && !Platform.isLinux) await Posthog().reset();
  }

  Future<void> onboardComplete() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool("onboarding_complete", true);
    await Posthog().capture(eventName: 'onboard_complete');
  }

  Future<void> closeAccount() async {
    final response = await _client.post('/api/auth/close_account');
    if (response.statusCode != 200) throw humanResponse(response.body);
    try {
      await Posthog().capture(eventName: 'account_closed');
    } finally {
      await signOut();
    }
  }

  Future<String> getCode() async {
    final id = currentUser!.id;
    final prefs = await SharedPreferences.getInstance();
    // Older versions stored the badge suffix under one global key.
    final legacy = prefs.getString('code');
    if (legacy != null) {
      await prefs.setString('code.$id', legacy);
      await prefs.remove('code');
    }
    return prefs.getString('code.$id') ?? '000000';
  }

  Future<void> setCode(String code) async {
    final id = currentUser!.id;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('code.$id', code);
  }
}
