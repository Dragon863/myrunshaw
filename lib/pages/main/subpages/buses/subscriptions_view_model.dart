import 'package:flutter/foundation.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';

class SubscriptionsViewModel extends ChangeNotifier {
  SubscriptionsViewModel(this._repository);
  final BusRepository _repository;
  List<String> _subscribed = const [];
  List<String> _available = const [];
  bool _busy = false;
  bool _disposed = false;
  String? _error;

  List<String> get subscribed => _subscribed;
  List<String> get available => _available;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> load() => _run(() async {
        final (ids, arrivals) = await (
          _repository.getAllSubscribedBuses(refresh: true),
          _repository.getBusArrivals(),
        ).wait;
        _subscribed = List.unmodifiable(ids.toList()..sort());
        _available = List.unmodifiable(arrivals.map((bus) => bus.id));
      });

  Future<void> add(String id) => _run(() async {
        await _repository.addBus(id);
        _subscribed = List.unmodifiable({..._subscribed, id}.toList()..sort());
      });

  Future<void> remove(String id) => _run(() async {
        await _repository.removeBus(id);
        _subscribed = List.unmodifiable(_subscribed.where((bus) => bus != id));
      });

  Future<void> _run(Future<void> Function() action) async {
    if (_disposed || _busy) return;
    _busy = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } catch (error) {
      _error =
          error is String ? error : 'Could not update buses. Please try again.';
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
