import 'dart:async';

import 'package:intl/intl.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_list/individual_bus.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/individual_friend.dart';
import 'package:runshaw/pages/main/subpages/home/home_controller.dart';
import 'package:runshaw/pages/main/subpages/timetable/widgets/list.dart';
import 'package:runshaw/pages/qr/qr_page.dart';
import 'package:runshaw/pages/scan/scan.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/pfp_helper.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late HomeController _controller;
  late Future<List<BusBayInfo>> _busCards;
  Timer? _eventTimer;


  @override
  void dispose() {
    _eventTimer?.cancel();
    super.dispose();
  }

  HomeController _createController(SyncCoordinator sync) => HomeController(
        sync,
        context.read<ProfileRepository>(),
        context.read<TimetableRepository>(),
        context.read<FriendRepository>(),
      );

  void _scheduleCountdown() {
    _eventTimer?.cancel();
    final next = _controller.next;
    if (next == null) return;
    final remaining = next.start.difference(DateTime.now());
    const minute = Duration(minutes: 1);
    _eventTimer = Timer(remaining < minute ? remaining : minute, () {
      setState(() {
        // The controller caches the next event until the snapshot changes.
        if (!next.start.isAfter(DateTime.now())) {
          _controller = _createController(_controller.sync);
        }
      });
      _scheduleCountdown();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = _createController(context.watch<SyncCoordinator>());
    _scheduleCountdown();
    _busCards = _controller.busCards(context.read<BusRepository>());
  }

  Widget _buildBusCard(BusBayInfo info) {
    return Padding(
      padding: const EdgeInsets.all(4.0),
      child: Material(
        color: info.color,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ListTile(
          title: Text(
            'The ${info.busNumber} is in bay ${info.bay}!',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          trailing: const Icon(Icons.directions_bus, color: Colors.white),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => IndividualBusPage(
                bay: info.bay,
                busNumber: info.busNumber,
                color: info.color,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFriendAvatar(FreeFriendInfo friend) {
    return Semantics(
      label: 'Profile bubble for ${friend.name}',
      button: true,
      child: ExcludeSemantics(
        child: GestureDetector(
          onLongPress: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("${friend.name} (tap to view)")),
            );
          },
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => IndividualFriendPage(
                userId: friend.uid,
                name: friend.name,
                profilePicUrl: friend.pfpUrl,
              ),
            ),
          ),
          child: Align(
            widthFactor: 0.8,
            child: CircleAvatar(
              radius: 25,
              foregroundImage: CachedNetworkImageProvider(
                friend.pfpUrl,
                errorListener: (error) {},
              ),
              child: Text(
                getFirstNameCharacter(friend.name),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openQrCode() async {
    final ProfileRepository api = context.read<ProfileRepository>();
    final String code = await api.getCode();
    if (!mounted) return;
    if (code == "000000") {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text("Error"),
          content: const Text(
            "Before you can use this feature, please scan your student ID to add it.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Dismiss"),
            ),
            FilledButton(
              onPressed: () async {
                final String? result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PopupBadgeScan(
                        prompt: 'Scan your Student ID',
                        title: 'Add ID Badge',
                        enableManualInput: false,
                        includeSuffix: true,
                      ),
                    ));
                if (result != null && context.mounted) {
                  await api.setCode(result.split("-")[1]); // suffix only
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          "Student ID badge added! Tap again to view your QR code."),
                    ),
                  );
                }
              },
              child: const Text("Scan"),
            ),
          ],
        ),
      );
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => QrCodePage(
            qrUrl:
                "${MyRunshawConfig.qrBaseUrl}${_controller.userId.toUpperCase()}-$code",
          ),
        ),
      );
    }
  }

  Widget _buildProfileCard() {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 0.5,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            GestureDetector(
              onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content:
                        Text('Go to settings to change your profile picture!')),
              ),
              child: CircleAvatar(
                radius: 26,
                foregroundImage: CachedNetworkImageProvider(
                  _controller.pfpUrl,
                  errorListener: (_) {},
                ),
                child: Text(getFirstNameCharacter(_controller.name),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 22)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_controller.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          height: 1.2)),
                  Text(_controller.userId,
                      style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(width: 6),
            SizedBox.square(
              dimension: 56,
              // Turn the six-lobed shape sideways and keep the QR glyph upright.
              child: RotatedBox(
                  quarterTurns: 1,
                  child: Material(
                    elevation: 1,
                    color: Colors.red,
                    shape:
                        MaterialShapeBorder(shape: MaterialShapes.cookie6Sided),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      tooltip: 'View QR code',
                      onPressed: _openQrCode,
                      icon: const RotatedBox(
                          quarterTurns: -1,
                          child: Icon(Icons.qr_code,
                              size: 30, color: Colors.white)),
                    ),
                  )),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventDetail(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 6),
        Expanded(
            child:
                Text(text, style: const TextStyle(fontSize: 16, height: 1.25))),
      ],
    );
  }

  Widget _buildNextEventCard() {
    final event = _controller.next;
    final color = _controller.nextLessonColor;
    final countdown = _controller.timeUntilNext;
    final time = DateFormat.Hm();
    final details = [
      event?.location?.trim(),
      event?.description?.replaceFirst('Teacher: ', '').trim(),
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');

    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text('Next Event',
                    style: TextStyle(
                        color: color,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        height: 1.25)),
                if (event != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                        color: color, borderRadius: BorderRadius.circular(24)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: Text(
                        countdown == 'now' ? 'Now' : 'In $countdown',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
                _controller.nextLesson.isEmpty
                    ? 'Exam'
                    : _controller.nextLesson,
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.bold, height: 1.1)),
            if (event != null) ...[
              const SizedBox(height: 8),
              _eventDetail(
                Icons.schedule,
                '${time.format(event.start)}—${time.format(event.end)}',
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 4),
                _eventDetail(Icons.location_on_outlined, details),
              ],
            ],
          ],
        ),
      ),
    );
  }

  bool get _hasTodayEvents {
    final now = DateTime.now();
    final todayStart =
        now.copyWith(hour: 0, minute: 0, second: 0, millisecond: 0);
    final todayEnd =
        now.copyWith(hour: 23, minute: 59, second: 59, millisecond: 999);
    return _controller.events.any((event) =>
        event.start.isAfter(todayStart) && event.end.isBefore(todayEnd));
  }

  @override
  Widget build(BuildContext context) {
    final freeFriends = _controller.freeFriendsData;
    final theme = Theme.of(context);
    final light = theme.brightness == Brightness.light;
    const blush = Color(0xfffff0ee);
    return Theme(
      data: light
          ? theme.copyWith(
              cardTheme: theme.cardTheme.copyWith(color: blush),
            )
          : theme,
      child: Scaffold(
        body: Center(
          child: Container(
            constraints: const BoxConstraints(minWidth: 150, maxWidth: 500),
            child: LoadingRefreshIndicator(
              onRefresh: () => _controller.sync.refresh(),
              child: Padding(
                padding: const EdgeInsets.only(left: 6, right: 6),
                child: ListView(
                  children: [
                    FutureBuilder<List<BusBayInfo>>(
                      future: _busCards,
                      builder: (_, snapshot) =>
                          snapshot.connectionState == ConnectionState.done &&
                                  snapshot.hasData
                              ? Column(
                                  children: snapshot.requireData
                                      .map(_buildBusCard)
                                      .toList())
                              : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 6),
                    _buildNextEventCard(),
                    _buildProfileCard(),
                    if (freeFriends.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: Text(
                            'Free Now:',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          )),
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Wrap(
                          runSpacing: 2,
                          children:
                              freeFriends.map(_buildFriendAvatar).toList(),
                        ),
                      ),
                    ],
                    if (_hasTodayEvents)
                      Padding(
                        padding: const EdgeInsets.only(top: 12, left: 4),
                        child: Text(
                          'Today:',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    if (_controller.events.isNotEmpty)
                      TimetableList(
                        events: _controller.events,
                        dense: true,
                        todayOnly: true,
                      ),
                    const SizedBox(height: 88),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
