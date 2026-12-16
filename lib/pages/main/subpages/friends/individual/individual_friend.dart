import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/helpers.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/split/split_timetable.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/user_info/user_info.dart';
import 'package:runshaw/pages/main/subpages/timetable/subpages/individual_event.dart';
import 'package:runshaw/pages/main/subpages/timetable/widgets/events_card.dart';
import 'package:runshaw/pages/main/subpages/timetable/widgets/extensions.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/utils/models/event.dart';
import 'package:runshaw/utils/models/event_category.dart';
import 'package:runshaw/utils/pfp_helper.dart';
import 'package:runshaw/utils/theme/appbar.dart';

class IndividualFriendPage extends StatefulWidget {
  final String userId;
  final String name;
  final String profilePicUrl;

  const IndividualFriendPage({
    super.key,
    required this.userId,
    required this.name,
    required this.profilePicUrl,
  });

  @override
  State<IndividualFriendPage> createState() => _IndividualFriendPageState();
}

class _IndividualFriendPageState extends State<IndividualFriendPage> {
  String? bus;

  @override
  void initState() {
    super.initState();
    _loadBus();
  }

  Future<void> _refresh() async {
    await Future.wait<void>(
        [_loadBus(), context.read<SyncCoordinator>().refresh().then((_) {})]);
  }

  Future<void> _loadBus() async {
    try {
      final number =
          await context.read<BusRepository>().getBusFor(widget.userId);
      if (mounted) setState(() => bus = number);
    } catch (_) {
      if (mounted) setState(() => bus = 'Unavailable');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncCoordinator>();
    final events =
        context.read<TimetableRepository>().events(userId: widget.userId);
    final currentEvent = sync.stale || events.isEmpty
        ? 'Unavailable'
        : _currentEventLabel(events);
    return Scaffold(
      appBar: RunshawAppBar(
        title: widget.name,
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => UserInfoPage(
                    id: widget.userId,
                    name: widget.name,
                    profilePicUrl: widget.profilePicUrl,
                    bus: bus ?? "Not set",
                  ),
                ),
              );
            },
            icon: CircleAvatar(
              radius: 18,
              backgroundColor: Colors.white,
              child: CircleAvatar(
                radius: 16,
                foregroundImage: CachedNetworkImageProvider(
                  widget.profilePicUrl,
                  errorListener: (error) {},
                ),
                child: Text(
                  getFirstNameCharacter(widget.name),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.only(top: 8.0),
        child: Center(
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(
                  minWidth: 150,
                  maxWidth: 700,
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Card(
                          elevation: 1,
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Now:',
                                  style: TextStyle(),
                                ),
                                Text(
                                  currentEvent,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Card(
                        elevation: 1,
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => SplitTimetablePage(
                                  friendId: widget.userId,
                                  friendName: widget.name,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(9),
                          child: Padding(
                            padding: const EdgeInsets.all(4.0),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                const SizedBox(height: 4),
                                const Icon(Icons.vertical_split),
                                const SizedBox(height: 4),
                                Text(
                                  "Split",
                                  style: TextStyle(),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 6),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 150,
                        maxWidth: 700,
                      ),
                      child: ListView(
                        children: events.isEmpty
                            ? [
                                const SizedBox(height: 20),
                                const Text(
                                  "No timetable available.",
                                  textAlign: TextAlign.center,
                                )
                              ]
                            : events
                                .fillGaps()
                                .sortEvents()
                                .groupByDay()
                                .entries
                                .map((entry) {
                                final date = entry.key;
                                final events = entry.value;
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Text(
                                        formatDayTitle(date),
                                        style: TextStyle(
                                          fontSize: 18,
                                        ),
                                      ),
                                    ),
                                    ...events.map(
                                      (event) =>
                                          _buildEventCard(context, event),
                                    ),
                                  ],
                                );
                              }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventCard(BuildContext context, Event event) {
    final category = categoriseEvent(event);
    final displayEvent = _displayEvent(event, category);
    final isExam = category == EventCategory.exam;

    return EventsCard(
      lessonName: isExam ? 'Exam' : displayEvent.summary,
      roomAndTeacher: _eventDetails(displayEvent),
      timing: humaniseTime(displayEvent.start, displayEvent.end),
      color: category.color,
      onTap: () => _openEvent(context, displayEvent, category),
    );
  }

  Event _displayEvent(Event event, EventCategory category) {
    if (category != EventCategory.appointment) return event;

    return Event(
      summary: 'Busy',
      description: '',
      location: '',
      start: event.start,
      end: event.end,
      uid: event.uid,
    );
  }

  String _currentEventLabel(List<Event> events) {
    final now = DateTime.now();
    final currentEvent = events.firstWhere(
      (event) => event.start.isBefore(now) && event.end.isAfter(now),
      orElse: () => Event(
        summary: 'No Event',
        location: '',
        start: now,
        end: now,
        description: '',
        uid: '',
      ),
    );

    return categoriseEvent(currentEvent) == EventCategory.appointment
        ? 'Busy'
        : currentEvent.summary;
  }

  String _eventDetails(Event event) {
    final location = event.location;
    if (location == null || location.isEmpty) {
      return event.description ?? '';
    }

    final description = event.description;
    if (description == null) return location;

    return '${description.replaceAll('Teacher: ', '')} in $location';
  }

  void _openEvent(
    BuildContext context,
    Event event,
    EventCategory category,
  ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => IndividualEventPage(
          eventName: event.summary,
          eventDescription: event.description,
          eventLocation: event.location,
          dtStart: event.start,
          dtEnd: event.end,
          color: category.color,
        ),
      ),
    );
  }
}
