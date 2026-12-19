import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runshaw/core/auth/token_storage.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/data/services/bus_service.dart';
import 'package:runshaw/data/services/sync_service.dart';
import 'package:runshaw/data/sync/snapshot_store.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:shared_preferences/shared_preferences.dart';

String token(String id) => 'a.${base64Url.encode(utf8.encode(jsonEncode({
          'sub': id,
          'exp': 4102444800
        })))}.z';

http.Response payload([String name = 'Alex']) => http.Response(
    jsonEncode({
      'me': {'studentId': 'TES12312312', 'name': name},
      'friends': [
        {'studentId': 'TES45645645', 'name': 'Wren'}
      ],
      'pendingRequests': [
        {'requestId': 1, 'senderId': 'TES78978978', 'senderName': 'Sam'}
      ],
      'subscribedBusStatuses': [
        {'key': '42', 'value': 'A1'}
      ],
      'timetables': {
        for (final id in ['TES12312312', 'TES45645645'])
          id: {
            'data': [
              {
                'summary': 'Class $id',
                'dtstart': {'dt': '20310101T090000'},
                'dtend': {'dt': '20310101T100000'}
              }
            ]
          }
      }
    }),
    200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStorage().write((jwt: token('TES12312312'), refresh: null));
  });

  Future<({ApiClient client, SyncCoordinator sync})> start(
      MockClientHandler handler) async {
    final client = ApiClient(transport: MockClient(handler));
    addTearDown(client.dispose);
    final sync = SyncCoordinator(client.session, SyncService(client),
        SnapshotStore(), BusRepository(BusService(client)));
    addTearDown(sync.dispose);
    await sync.restore();
    return (client: client, sync: sync);
  }

  test('debug offline blocks API calls, ignores late sync and reconnects',
      () async {
    final pending = Completer<http.Response>();
    final entered = Completer<void>();
    var calls = 0;
    final app = await start((_) async {
      if (++calls == 2) {
        entered.complete();
        return pending.future;
      }
      return payload('Sync $calls');
    });
    await app.sync.refresh();
    final lateSync = app.sync.refresh();
    await entered.future;
    await app.sync.setDebugOffline(true);
    pending.complete(payload('Late'));
    expect(await lateSync, isFalse);
    expect(await app.sync.refresh(), isFalse);
    await expectLater(
        app.client.post('/test'), throwsA(isA<http.ClientException>()));
    expect(calls, 2);
    expect(app.sync.stale, isTrue);
    expect(app.sync.data?.me.name, 'Sync 1');

    await app.sync.setDebugOffline(false);
    expect(app.sync.stale, isFalse);
    expect(app.sync.data?.me.name, 'Sync 3');
  });

  testWidgets('startup waits for a fast refresh before showing saved data',
      (tester) async {
    await SnapshotStore().write((
      savedAt: DateTime.now(),
      data: jsonDecode(payload().body) as Map<String, dynamic>
    ));
    final response = Completer<http.Response>();
    final app = await start((_) => response.future);
    var ready = false;
    final startup = app.sync.refreshForStartup().then((_) => ready = true);
    await tester.pump(const Duration(seconds: 1));
    expect(ready, isFalse);
    response.complete(payload('Updated'));
    await tester.pump(const Duration(milliseconds: 1));
    expect(ready, isTrue);
    await startup;
    expect(app.sync.stale, isFalse);
    expect(app.sync.data!.me.name, 'Updated');
  });

  testWidgets('startup falls back at five seconds and reuses the pending sync',
      (tester) async {
    await SnapshotStore().write((
      savedAt: DateTime.now(),
      data: jsonDecode(payload().body) as Map<String, dynamic>
    ));
    final response = Completer<http.Response>();
    var calls = 0;
    final app = await start((_) {
      calls++;
      return response.future;
    });
    var ready = false;
    app.sync.refreshForStartup().then((_) => ready = true);
    await tester.pump(const Duration(milliseconds: 4999));
    expect(ready, isFalse);
    await tester.pump(const Duration(milliseconds: 1));
    expect(ready, isTrue);
    expect(app.sync.data!.me.name, 'Alex');
    expect(app.sync.stale, isTrue);
    expect(app.sync.refreshing, isTrue);
    final retry = app.sync.refresh();
    response.complete(payload('Updated'));
    await tester.pump(const Duration(milliseconds: 1));
    expect(await retry, isTrue);
    expect(app.sync.stale, isFalse);
    expect(app.sync.data!.me.name, 'Updated');
    expect(calls, 1);
  });

  testWidgets('startup keeps waiting when no saved account is available',
      (tester) async {
    final response = Completer<http.Response>();
    final app = await start((_) => response.future);
    var ready = false;
    app.sync.refreshForStartup().then((_) => ready = true);
    await tester.pump(const Duration(seconds: 6));
    expect(ready, isFalse);
    response.complete(payload());
    await tester.pump(const Duration(milliseconds: 1));
    expect(ready, isTrue);
    expect(app.sync.stale, isFalse);
  });

  test('offline availability uses only the matching account’s saved timetable',
      () async {
    final first = await start((_) async => payload());
    expect(await first.sync.refresh(), isTrue);
    final second = await start((_) async => http.Response('', 503));
    final tables = TimetableRepository(second.client, second.sync);
    expect(second.sync.stale, isTrue);
    expect(second.sync.savedAt, first.sync.savedAt);
    expect(tables.events(includeAll: true).single.summary, 'Class TES12312312');
    expect(
        tables.events(userId: 'TES45645645', includeAll: true).single.summary,
        'Class TES45645645');
    expect(tables.availability('TES45645645', DateTime(2031, 1, 1, 8))?.free,
        isTrue);
    expect(await second.sync.refresh(), isFalse);
    expect(tables.availability('TES45645645', DateTime(2031, 1, 1, 9)),
        (free: false, lesson: 'Class TES45645645'));
    expect(
        tables.availability('TES45645645', DateTime(2031, 1, 1, 10)), isNull);
    expect(tables.availability('TES78978978', DateTime(2031, 1, 1, 9)), isNull);
    expect(second.sync.data?.me.name, 'Alex');
    await TokenStorage().write((jwt: token('TES22222222'), refresh: null));
    final third = await start((_) async => payload());
    expect(third.sync.data, isNull);
    expect(await third.sync.refresh(), isFalse);
    expect(third.sync.data, isNull);
  });

  test('concurrent reads share a request and missing timetables are unknown',
      () async {
    var calls = 0;
    final app = await start((_) async {
      calls++;
      return payload();
    });
    await Future.wait([app.sync.refresh(), app.sync.refresh()]);
    expect(calls, 1);
    final tables = TimetableRepository(app.client, app.sync);
    expect(tables.availability('TES45645645', DateTime(2031, 1, 1, 8))?.free,
        isTrue);
    expect(tables.availability('TES45645645', DateTime(2031, 1, 1, 9))?.free,
        isFalse);
    expect(tables.availability('TES78978978', DateTime(2031, 1, 1, 9)), isNull);
    expect(app.sync.data!.pendingRequests.single.senderName, 'Sam');
  });

  test('logout clears persisted data even when an old response arrives later',
      () async {
    final pending = Completer<http.Response>();
    final entered = Completer<void>();
    var calls = 0;
    final app = await start((_) async {
      if (++calls == 1) return payload();
      entered.complete();
      return pending.future;
    });
    await app.sync.refresh();
    final refresh = app.sync.refresh();
    await entered.future;
    await app.client.session.signOut();
    pending.complete(payload('Outdated'));
    expect(await refresh, isFalse);
    expect(app.sync.data, isNull);
    expect(await SnapshotStore().read('TES12312312'), isNull);
  });

  test('a pre-mutation request cannot overwrite the post-mutation snapshot',
      () async {
    final pending = Completer<http.Response>();
    final entered = Completer<void>();
    var calls = 0;
    final app = await start((_) async {
      if (++calls > 1) return payload('New');
      entered.complete();
      return pending.future;
    });
    final old = app.sync.refresh();
    await entered.future;
    expect(await app.sync.afterChange(), isTrue);
    pending.complete(payload('Outdated'));
    expect(await old, isFalse);
    expect(app.sync.data?.me.name, 'New');
  });

  test('rejected friend request preserves existing friends', () async {
    final app = await start((r) async => r.url.path == '/api/sync'
        ? payload()
        : http.Response('{"error":"User not found"}', 404));
    await app.sync.refresh();
    final friends = FriendRepository(app.client, app.sync);
    expect(await friends.sendFriendRequest('TES40440440'), 'User not found');
    expect(friends.friends.single.studentId, 'TES45645645');
  });

  test('unfriending removes cached access even when the subsequent sync fails',
      () async {
    var called = false;
    final app = await start((r) async {
      if (r.url.path == '/api/block') {
        called = true;
        return http.Response('{}', 200);
      }
      return called ? http.Response('', 503) : payload();
    });
    await app.sync.refresh();
    await FriendRepository(app.client, app.sync).blockUser('TES45645645');
    expect(app.sync.data!.friends, isEmpty);
    expect(app.sync.data!.timetables.containsKey('TES45645645'), isFalse);
    expect(await SnapshotStore().read('TES12312312'), isNull);
  });

  test('partial success payload does not overwrite saved timetables', () async {
    var calls = 0;
    final app = await start((_) async => ++calls == 1
        ? payload()
        : http.Response('{"me":{"studentId":"TES12312312"}}', 200));
    await app.sync.refresh();
    expect(await app.sync.refresh(), isFalse);
    expect(app.sync.stale, isTrue);
    expect(app.sync.data!.timetables['TES12312312']!.events.single.summary,
        'Class TES12312312');
    expect((await SnapshotStore().read('TES12312312'))!.data['friends'],
        isNotEmpty);
  });
}
