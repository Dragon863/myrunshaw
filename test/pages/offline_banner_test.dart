import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/offline_banner.dart';

void main() {
  late int retries;
  setUp(() => retries = 0);
  Future<void> showBanner(WidgetTester tester,
      {bool reduced = false, double scale = 1, double width = 320}) async {
    await tester.pumpWidget(const SizedBox.shrink());
    var visible = true;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
              disableAnimations: reduced, textScaler: TextScaler.linear(scale)),
          child: SizedBox(
              width: width,
              child: Column(children: [
                StatefulBuilder(
                    builder: (context, update) => visible
                        ? OfflineBanner(
                            savedAt: DateTime.now(),
                            onRetry: () => retries++,
                            onDismiss: () => update(() => visible = false),
                          )
                        : const SizedBox.shrink()),
              ])),
        ),
      ),
    ));
    await tester.pump();
  }

  testWidgets('retry stays open and horizontal swipes only dismiss',
      (tester) async {
    await showBanner(tester, scale: 1.6);
    await tester.pumpAndSettle();
    expect(find.text('Offline, updated just now'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retries, 1);
    expect(find.byType(OfflineBanner), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    for (final dx in [-240.0, 240.0]) {
      await showBanner(tester);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(OfflineBanner), Offset(dx, 0));
      await tester.pumpAndSettle();
      expect(find.byType(OfflineBanner), findsNothing);
    }
    expect(retries, 1);
  });

  testWidgets('full-width bar rounds during a swipe and resets on cancel',
      (tester) async {
    await showBanner(tester, width: 700);
    await tester.pumpAndSettle();
    final bar = find.byWidgetPredicate(
        (w) => w is Material && w.color == const Color(0xff322f30));
    BorderRadiusGeometry corners() =>
        (tester.widget<Material>(bar).shape as RoundedRectangleBorder)
            .borderRadius;
    expect(tester.getSize(bar).width, 700);
    expect(corners(), BorderRadius.zero);
    final drag = await tester.startGesture(tester.getCenter(bar));
    await drag.moveBy(const Offset(50, 0));
    await drag.moveBy(const Offset(30, 0));
    await tester.pumpAndSettle();
    expect(corners(), BorderRadius.circular(12));
    await drag.up();
    await tester.pumpAndSettle();
    expect(corners(), BorderRadius.zero);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  double left(WidgetTester tester) =>
      tester.getTopLeft(find.byIcon(Icons.cloud_off_rounded)).dx;

  testWidgets('hint plays on each appearance and replays on tap except Retry',
      (tester) async {
    for (var i = 0; i < 2; i++) {
      await showBanner(tester);
      final resting = left(tester);
      await tester.pump(const Duration(milliseconds: 1120));
      expect(left(tester), closeTo(resting + 28, .1));
      await tester.pumpAndSettle();
      expect(left(tester), resting);
    }

    final resting = left(tester);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(retries, 1);
    expect(left(tester), resting);
    for (final target in [
      find.text('Offline, updated just now'),
      find.byIcon(Icons.cloud_off_rounded)
    ]) {
      await tester.tap(target);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(left(tester), closeTo(resting + 28, .1));
      await tester.pumpAndSettle();
      expect(left(tester), resting);
    }
    expect(retries, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('reduced motion suppresses automatic and tapped hints',
      (tester) async {
    await showBanner(tester, reduced: true);
    final resting = left(tester);
    await tester.pump(const Duration(milliseconds: 1120));
    expect(left(tester), resting);
    await tester.tap(find.byIcon(Icons.cloud_off_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(left(tester), resting);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
