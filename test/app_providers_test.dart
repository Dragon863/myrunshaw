import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/app_providers.dart';
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/core/auth/token_storage.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/pages/main/subpages/home/home.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'the provider tree updates Home from sync without blocking on notices or fetching buses twice',
      (tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    await TokenStorage().write((jwt: 'demo', refresh: null));
    var name = 'Alex';
    final paths = <String>[];
    final client = ApiClient(transport: MockClient((request) async {
      paths.add(request.url.path);
      if (request.url.path == '/api/notices') return http.Response('[]', 200);
      return http.Response(
          jsonEncode({
            'me': {'studentId': 'TES12312312', 'name': name},
            'friends': [],
            'pendingRequests': [],
            'timetables': {},
            'subscribedBusStatuses': [
              {'key': '42', 'value': 'A1'}
            ],
          }),
          200);
    }));
    late SyncCoordinator sync;
    await tester.pumpWidget(AppProviders(
      createClient: () => client,
      child: ChangeNotifierProvider(
          create: (_) => ThemeProvider(),
          child: MaterialApp(
            home: Builder(builder: (context) {
              sync = context.watch<SyncCoordinator>();
              expect(context.read<SessionManager>(), same(client.session));
              return sync.data == null
                  ? const SizedBox.shrink()
                  : const HomePage();
            }),
          )),
    ));
    await sync.restore();
    sync.refresh();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('The 42 is in bay A1!'), findsOneWidget);
    name = 'Sam';
    sync.refresh();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(find.text('Sam'), findsOneWidget);
    expect(paths.where((p) => p == '/api/sync'), hasLength(2));
    expect(paths, isNot(contains('/api/bus')));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
