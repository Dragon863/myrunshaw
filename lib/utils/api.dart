import 'package:runshaw/data/repositories/bus_repository.dart';
import 'api/api_core.dart';
import 'api/api_auth.dart';
import 'api/api_friends.dart';
import 'api/api_timetable.dart';
import 'api/api_payments.dart';
import 'api/api_notifications.dart';

export 'api/api_core.dart' show AccountStatus;
export 'api/api_notifications.dart'
    show NotificationDevice, CurrentDeviceNotificationPreference;

class BaseAPI extends ApiCore
    with ApiFriends, ApiTimetable, ApiAuth, ApiPayments, ApiNotifications {
  BaseAPI(super.client, this.buses);

  @override
  final BusRepository buses;

  @override
  void onSessionCleared() => buses.clear();
}
