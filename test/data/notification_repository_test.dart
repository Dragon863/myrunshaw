import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:runshaw/core/auth/token_storage.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/repositories/notification_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Messaging extends Fake implements FirebaseMessaging {
  final registrations = StreamController<String>.broadcast(sync: true);

  @override
  Stream<String> get onRegistered => registrations.stream;

  @override
  Future<void> register(
      {String? vapidKey, String? serviceWorkerScriptPath}) async {
    expect(registrations.hasListener, isTrue);
    registrations.add('first-fid');
  }
}

class _Storage extends TokenStorage {
  @override
  Future<Tokens?> restore() async => (jwt: 'demo', refresh: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
      'uploads registered and rotated FIDs using the same device preference key',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'notification_device_id': 'saved-device'});
    PackageInfo.setMockInitialValues(
        appName: 'Runshaw',
        packageName: 'runshaw',
        version: '1.0',
        buildNumber: '1',
        buildSignature: '');
    final messaging = _Messaging();
    addTearDown(messaging.registrations.close);
    final requests = <http.Request>[];
    final client = ApiClient(
        storage: _Storage(),
        transport: MockClient((request) async {
          requests.add(request);
          return http.Response('', 204);
        }));
    addTearDown(client.dispose);
    await client.session.restore();
    final repo = NotificationRepository(client, messaging: messaging);
    await repo.registerCurrentDeviceForNotifications();
    await tester.pump();
    messaging.registrations.add('rotated-fid');
    await tester.pump();
    expect(requests.map((r) => jsonDecode(r.body)['fid']),
        ['first-fid', 'rotated-fid']);
    for (final request in requests) {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/notifications/devices/saved-device');
      expect(jsonDecode(request.body), isNot(contains('token')));
    }
    repo.dispose();
    expect(messaging.registrations.hasListener, isFalse);
  });
}
