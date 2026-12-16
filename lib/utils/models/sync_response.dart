import 'api_responses.dart';
import 'dart:convert';

import 'package:runshaw/utils/models/current_user.dart';
import 'package:runshaw/utils/models/event.dart';

/// typed representation of the `/api/sync` response
class SyncResponse {
  SyncResponse({
    required this.me,
    required this.friends,
    required this.pendingRequests,
    required this.subscribedBusStatuses,
    required this.timetables,
  });

  final CurrentUser me;
  final List<SyncFriend> friends;
  final List<SyncFriendRequest> pendingRequests;
  final Map<String, String?> subscribedBusStatuses;
  final Map<String, TimetableDocument> timetables;

  late final Map<String, int> profileVersions = Map.unmodifiable({
    me.id: me.profilePicVersion,
    for (final f in friends) f.studentId: f.profilePicVersion,
  });

  SyncResponse without({String? friendId, int? requestId}) => SyncResponse(
        me: me,
        friends:
            List.unmodifiable(friends.where((f) => f.studentId != friendId)),
        pendingRequests: List.unmodifiable(pendingRequests
            .where((r) => r.requestId != requestId && r.senderId != friendId)),
        subscribedBusStatuses: subscribedBusStatuses,
        timetables: Map.unmodifiable({...timetables}..remove(friendId)),
      );

  factory SyncResponse.fromJson(Map<String, dynamic> json) {
    if (json['me'] is! Map ||
        json['friends'] is! List ||
        json['pendingRequests'] is! List ||
        json['subscribedBusStatuses'] is! List ||
        json['timetables'] is! Map) {
      throw const FormatException('Incomplete account sync');
    }
    final me = CurrentUser.fromJson(_asJsonMap(json['me']));
    final friends = List<SyncFriend>.unmodifiable(
      (json['friends'] as List).map((f) => SyncFriend.fromJson(_asJsonMap(f))),
    );
    final allowed = {me.id, for (final friend in friends) friend.studentId};
    final tables = _asJsonMap(json['timetables']);
    return SyncResponse(
      me: me,
      friends: friends,
      pendingRequests: List.unmodifiable((json['pendingRequests'] as List)
          .map((r) => SyncFriendRequest.fromJson(_asJsonMap(r)))),
      subscribedBusStatuses: Map.unmodifiable({
        for (final entry in json['subscribedBusStatuses'] as List)
          entry['key'] as String: BusArrival.parseBay(entry['value']),
      }),
      timetables: Map.unmodifiable({
        for (final id in allowed)
          if (tables.containsKey(id))
            id: TimetableDocument.fromJsonValue(tables[id]),
      }),
    );
  }
}

class SyncFriendRequest {
  const SyncFriendRequest({
    required this.requestId,
    required this.senderId,
    required this.senderName,
    required this.createdAt,
  });

  final int requestId;
  final String senderId;
  final String senderName;
  final DateTime? createdAt;

  factory SyncFriendRequest.fromJson(Map<String, dynamic> json) =>
      SyncFriendRequest(
        requestId: _asInt(json['requestId']),
        senderId: json['senderId']?.toString() ?? '',
        senderName: json['senderName']?.toString() ?? '',
        createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      );
}

class SyncFriend {
  const SyncFriend({
    required this.studentId,
    required this.name,
    required this.profilePicVersion,
  });

  final String studentId;
  final String name;
  final int profilePicVersion;

  factory SyncFriend.fromJson(Map<String, dynamic> json) => SyncFriend(
        studentId: json['studentId']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        profilePicVersion: _asInt(json['profilePicVersion']),
      );
}

class TimetableDocument {
  const TimetableDocument({required this.events});

  final List<Event> events;

  factory TimetableDocument.fromJsonValue(Object? value) {
    Object? decoded = value;
    if (decoded is String) {
      try {
        decoded = jsonDecodeString(decoded);
      } on FormatException {
        return const TimetableDocument(events: []);
      }
    }

    final json = _asJsonMap(decoded);
    final data = json['data'];
    if (data is! List) return const TimetableDocument(events: []);

    final events = <Event>[];
    for (final item in data) {
      if (item is! Map) continue;
      try {
        events.add(Event.fromTimetableJson(_asJsonMap(item)));
      } on FormatException {
        // Ignore malformed rows as the previous parser did by failing to
        // construct a usable timetable response.
      }
    }
    return TimetableDocument(events: List.unmodifiable(events));
  }
}

Map<String, dynamic> _asJsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return value.map((key, value) => MapEntry('$key', value));
  return const {};
}

int _asInt(Object? value) => value is int ? value : int.tryParse('$value') ?? 0;

Object? jsonDecodeString(String value) {
  return jsonDecode(value);
}
