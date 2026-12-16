import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/utils/pfp_helper.dart';

class FriendRequestTile extends StatefulWidget {
  final String uid;
  final String name;
  final String? profilePicUrl;
  final int id;

  const FriendRequestTile({
    super.key,
    required this.uid,
    required this.name,
    required this.id,
    this.profilePicUrl,
  });

  @override
  State<FriendRequestTile> createState() => _FriendRequestTileState();
}

class _FriendRequestTileState extends State<FriendRequestTile> {
  bool disableButtons = false;

  Future<void> respond(bool accept) async {
    if (disableButtons) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => disableButtons = true);
    final ok = await context
        .read<FriendRepository>()
        .respondToFriendRequest(accept, widget.id);
    if (mounted) setState(() => disableButtons = false);
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(
          content: Text(ok
              ? "${accept ? 'Accepted' : 'Declined'} friend request from ${widget.name}!"
              : 'Could not respond. Please retry.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.name.isEmpty ? 'Unknown' : widget.name;
    return ListTile(
      leading: CircleAvatar(
        foregroundImage: widget.profilePicUrl == null
            ? null
            : CachedNetworkImageProvider(
                widget.profilePicUrl!,
                cacheKey: widget.uid,
              ),
        child: Text(
          getFirstNameCharacter(name),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(name),
      subtitle: const Text("Received"),
      trailing: !disableButtons
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: () async => await respond(true),
                  style: const ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(Colors.green),
                  ),
                  child: const Text("Accept"),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: "Decline friend request",
                  onPressed: () async => await respond(false),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.red,
                    semanticLabel: "Decline friend request",
                  ),
                ),
              ],
            )
          : null,
    );
  }
}
