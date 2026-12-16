import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/utils/logging.dart';

class SettingsAccountSection extends StatelessWidget {
  const SettingsAccountSection({super.key});

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      leading: const Icon(Icons.account_circle),
      title: const Text(
        "Account",
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      children: [
        ListTile(
          title: const Text("Close Account"),
          trailing: const Icon(Icons.no_accounts),
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text("Close Account"),
                content: const Text(
                  "Are you sure you want to close your account? All data will be irreversibly deleted!",
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text("Cancel"),
                  ),
                  TextButton(
                    onPressed: () async {
                      final api = context.read<ProfileRepository>();
                      try {
                        await api.closeAccount();
                        if (context.mounted) {
                          context.go("/splash");
                        }
                      } catch (e) {
                        debugLog("Error closing account: $e", level: 3);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text("Error closing account: $e"),
                            ),
                          );
                        }
                        await Posthog().captureException(
                            error: e, stackTrace: StackTrace.current);
                      }
                    },
                    child: const Text("Close"),
                  ),
                ],
              ),
            );
          },
        ),
        ListTile(
          title: const Text("Log Out"),
          trailing: const Icon(Icons.logout),
          onTap: () async {
            try {
              final api = context.read<ProfileRepository>();
              await api.signOut();
              if (context.mounted) {
                context.go('/splash');
              }
            } catch (e) {
              debugLog("Error logging out: $e", level: 3);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text("Error logging out: $e"),
                  ),
                );
              }
              await Posthog()
                  .captureException(error: e, stackTrace: StackTrace.current);
            }
          },
        ),
      ],
    );
  }
}
