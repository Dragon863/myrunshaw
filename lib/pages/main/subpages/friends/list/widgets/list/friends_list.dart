import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/friends/list/widgets/list/friend_tile.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

class FriendsList extends StatefulWidget {
  const FriendsList({super.key});

  @override
  State<FriendsList> createState() => _FriendsListState();
}

class _FriendsListState extends State<FriendsList> {
  final inFiveMinutesNotifier = ValueNotifier(false);
  bool freeOnly = false;

  @override
  void dispose() {
    inFiveMinutesNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncCoordinator>();
    final friends = context.read<FriendRepository>().friends;
    final profiles = context.read<ProfileRepository>();
    final tables = context.read<TimetableRepository>();
    return Column(
      children: [
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            title: const Text("Filters"),
            children: [
              ListTile(
                dense: true,
                title: const Text("In 5 minutes"),
                trailing: ValueListenableBuilder<bool>(
                  valueListenable: inFiveMinutesNotifier,
                  builder: (context, inFiveMinutes, _) {
                    return Checkbox(
                      value: inFiveMinutes,
                      onChanged: (bool? value) {
                        inFiveMinutesNotifier.value = value!;
                      },
                    );
                  },
                ),
              ),
              ListTile(
                dense: true,
                title: const Text("Free only"),
                trailing: Checkbox(
                  value: freeOnly,
                  onChanged: (bool? value) {
                    setState(() {
                      freeOnly = value!;
                    });
                  },
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 2),
        Expanded(
          child: LoadingRefreshIndicator(
            onRefresh: () async {
              await sync.refresh();
            },
            child: ValueListenableBuilder<bool>(
              valueListenable: inFiveMinutesNotifier,
              builder: (context, inFive, _) {
                final at =
                    DateTime.now().add(Duration(minutes: inFive ? 5 : 0));
                return ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    for (final friend in friends)
                      FriendTile(
                        key: ValueKey(friend.studentId),
                        uid: friend.studentId,
                        name: friend.name,
                        profilePicUrl: profiles.getPfpUrl(friend.studentId),
                        availability: tables.availability(friend.studentId, at),
                        freeOnly: freeOnly,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
