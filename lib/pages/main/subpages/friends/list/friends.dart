import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/friends/list/widgets/list/friends_list.dart';
import 'package:runshaw/pages/main/subpages/friends/list/widgets/requests/friend_requests_list.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';

class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  Future<void> addFriend(String? studentId) async {
    final normalizedStudentId = studentId?.trim();
    if (normalizedStudentId == null || normalizedStudentId.isEmpty) {
      return;
    }

    final api = context.read<FriendRepository>();
    final response = await api.sendFriendRequest(normalizedStudentId);

    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(response)),
    );

    await Posthog().capture(
      eventName: 'friend_request_sent',
      properties: {
        'student_id': normalizedStudentId,
        'response_message': response,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 6, right: 6),
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 150,
              maxWidth: 700,
            ),
            child: DefaultTabController(
              length: 2,
              child: Scaffold(
                appBar: const TabBar(
                  tabs: [
                    Tab(text: "Friends"),
                    Tab(text: "Requests"),
                  ],
                ),
                body: const TabBarView(
                  children: [
                    Column(
                      children: [
                        Expanded(
                          child: FriendsList(),
                        ),
                      ],
                    ),
                    FriendRequestsList(),
                  ],
                ),
                floatingActionButton: FloatingActionButton.extended(
                  label: const Text("Add"),
                  onPressed: () async {
                    final result = await context.push('/friends/add');
                    if (result is String && result.trim().isNotEmpty) {
                      await addFriend(result);
                    }
                  },
                  icon: const Icon(Icons.add),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
