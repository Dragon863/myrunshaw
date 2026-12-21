import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/pfp_helper.dart';
import 'package:runshaw/utils/theme/appbar.dart';
import 'package:runshaw/utils/theme/dark.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';
import 'package:url_launcher/url_launcher.dart';

class UserInfoPage extends StatefulWidget {
  final String id;
  final String name;
  final String profilePicUrl;
  final String bus;

  const UserInfoPage({
    super.key,
    required this.id,
    required this.name,
    required this.profilePicUrl,
    required this.bus,
  });

  @override
  State<UserInfoPage> createState() => _UserInfoPageState();
}

class _UserInfoPageState extends State<UserInfoPage> {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
          gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
            Colors.red,
            Colors.red,
            context.read<ThemeProvider>().isLightMode
                ? Colors.white
                : (context.read<ThemeProvider>().amoledEnabled
                    ? Colors.black
                    : darkColourScheme.surfaceContainerHighest),
            context.read<ThemeProvider>().isLightMode
                ? Colors.white
                : (context.read<ThemeProvider>().amoledEnabled
                    ? Colors.black
                    : darkColourScheme.surfaceContainerHighest),
          ],
              stops: const [
            0.0,
            0.5,
            0.5,
            1.0
          ])),
      child: SafeArea(
        child: Scaffold(
          appBar: const RunshawAppBar(title: "Profile"),
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.start,
              children: <Widget>[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.all(6.0),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 120,
                          foregroundImage: CachedNetworkImageProvider(
                            widget.profilePicUrl,
                            errorListener: (error) {},
                          ),
                          child: Text(
                            getFirstNameCharacter(widget.name),
                            style: TextStyle(
                              fontSize: 100,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.name,
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.id,
                          style: TextStyle(
                            fontWeight: FontWeight.w300,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  onTap: () async {
                    if (!await launchUrl(
                        Uri.parse(
                            "mailto:${widget.id}${MyRunshawConfig.emailExtension}"),
                        mode: LaunchMode.externalApplication)) {
                      throw Exception('Could not launch email');
                    }
                  },
                  title: Text(
                    'Email',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle:
                      Text('${widget.id}${MyRunshawConfig.emailExtension}'),
                  trailing: const Icon(Icons.email),
                ),
                const SizedBox(height: 8),
                ListTile(
                  title: Text(
                    'Bus',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(widget.bus),
                  trailing: const Icon(Icons.directions_bus),
                ),
                const Spacer(),
                ListTile(
                  onTap: () async {
                    final FriendRepository api =
                        context.read<FriendRepository>();
                    try {
                      await api.blockUser(widget.id);
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      Navigator.of(context).pop();
                      // Twice to go back to the friends page
                    } catch (e) {
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.toString()),
                        ),
                      );
                    }
                  },
                  title: Text(
                    'Unfriend "${widget.name}"',
                    style: const TextStyle(color: Colors.red),
                  ),
                  trailing: const Icon(Icons.block, color: Colors.red),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
