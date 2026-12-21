import 'package:runshaw/data/services/bus_service.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runshaw/core/auth/token_storage.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/data/services/sync_service.dart';
import 'package:runshaw/data/sync/snapshot_store.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:shared_preferences/shared_preferences.dart';

String jwt(String prefix) =>
    '$prefix.${base64Url.encode(utf8.encode('{"exp":4102444800,"sub":"TES12312312"}'))}.sig';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final original = jwt('old');
  final rotated = jwt('new');
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({
      'jwt_token': original,
      'ms_refresh_token': 'old-refresh',
    });
  });

  ApiClient create(MockClientHandler handler) {
    final client = ApiClient(transport: MockClient(handler));
    addTearDown(client.dispose);
    return client;
  }

  test('migration preserves the widget token and sign-out clears user state',
      () async {
    final api = create((request) async {
      expect(request.headers['Authorization'], 'Bearer $original');
      return http.Response(
          '{"me":{"studentId":"TES12312312"},"friends":[],"timetables":{},"pendingRequests":[],"subscribedBusStatuses":[{"key":"42","value":"0"}]}',
          200);
    });
    final buses = BusRepository(BusService(api));
    final sync =
        SyncCoordinator(api.session, SyncService(api), SnapshotStore(), buses);
    addTearDown(sync.dispose);
    await sync.restore();
    expect(await sync.refresh(), isTrue);
    expect(api.session.status, AccountStatus.authenticated);
    expect(api.session.user?.id, 'TES12312312');
    expect(await buses.homeBays(allowCache: true), {'42': null});
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    expect(
        await TokenStorage().read(), (jwt: original, refresh: 'old-refresh'));
    await api.session.signOut();
    expect(await TokenStorage().read(), isNull);
    expect(sync.data, isNull);
    expect(api.session.user?.id, isNull);
    expect(api.session.status, AccountStatus.unauthenticated);
  });

  test('concurrent 401s share one renewal, preserving request bodies',
      () async {
    var renewals = 0;
    var retries = 0;
    final api = create((request) async {
      if (request.url.path.endsWith('/token')) {
        renewals++;
        expect(request.bodyFields['refresh_token'], 'old-refresh');
        return http.Response(
            '{"id_token":"id","refresh_token":"rotated"}', 200);
      }
      if (request.url.path.endsWith('/login')) {
        expect(request.headers.containsKey('Authorization'), isFalse);
        return http.Response('{"token":"$rotated"}', 200);
      }
      expect(jsonDecode(request.body), {'bus_number': 'A'});
      if (request.headers['Authorization'] == 'Bearer $original') {
        return http.Response('', 401);
      }
      expect(request.headers['Authorization'], 'Bearer $rotated');
      retries++;
      return http.Response('{}', 200);
    });
    await api.session.restore();
    await Future.wait([
      for (var i = 0; i < 2; i++) api.post('/test', body: {'bus_number': 'A'})
    ]);
    expect(renewals, 1);
    expect(retries, 2);
    expect(await TokenStorage().read(), (jwt: rotated, refresh: 'rotated'));
  });

  test('temporary refresh error retains credentials', () async {
    final api = create((r) async =>
        http.Response('', r.url.path.endsWith('/token') ? 503 : 401));
    await api.session.restore();
    await expectLater(api.get('/test'), throwsException);
    expect((await TokenStorage().read())?.jwt, original);
  });

  test('invalid grant clears both credentials', () async {
    final api = create((r) async => r.url.path.endsWith('/token')
        ? http.Response('{"error":"invalid_grant"}', 400)
        : http.Response('', 401));
    await api.session.restore();
    await expectLater(api.get('/test'), throwsA(isA<SessionExpired>()));
    expect(await TokenStorage().read(), isNull);
  });

  test('logout during renewal cannot restore the previous account', () async {
    final pending = Completer<http.Response>();
    final api = create((r) => pending.future);
    await api.session.restore();
    final renewal = api.session.renew(original);
    await api.session.signOut();
    pending.complete(http.Response('{"id_token":"id"}', 200));
    await renewal;
    expect(await TokenStorage().read(), isNull);
    expect(api.session.jwt, isNull);
  });
}
