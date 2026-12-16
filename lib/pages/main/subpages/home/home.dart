import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_list/individual_bus.dart';
import 'package:runshaw/pages/main/subpages/friends/individual/individual_friend.dart';
import 'package:runshaw/pages/main/subpages/home/home_controller.dart';
import 'package:runshaw/pages/main/subpages/home/inapp/inapp.dart';
import 'package:runshaw/pages/main/subpages/timetable/widgets/list.dart';
import 'package:runshaw/pages/qr/qr_page.dart';
import 'package:runshaw/pages/scan/scan.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/pfp_helper.dart';
import 'package:runshaw/utils/string_utils.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late HomeController _controller;
  late Future<List<BusBayInfo>> _busCards;
  bool _checkedNotices = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = HomeController(
        context.watch<SyncCoordinator>(),
        context.read<ProfileRepository>(),
        context.read<TimetableRepository>(),
        context.read<FriendRepository>());
    _busCards = _controller.busCards(context.read<BusRepository>());
    if (!_checkedNotices && !_controller.sync.stale) {
      _checkedNotices = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) checkInAppAlerts(context);
      });
    }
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

  Widget _buildProfileCard() {
    return AspectRatio(
      aspectRatio: 1,
      child: Card(
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(6.0),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          "Go to settings to change your profile picture!"),
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 60,
                    foregroundImage: CachedNetworkImageProvider(
                      _controller.pfpUrl,
                      errorListener: (error) {},
                    ),
                    child: Text(
                      getFirstNameCharacter(_controller.name),
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  truncateName(_controller.name),
                  style: TextStyle(fontSize: 22),
                ),
                Text(
                  _controller.userId,
                  style: TextStyle(fontWeight: FontWeight.w200),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNextEventColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 2 / 1,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.only(left: 8, right: 8),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text('Next Event:', style: TextStyle()),
                    Text(
                      _controller.nextLesson,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        AspectRatio(
          aspectRatio: 2 / 1,
          child: Card(
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.only(left: 8, right: 8),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
                    Text('Details:', style: TextStyle()),
                    Text(
                      _controller.nextDetails,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.visible,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQrCard() {
    return SizedBox(
      width: double.infinity,
      child: Card(
        elevation: 1,
        child: InkWell(
          splashColor: context.read<ThemeProvider>().isLightMode
              ? Colors.grey.shade300
              : null,
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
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
                          await api
                              .setCode(result.split("-")[1]); // suffix only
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
          },
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                const Icon(Icons.qr_code, semanticLabel: "QR Code"),
                const SizedBox(width: 8),
                Text("QR Code", style: TextStyle(fontSize: 22)),
                const Spacer(),
                const Icon(
                  Icons.keyboard_arrow_right,
                  semanticLabel: "View QR Code",
                ),
              ],
            ),
          ),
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
    return Scaffold(
      body: Center(
        child: Container(
          constraints: const BoxConstraints(minWidth: 150, maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.only(left: 6, right: 6),
            child: ListView(
              children: [
                FutureBuilder<List<BusBayInfo>>(
                  future: _busCards,
                  builder: (_, snapshot) => snapshot.connectionState ==
                              ConnectionState.done &&
                          snapshot.hasData
                      ? Column(
                          children:
                              snapshot.requireData.map(_buildBusCard).toList())
                      : const SizedBox.shrink(),
                ),
                Row(
                  children: [
                    Expanded(child: _buildProfileCard()),
                    Expanded(child: _buildNextEventColumn()),
                  ],
                ),
                _buildQrCard(),
                const SizedBox(height: 8),
                if (freeFriends.isNotEmpty) ...[
                  Text(
                    'Free Now:',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8.0),
                    child: Wrap(
                      runSpacing: 2,
                      children: freeFriends.map(_buildFriendAvatar).toList(),
                    ),
                  ),
                ],
                if (_hasTodayEvents)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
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
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: "Refresh data",
        onPressed: _controller.sync.refresh,
        child: const Icon(Icons.refresh, semanticLabel: "Refresh data"),
      ),
    );
  }
}
