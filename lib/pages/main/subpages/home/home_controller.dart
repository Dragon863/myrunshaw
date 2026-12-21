import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:runshaw/pages/main/subpages/timetable/widgets/extensions.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/models/event.dart';
import 'package:runshaw/utils/models/event_category.dart';

class BusBayInfo {
  final String busNumber;
  final String bay;
  final Color color;

  const BusBayInfo({
    required this.busNumber,
    required this.bay,
    required this.color,
  });
}

class FreeFriendInfo {
  final String uid;
  final String name;
  final String pfpUrl;

  const FreeFriendInfo({
    required this.uid,
    required this.name,
    required this.pfpUrl,
  });
}

/// Synchronous projections of the latest snapshot. Each section updates
/// independently of the network and other sections.
class HomeController {
  HomeController(this.sync, this.profiles, this.tables, this.friends);
  final SyncCoordinator sync;
  final ProfileRepository profiles;
  final TimetableRepository tables;
  final FriendRepository friends;

  String get name {
    final value = profiles.currentUser?.name;
    return value == null || value.isEmpty ? 'Name not set' : value;
  }

  String get userId => profiles.currentUser?.id ?? '';
  String get pfpUrl => profiles.getPfpUrl(userId);
  late final List<Event> events = tables.events().sortEvents();
  late final Event? next = events
      .fillGaps()
      .sortEvents()
      .where((event) => event.start.isAfter(DateTime.now()))
      .firstOrNull;
  String get nextLesson => next?.summary ?? 'No Event';
  String get nextDetails {
    final event = next;
    if (event == null) return '';
    final description =
        event.description?.replaceAll('Teacher: ', '') ?? 'No Description';
    return event.location?.isNotEmpty == true
        ? '$description in ${event.location}'
        : description;
  }

  String get timeUntilNext => timeago.format(next?.start ?? DateTime.now(),
      locale: 'en_short', allowFromNow: true);

  Color get nextLessonColor =>
      next == null ? Colors.green : categoriseEvent(next!).color;

  List<FreeFriendInfo> get freeFriendsData {
    final now = DateTime.now();
    return [
      for (final friend in friends.friends)
        if (tables.availability(friend.studentId, now)?.free == true)
          FreeFriendInfo(
            uid: friend.studentId,
            name: friend.name,
            pfpUrl: profiles.getPfpUrl(friend.studentId),
          ),
    ];
  }

  Future<List<BusBayInfo>> busCards(BusRepository buses) async {
    if (sync.stale || (!kDebugMode && DateTime.now().hour >= 17)) return [];
    final bays = await buses.homeBays(allowCache: true);
    final ids = bays.keys.toList()..sort();
    final colors = MyRunshawConfig.busBayColors;
    return [
      for (final (i, id) in ids.indexed)
        if (bays[id] case final String bay)
          BusBayInfo(busNumber: id, bay: bay, color: colors[i % colors.length]),
    ];
  }
}
