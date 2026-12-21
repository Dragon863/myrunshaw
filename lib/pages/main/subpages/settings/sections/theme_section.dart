import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';

class SettingsThemeSection extends StatelessWidget {
  const SettingsThemeSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    return ExpansionTile(
      leading: const Icon(Icons.color_lens),
      title: const Text(
        "Theme",
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      children: [
        SwitchListTile(
          title: const Text(
            "Light Mode",
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
          ),
          value: theme.isLightMode,
          onChanged: (value) {
            context.read<ThemeProvider>().setThemeMode(
                  value ? ThemeMode.light : ThemeMode.dark,
                );
          },
          thumbIcon: const WidgetStateProperty<Icon?>.fromMap({
            WidgetState.selected: Icon(
              Icons.light_mode_rounded,
            ),
            WidgetState.any: Icon(
              Icons.dark_mode_rounded,
            ),
          }),
        ),
        if (theme.isDarkMode)
          SwitchListTile(
            title: const Text(
              "Ultra-dark mode",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
            ),
            subtitle: const Text(
              "For AMOLED screens",
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
            ),
            value: theme.amoledEnabled,
            onChanged: (value) =>
                context.read<ThemeProvider>().toggleAmoled(value),
          ),
      ],
    );
  }
}
