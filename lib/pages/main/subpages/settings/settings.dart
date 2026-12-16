import 'dart:io';
import 'dart:typed_data';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:posthog_flutter/posthog_flutter.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/settings/popup_crop.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/account_section.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/buses_section.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/legal_section.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/other_section.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/profile_section.dart';
import 'package:runshaw/pages/main/subpages/settings/sections/theme_section.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/data/repositories/notification_repository.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool showNotifs = true;
  String appVersion = "Loading...";
  @override
  void initState() {
    super.initState();
    fetchPrefs();
    loadVersion();
  }

  Future<void> fetchPrefs() async {
    try {
      final preference = await context
          .read<NotificationRepository>()
          .getCurrentDeviceNotificationPreference();
      if (mounted) {
        setState(() => showNotifs = preference.busNotificationsEnabled);
      }
    } catch (e) {
      // Notification registration is optional; leave the default enabled when it
      // has not been completed yet.
    }
  }

  Future<void> loadVersion() async {
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() => appVersion = "v${packageInfo.version}");
  }

  Future<void> photoAction() async {
    final ImageSource? source = await showDialog<ImageSource>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Select Source"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text("Camera"),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
            ),
            ListTile(
              title: const Text("Gallery"),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;

    final ImagePicker picker = ImagePicker();
    final XFile? file = await picker.pickImage(
      source: source,
      preferredCameraDevice: CameraDevice.front,
    );

    if (file == null) return;

    final Uint8List bytes = await file.readAsBytes();
    if (!mounted) return;
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PopupCropPage(imageBytes: bytes),
      ),
    );

    if (!mounted) return;
    if (result.runtimeType == CropSuccess) {
      bool uploading = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        barrierColor: Colors.black.withValues(alpha: 0.7),
        builder: (BuildContext context) => Dialog(
          insetPadding: const EdgeInsets.all(6),
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Container(
              constraints: const BoxConstraints(minWidth: 150, maxWidth: 1000),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Just a sec!',
                        style: TextStyle(
                            fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Container(
                      height: 4,
                      width: 72,
                      decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(8)),
                    ),
                    const SizedBox(height: 8),
                    Text('Uploading your profile picture...',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.normal)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ).then((_) => uploading = false);

      // Timeout of 15 seconds
      Future.delayed(const Duration(seconds: 15), () {
        if (mounted && uploading) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                  "Sorry, that upload is taking longer than expected - please try again later."),
            ),
          );
          Navigator.of(context, rootNavigator: true).pop();
        }
      });

      final Uint8List croppedBytes = (result as CropSuccess).croppedImage;

      // Save bytes to a temporary local file so we can upload it
      final tempFile = File('${Directory.systemTemp.path}/profile_upload.png');
      await tempFile.writeAsBytes(croppedBytes);
      if (!mounted) return;

      final api = context.read<ProfileRepository>();

      try {
        await api.uploadPhoto(tempFile.path);
        if (!mounted) return;

        await Posthog().capture(eventName: 'pfp_updated');
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$error')));
        }
      }
      if (mounted && uploading) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    } else if (result.runtimeType == CropFailure) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Error cropping image")),
      );
    }
  }

  Future<void> deleteAction() async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Profile Picture"),
        content:
            const Text("Are you sure you want to delete your profile picture?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("Cancel"),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("Delete"),
          ),
        ],
      ),
    );

    if (mounted && result == true) {
      final api = context.read<ProfileRepository>();

      try {
        await api.deletePhoto();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$error')));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SyncCoordinator>().data?.me;
    if (user == null) return const SizedBox.shrink();
    final profilePicUrl = context.read<ProfileRepository>().getPfpUrl(user.id);
    return Scaffold(
      body: SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(minWidth: 150, maxWidth: 700),
            child: Column(
              children: [
                SettingsProfileSection(
                  name: user.name.isEmpty ? "Anonymous" : user.name,
                  nameLoaded: true,
                  email: user.email,
                  profilePicUrl: profilePicUrl,
                  onPhotoTap: photoAction,
                  onDeleteTap: deleteAction,
                  onNameChange: (newName) async {
                    final api = context.read<ProfileRepository>();
                    try {
                      await api.updateName(newName);
                    } catch (error) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text('$error')));
                      }
                    }
                  },
                ),
                const SettingsThemeSection(),
                SettingsBusesSection(
                  showNotifs: showNotifs,
                  onShowNotifsChanged: (value) =>
                      setState(() => showNotifs = value),
                ),
                const SettingsLegalSection(),
                const SettingsAccountSection(),
                SettingsOtherSection(appVersion: appVersion),
                const SizedBox(height: 8),
                Center(
                  child: Text("App $appVersion, © Daniel Benge"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
