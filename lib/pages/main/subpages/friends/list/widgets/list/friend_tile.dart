import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/individual_friend.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/utils/pfp_helper.dart';

class FriendTile extends StatelessWidget {
  const FriendTile(
      {super.key,
      required this.uid,
      required this.name,
      required this.profilePicUrl,
      required this.freeOnly,
      required this.availability});
  final String uid;
  final String name;
  final String profilePicUrl;
  final bool freeOnly;
  final Availability? availability;

  void pushPage(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => IndividualFriendPage(
            userId: uid, name: name, profilePicUrl: profilePicUrl)));
  }

  @override
  Widget build(BuildContext context) {
    final free = availability?.free ?? false;
    if (freeOnly && !free) return const SizedBox.shrink();
    final statusIcon = switch (availability?.free) {
      null => const Icon(Icons.question_mark,
          color: Colors.orange, semanticLabel: 'Availability unknown'),
      true => const Icon(Icons.event_available,
          color: Colors.green, semanticLabel: 'Currently free'),
      false => const Icon(Icons.event_busy,
          color: Colors.red, semanticLabel: 'Currently busy'),
    };
    return ListTile(
      leading: CircleAvatar(
        foregroundImage: CachedNetworkImageProvider(
          profilePicUrl,
          errorListener: (error) {},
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
      subtitle: free
          ? const Text('Currently Free')
          : Text(availability?.lesson ?? 'Availability unknown'),
      onTap: () => pushPage(context),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          statusIcon,
          const SizedBox(width: 10),
          ExcludeSemantics(
            child: IconButton(
              onPressed: () => pushPage(context),
              icon: const Icon(Icons.keyboard_arrow_right),
            ),
          )
        ],
      ),
    );
  }
}
