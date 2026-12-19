import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/notice_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/pages/main/subpages/home/inapp/updates.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/other_section.dart';
import 'package:runshaw/utils/models/notice_response.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Sync extends ChangeNotifier implements SyncCoordinator {
  @override
  bool stale = false;

  @override
  bool get debugOffline => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notices implements NoticeRepository {
  NoticeResponse response = const NoticeResponse([], true, null, null);
  int requests = 0;

  @override
  Future<NoticeResponse> getInAppNotices(
      String version, String platform) async {
    requests++;
    return response;
  }
}

void main() {
  final notices = _Notices();
  final sync = _Sync();

  Future<void> open(WidgetTester tester,
      {Widget child = const Text('Home')}) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<NoticeRepository>.value(value: notices),
        ChangeNotifierProvider<SyncCoordinator>.value(value: sync),
      ],
      child: MaterialApp(home: NoticeGate(child: child)),
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
        appName: 'Runshaw',
        packageName: 'test',
        version: '2.10.0',
        buildNumber: '1',
        buildSignature: '');
    sync.stale = false;
    notices.requests = 0;
  });

  test('legacy notices do not revoke an update', () {
    expect(NoticeResponse.fromJson([]).supported, isNull);
  });

  testWidgets('critical survives offline restart until revoked',
      (tester) async {
    notices.response = NoticeResponse.fromJson({
      'notices': [],
      'supported': false,
      'update': {'level': 3, 'version': '3.0.0', 'reason': 'Required'},
    });
    await open(tester);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Maybe later'), findsNothing);
    sync.stale = true;
    await open(tester);
    expect(find.text('Update required'), findsOneWidget);
    expect(notices.requests, 1);
    notices.response = const NoticeResponse([], true, null, null);
    await tester.tap(find.text('Check again'));
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('major is dismissible and installed notes appear once',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastSeenVersion', '2.9.0');
    notices.response = const NoticeResponse([],
        false,
        UpdatePrompt('3.0.0', 2, 'New version'),
        Changelog('2.10.0', 'Notes', 'Changes'));
    await open(tester);
    await tester.tap(find.text('Maybe later'));
    await tester.pumpAndSettle();
    expect(find.text('Notes'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    notices.response =
        NoticeResponse([], true, null, notices.response.changelog);
    await open(tester);
    expect(find.text('Notes'), findsNothing);
    expect(notices.requests, 2);
  });

  testWidgets('debug update refetches installed notes even when already seen',
      (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastSeenVersion', '2.10.0');
    await prefs.setBool('analytics_opt_out', true);
    notices.response = const NoticeResponse(
        [], true, null, Changelog('2.10.0', 'Original', 'Changes'));
    await open(tester,
        child: const Scaffold(
            body: SingleChildScrollView(
          child: SettingsOtherSection(appVersion: 'v2.10.0'),
        )));
    expect(find.text('Original'), findsNothing);
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    notices.response = const NoticeResponse(
        [], true, null, Changelog('2.10.0', 'From server', 'Changes'));
    await tester.tap(find.text('Simulate app update'));
    await tester.pumpAndSettle();
    expect(notices.requests, 2);
    expect(find.text('From server'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(prefs.getString('lastSeenVersion'), '2.10.0');
    notices.response = const NoticeResponse([], true, null, null);
    await tester.tap(find.text('Simulate app update'));
    await tester.pumpAndSettle();
    expect(find.text('No changelog available for version 2.10.0.'),
        findsOneWidget);
  });

  test('no changelog on fresh install or downgrade', () {
    const release = Changelog('2.10.0', 'Notes', 'Changes');
    expect(release.shouldShow(null, '2.10.0'), isFalse);
    expect(release.shouldShow('3.0.0', '2.10.0'), isFalse);
  });
}
