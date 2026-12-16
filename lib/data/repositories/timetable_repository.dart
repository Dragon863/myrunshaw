import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/models/event.dart';

typedef Availability = ({bool free, String? lesson});

class TimetableRepository {
  TimetableRepository(this._client, this._sync);
  final ApiClient _client;
  final SyncCoordinator _sync;

  List<Event> events({String? userId, bool includeAll = false}) {
    final snapshot = _sync.data;
    final rows = snapshot?.timetables[userId ?? snapshot.me.id]?.events ??
        const <Event>[];
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return rows.where((e) => includeAll || !e.end.isBefore(today)).toList();
  }

  Availability? availability(String id, DateTime at) {
    if (_sync.stale) return null;
    final rows = _sync.data?.timetables[id]?.events;
    if (rows == null || rows.isEmpty || !rows.any((e) => e.end.isAfter(at))) {
      return null;
    }
    final lesson = rows
        .where((e) => !at.isBefore(e.start) && at.isBefore(e.end))
        .firstOrNull;
    return (
      free: lesson == null || lesson.summary.contains('Aspire'),
      lesson: lesson?.summary
    );
  }

  Future<void> associateTimetableUrl(String url) async {
    final response =
        await _client.post('/api/timetable/associate', body: {'url': url});
    if (response.statusCode != 201) throw humanResponse(response.body);
    if (!await _sync.afterChange()) {
      throw 'Timetable linked. Please refresh to load it.';
    }
  }
}
