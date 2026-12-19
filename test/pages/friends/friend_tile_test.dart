import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/subpages/friends/list/widgets/list/friend_tile.dart';

void main() {
  testWidgets(
      'FriendTile renders sync data immediately, without a network lookup',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: FriendTile(
      uid: 'TES45645645',
      name: 'Alice',
      profilePicUrl: 'https://example.com/avatar.jpg',
      freeOnly: false,
      availability: null,
    ))));
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Availability unknown'), findsOneWidget);
    expect(find.text('Currently Free'), findsNothing);
  });

  testWidgets('Free only hides friends with missing timetables',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: FriendTile(
      uid: 'TES45645645',
      name: 'Alice',
      profilePicUrl: 'https://example.com/avatar.jpg',
      freeOnly: true,
      availability: null,
    ))));
    expect(find.byType(ListTile), findsNothing);
  });
}
