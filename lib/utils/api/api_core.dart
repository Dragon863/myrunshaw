import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/core/network/api_client.dart' as network;
export 'package:runshaw/core/auth/session_manager.dart' show AccountStatus;
import 'package:runshaw/utils/models/current_user.dart';
import 'package:runshaw/utils/models/sync_response.dart';

abstract class ApiCore extends ChangeNotifier {
  ApiCore(this.client) {
    session.addListener(_sessionChanged);
  }

  final network.ApiClient client;
  SessionManager get session => client.session;
  CurrentUser? get currentUser => session.user;
  AccountStatus get status => session.status;
  String? get jwt => session.jwt;

  void _sessionChanged() {
    if (currentUser == null) {
      onSessionCleared();
      cachedNames.clear();
      cachedPfpVersions.clear();
      cachedFriends = null;
      cachedTimetables.clear();
      caching = null;
      timetableCacheInFlight = null;
    }
    notifyListeners();
  }

  void onSessionCleared();

  @override
  void dispose() {
    session.removeListener(_sessionChanged);
    super.dispose();
  }

  // caches are populated by the /api/sync endpoint
  Map<String, TimetableDocument> cachedTimetables = {};
  Future<void>? timetableCacheInFlight;
  Map<String, int> cachedPfpVersions = {};
  Map<String, String> cachedNames = {};
  List? cachedFriends;
  Future<void>? caching;

  String? get email => currentUser?.email;
  String? get userid => currentUser?.id;
  CurrentUser? get user => currentUser;

  // Compatibility for features still using BaseAPI.
  Future<http.Response> apiGet(String endpoint) => client.get(endpoint);
  Future<http.Response> apiPost(String endpoint,
          {Map<String, dynamic>? body}) =>
      client.post(endpoint, body: body);
  Future<http.Response> apiPut(String endpoint, {Map<String, dynamic>? body}) =>
      client.put(endpoint, body: body);
  Future<http.Response> apiDelete(String endpoint) => client.delete(endpoint);
  Future<http.StreamedResponse> apiMultipart(
          String endpoint, String filePath) =>
      client.multipart(endpoint, filePath);
  String humanResponse(String body) => network.humanResponse(body);
}
