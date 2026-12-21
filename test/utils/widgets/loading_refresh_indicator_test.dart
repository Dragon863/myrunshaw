import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

void main() {
  for (final physics in [
    const ClampingScrollPhysics(),
    const BouncingScrollPhysics(),
  ]) {
    testWidgets('pull, cancel and refresh with $physics', (tester) async {
      final completion = Completer<void>();
      var calls = 0;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: LoadingRefreshIndicator(
            onRefresh: () {
              calls++;
              return completion.future;
            },
            child: ListView(
              physics: AlwaysScrollableScrollPhysics(parent: physics),
            ),
          ),
        ),
      ));

      final list = find.byType(ListView);
      final indicator = find.byType(LoadingIndicator);
      expect(indicator, findsNothing);

      final gesture = await tester.startGesture(tester.getCenter(list));
      await gesture.moveBy(const Offset(0, 30));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(tester.widget<LoadingIndicator>(indicator).value,
          inExclusiveRange(0, 1));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(indicator, findsNothing);
      expect(calls, 0);

      await tester.drag(list, const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 1);
      expect(tester.widget<LoadingIndicator>(indicator).value, isNull);
      expect(find.byType(RefreshProgressIndicator), findsNothing);

      completion.complete();
      await tester.pumpAndSettle();
      expect(indicator, findsNothing);
    });
  }
}
