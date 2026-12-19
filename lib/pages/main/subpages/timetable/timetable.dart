import '../friends/individual/helpers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/timetable/widgets/list.dart';
import 'package:runshaw/pages/sync/sync.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/models/event.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

class TimetablePage extends StatelessWidget {
  const TimetablePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncCoordinator>();
    final events = context.read<TimetableRepository>().events();
    final currentTitle =
        events.isEmpty ? 'Not synced' : fetchCurrentEvent(events);
    if (events.isEmpty) {
      events.add(Event(
          summary: 'Events not found',
          location: '',
          start: DateTime.now(),
          end: DateTime.now(),
          description: 'Try syncing your timetable by tapping this card',
          uid: ''));
    }
    return Scaffold(
      body: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: Card(
              elevation: 1,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Current:',
                      style: TextStyle(),
                    ),
                    Text(
                      currentTitle,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: LoadingRefreshIndicator(
              onRefresh: () async => await sync.refresh(),
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: 150,
                  maxWidth: 700,
                ),
                child: TimetableList(events: events),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const SyncPage(),
            ),
          );
        },
        child: const Icon(Icons.sync),
      ),
    );
  }
}
