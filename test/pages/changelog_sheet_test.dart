import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/subpages/home/inapp/update_sheet.dart';
import 'package:runshaw/utils/models/notice_response.dart';
import 'package:flutter/services.dart';

void main() {
  testWidgets('reference sheet', (tester) async {
    final font = FontLoader('Rubik');
    for (final weight in ['Regular', 'Medium', 'Bold']) {
      font.addFont(rootBundle.load('assets/fonts/Rubik-$weight.ttf'));
    }
    await font.load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
    await tester.pumpWidget(MaterialApp(
        theme: ThemeData(fontFamily: 'Rubik'),
        home: const Center(
            child: RepaintBoundary(
                child: SizedBox(
                    width: 449,
                    child: ChangelogSheet(Changelog(
                        '2.5.0',
                        'Offline mode, new Home',
                        'Hi! You might notice some changes; in this version there is a new UI on the home page, experimental support for using the app offline, and a fix for updating profile pictures on some phones.')))))));
    await tester.pumpAndSettle();
    await expectLater(
        find.byType(ChangelogSheet), matchesGoldenFile('sheet_preview.png'));
  });

  testWidgets('long notes scroll while the button stays visible', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Center(
            child: SizedBox(
                width: 320,
                height: 400,
                child: MediaQuery(
                    data: const MediaQueryData(
                        textScaler: TextScaler.linear(1.8)),
                    child: ChangelogSheet(Changelog('2.5.0', 'New features',
                        'Long release notes. ' * 80)))))));
    final button = find.text('Got it!');
    expect(button.hitTestable(), findsOneWidget);
    final position = tester.getCenter(button);
    await tester.drag(
        find.byType(SingleChildScrollView), const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(tester.getCenter(button), position);
    expect(tester.getTopLeft(find.text('New features')).dy, lessThan(100));
  });
}
