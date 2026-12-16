import 'package:flutter/foundation.dart';
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/data/services/sync_service.dart';
import 'package:runshaw/utils/models/sync_response.dart';
import 'snapshot_store.dart';

/// The entire sync response changes together, including friendship permissions.
class SyncCoordinator extends ChangeNotifier {
  SyncCoordinator(this._session, this._service, this._store, this._buses) {
    _session.addListener(_sessionChanged);
  }

  final SessionManager _session;
  final SyncService _service;
  final SnapshotStore _store;
  final BusRepository _buses;
  SyncResponse? _data;
  SyncResponse? get data => _data;
  DateTime? _savedAt;
  DateTime? get savedAt => _savedAt;
  bool _stale = false;
  bool get stale => _stale;
  Future<bool>? _pending;
  bool get refreshing => _pending != null;
  Future<void> _writes = Future.value();
  int _revision = 0;

  void _sessionChanged() {
    if (_session.user != null) return;
    _revision++;
    _pending = null;
    _data = null;
    _savedAt = null;
    _stale = false;
    _buses.clear();
    _persist(_store.clear);
    notifyListeners();
  }

  // A late write must never undo a logout or overwrite a newer account.
  Future<void> _persist(Future<void> Function() action) {
    return _writes = _writes.then((_) => action()).catchError((Object error) {
      debugPrint('Offline storage unavailable: ${error.runtimeType}');
    });
  }

  Future<void> restore() async {
    await _session.restore();
    final owner = _session.studentId;
    if (owner == null || _data != null) return;
    final revision = _revision;
    try {
      await _writes;
      final snapshot = await _store.read(owner);
      if (revision != _revision || snapshot == null || _data != null) return;
      final cached = SyncResponse.fromJson(snapshot.data);
      if (cached.me.id != owner) return;
      _data = cached;
      _savedAt = snapshot.savedAt;
      _stale = true;
      _session.authenticated(cached.me);
      notifyListeners();
    } catch (_) {
      // A corrupt or inaccessible snapshot must not block an online launch.
    }
  }

  Future<bool> refresh() {
    if (_pending != null) return _pending!;
    if (_session.jwt == null) return Future.value(false);
    final revision = _revision;
    _pending = _fetch(revision).whenComplete(() {
      if (revision == _revision) {
        _pending = null;
        notifyListeners();
      }
    });
    return _pending!;
  }

  Future<bool> _fetch(int revision) async {
    try {
      final raw = await _service.fetch();
      if (revision != _revision) return false;
      final next = SyncResponse.fromJson(raw);
      if (next.me.id.isEmpty ||
          (_session.studentId != null && next.me.id != _session.studentId)) {
        throw const FormatException('Sync account mismatch');
      }
      _data = next;
      _savedAt = DateTime.now();
      _stale = false;
      _buses.seed(next.subscribedBusStatuses);
      _session.authenticated(next.me);
      final snapshot = (savedAt: _savedAt!, data: raw);
      await _persist(() => _store.write(snapshot));
      return revision == _revision;
    } on SessionExpired {
      return false;
    } catch (_) {
      if (revision == _revision) _stale = true;
      return false;
    }
  }

  // Mutations must not join a request started before the server committed.
  Future<bool> afterChange({String? removedFriend, int? handledRequest}) {
    if (removedFriend != null || handledRequest != null) {
      _data =
          _data?.without(friendId: removedFriend, requestId: handledRequest);
      notifyListeners();
    }
    _revision++;
    _pending = null;
    // Retain the last usable snapshot for non-destructive updates.
    if (removedFriend != null || handledRequest != null) _persist(_store.clear);
    return refresh();
  }

  @override
  void dispose() {
    _revision++;
    _session.removeListener(_sessionChanged);
    super.dispose();
  }
}
