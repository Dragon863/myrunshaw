import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/friends/list/widgets/requests/friend_req_tile.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

class FriendRequestsList extends StatelessWidget {
  const FriendRequestsList({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncCoordinator>();
    final requests = context.read<FriendRepository>().requests;
    final profiles = context.read<ProfileRepository>();
    return LoadingRefreshIndicator(
      onRefresh: () async {
        await sync.refresh();
      },
      child:
          ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
        for (final request in requests)
          FriendRequestTile(
            key: ValueKey(request.requestId),
            uid: request.senderId,
            name: request.senderName,
            id: request.requestId,
            profilePicUrl: profiles.getPfpUrl(request.senderId),
          ),
        if (requests.isEmpty)
          TextButton(
              onPressed: sync.refresh,
              child: const Text('No friend requests, tap to refresh')),
      ]),
    );
  }
}
