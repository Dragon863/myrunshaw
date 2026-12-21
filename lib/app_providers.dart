import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/data/repositories/friend_repository.dart';
import 'package:runshaw/data/repositories/notice_repository.dart';
import 'package:runshaw/data/repositories/notification_repository.dart';
import 'package:runshaw/data/repositories/payment_repository.dart';
import 'package:runshaw/data/repositories/profile_repository.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';
import 'package:runshaw/data/services/bus_service.dart';
import 'package:runshaw/data/services/sync_service.dart';
import 'package:runshaw/data/sync/snapshot_store.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';

class AppProviders extends StatelessWidget {
  const AppProviders({super.key, required this.child, this.createClient});
  final Widget child;
  final ApiClient Function()? createClient;

  @override
  Widget build(BuildContext context) => MultiProvider(
        providers: [
          Provider<ApiClient>(
            create: (_) => createClient?.call() ?? ApiClient(),
            dispose: (_, client) => client.dispose(),
          ),
          Provider(create: (context) => BusService(context.read<ApiClient>())),
          Provider(
              create: (context) => BusRepository(context.read<BusService>())),
          Provider(create: (context) => SyncService(context.read<ApiClient>())),
          Provider(create: (_) => SnapshotStore()),
          ChangeNotifierProvider(
              create: (context) => SyncCoordinator(
                  context.read<ApiClient>().session,
                  context.read<SyncService>(),
                  context.read<SnapshotStore>(),
                  context.read<BusRepository>())),
          ListenableProvider(
              create: (context) => context.read<ApiClient>().session),
          Provider(
              create: (context) => ProfileRepository(
                  context.read<ApiClient>(), context.read<SyncCoordinator>())),
          Provider(
              create: (context) => TimetableRepository(
                  context.read<ApiClient>(), context.read<SyncCoordinator>())),
          Provider(
              create: (context) => FriendRepository(
                  context.read<ApiClient>(), context.read<SyncCoordinator>())),
          Provider(
              create: (context) =>
                  PaymentRepository(context.read<ApiClient>())),
          Provider(
              create: (context) => NoticeRepository(context.read<ApiClient>())),
          Provider(
              create: (context) =>
                  NotificationRepository(context.read<ApiClient>()),
              dispose: (_, repo) => repo.dispose()),
        ],
        child: child,
      );
}
