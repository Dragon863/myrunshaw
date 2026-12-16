import 'package:runshaw/data/services/bus_service.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class BusRepository {
  BusRepository(this._service);
  final BusService _service;

  Future<List<BusArrival>>? _arrivals;
  Future<List<String>>? _subscriptions;
  Map<String, String?>? _snapshot;
  DateTime? _syncedAt;
  DateTime? _subscriptionsAt;

  void seed(Map<String, String?> statuses) {
    _snapshot = Map.unmodifiable(statuses);
    _syncedAt = DateTime.now();
    _subscriptionsAt = _syncedAt;
    _subscriptions = Future.value(List.unmodifiable(statuses.keys));
  }

  void clear() {
    _subscriptions = null;
    _snapshot = null;
    _arrivals = null;
  }

  // Share a running fetch, but never treat old arrivals as live.
  Future<List<BusArrival>> getBusArrivals() {
    if (_arrivals != null) return _arrivals!;
    final request = _service.getBusArrivals();
    _arrivals = request;
    return request.whenComplete(() {
      if (identical(_arrivals, request)) _arrivals = null;
    });
  }

  Future<List<String>> getAllSubscribedBuses({bool refresh = false}) async {
    // Recheck periodically for changes made on another device.
    if (refresh ||
        _subscriptionsAt == null ||
        DateTime.now().difference(_subscriptionsAt!) >=
            const Duration(minutes: 1)) {
      _subscriptions = null;
    }
    if (_subscriptions == null) _subscriptionsAt = DateTime.now();
    final request = _subscriptions ??= _service.getAllSubscribedBuses().then(
          (ids) => List<String>.unmodifiable(ids),
        );
    try {
      return await request;
    } catch (_) {
      if (identical(_subscriptions, request)) _subscriptions = null;
      rethrow;
    }
  }

  Future<Map<String, String?>> homeBays({required bool allowCache}) async {
    if (allowCache &&
        _snapshot != null &&
        DateTime.now().difference(_syncedAt!) < const Duration(seconds: 10)) {
      return _snapshot!;
    }
    final ids = await getAllSubscribedBuses(refresh: !allowCache);
    final arrivals = await getBusArrivals();
    return {
      for (final bus in arrivals)
        if (ids.contains(bus.id)) bus.id: bus.bay
    };
  }

  Future<void> addBus(String id) async {
    await _service.addBus(id);
    clear();
  }

  Future<void> removeBus(String id) async {
    await _service.removeBus(id);
    clear();
  }

  Future<BusRoute> getStopsForBus(String id) => _service.getStopsForBus(id);
  Future<String?> getBusFor(String userId) => _service.getBusFor(userId);
}
