import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/app_providers.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/other_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('analytics switch stays visible when toggled and rebuilt',
      (tester) async {
    SharedPreferences.setMockInitialValues({'analytics_opt_out': true});
    final saved = Completer<void>();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('posthog_flutter'),
      (_) => saved.future,
    );
    await tester.pumpWidget(const AppProviders(
      child: MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
        child: SettingsOtherSection(appVersion: 'test'),
      ))),
    ));
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    final tile = find.widgetWithText(SwitchListTile, 'Disable Analytics');
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tester.tap(tile);
    await tester.pump();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(find.byType(LoadingIndicator), findsNothing);
    saved.complete();
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('analytics_opt_out'),
        isFalse);
    await tester.tap(find.text('Simulate offline mode'));
    await tester.pump();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(find.byType(LoadingIndicator), findsNothing);
  });
}
