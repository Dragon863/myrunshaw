import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/settings/add_buses.dart';
import 'package:runshaw/data/repositories/notification_repository.dart';

class SettingsBusesSection extends StatelessWidget {
  final bool showNotifs;
  final void Function(bool) onShowNotifsChanged;

  const SettingsBusesSection({
    super.key,
    required this.showNotifs,
    required this.onShowNotifsChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      leading: const Icon(Icons.directions_bus),
      title: const Text(
        "Buses",
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      children: [
        SwitchListTile(
          title: const Text(
            "Bus Notifications",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          value: showNotifs,
          onChanged: (value) async {
            onShowNotifsChanged(value);
            try {
              await context
                  .read<NotificationRepository>()
                  .setCurrentDeviceBusNotifications(value);
            } catch (_) {
              onShowNotifsChanged(!value);
            }
          },
          thumbIcon: const WidgetStateProperty<Icon?>.fromMap({
            WidgetState.selected: Icon(
              Icons.check,
            ),
            WidgetState.any: Icon(
              Icons.close,
            ),
          }),
        ),
        ListTile(
          title: const Text(
            "Add Your Buses",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          subtitle: const Text("For notifications and tracking"),
          trailing: const Icon(Icons.keyboard_arrow_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const ExtraBusPage(),
            ),
          ),
        ),
      ],
    );
  }
}
