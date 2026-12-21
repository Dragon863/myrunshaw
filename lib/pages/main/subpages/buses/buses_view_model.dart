import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class BusesViewModel extends ChangeNotifier {
  BusesViewModel(this._repository);
  final BusRepository _repository;
  Timer? _timer;
  bool _disposed = false;
  bool _busy = false;
  bool _failed = false;
  List<BusArrival>? _arrivals;
  List<BusArrival> _subscribed = const [];

  bool get loading => _busy && _arrivals == null;
  bool get failed => _failed;
  List<BusArrival> get arrivals => _arrivals ?? const [];
  List<BusArrival> get subscribed => _subscribed;
  int get arrivedCount => arrivals.where((bus) => bus.bay != null).length;

  void start() {
    refresh(fetchSubscriptions: false);
    _timer ??= Timer.periodic(
        const Duration(seconds: 10), (_) => refresh(fetchSubscriptions: false));
  }

  Future<void> refresh({bool fetchSubscriptions = true}) async {
    if (_busy || _disposed) return;
    _busy = true;
    if (_arrivals == null) notifyListeners();
    try {
      final (ids, arrivals) = await (
        _repository.getAllSubscribedBuses(refresh: fetchSubscriptions),
        _repository.getBusArrivals(),
      ).wait;
      _arrivals = List.unmodifiable(arrivals);
      _subscribed =
          List.unmodifiable(arrivals.where((bus) => ids.contains(bus.id)));
      _failed = false;
    } catch (_) {
      _failed = true;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
