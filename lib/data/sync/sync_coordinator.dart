/*
 * SyncCoordinator keeps the signed-in student's data and friendship
 * permissions together so the UI sees a consistent snapshot.
 *
 * At startup, it can restore a matching snapshot and mark it stale while
 * it checks for updates. With data already available, the splash screen
 * waits up to five seconds. The refresh continues in the background.
 *
 * Concurrent refreshes share one request. Signing out or changing data
 * advances the revision so an older response cannot undo the change.
 * Removed friends and handled requests disappear immediately, and the
 * cached snapshot is cleared so an offline restart cannot bring them back.
 * Writes and clears run in order so a late write cannot undo a clear.
 */

import 'package:flutter/foundation.dart';
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/data/services/sync_service.dart';
import 'package:runshaw/utils/models/sync_response.dart';
import 'snapshot_store.dart';

/// The entire sync response changes together, including friendship permissions.
class SyncCoordinator extends ChangeNotifier {
  /// Connects session changes to sync state; call [dispose] to remove the listener.
  SyncCoordinator(this._session, this._service, this._store, this._buses) {
    _session.addListener(_sessionChanged);
  }

  final SessionManager _session;
  final SyncService _service;
  final SnapshotStore _store;
  final BusRepository _buses;

  SyncResponse? _data;

  /// The latest complete sync response, or `null` until data is available.
  SyncResponse? get data => _data;

  DateTime? _savedAt;

  /// When the current response was last fetched or restored from storage.
  DateTime? get savedAt => _savedAt;

  bool _stale = false;

  /// Whether this response may need an online refresh before it is current.
  bool get stale => _stale;

  Future<bool>? _pending;

  /// Whether a refresh is currently in progress.
  bool get refreshing => _pending != null;

  Future<void> _writes = Future.value();
  int _revision = 0;

  /// Whether debug builds are simulating an offline connection.
  bool get debugOffline => kDebugMode && _service.debugOffline;

  /// Changes the debug-only offline simulation and refreshes when reconnecting.
  ///
  /// Changing the simulated connection invalidates any response already in
  /// flight. Going offline also clears bus statuses and marks the snapshot
  /// stale; going back online starts a new refresh.
  Future<void> setDebugOffline(bool value) async {
    if (!kDebugMode || value == debugOffline) return;
    _service.debugOffline = value;
    _revision++;
    _pending = null;
    if (value) {
      _buses.clear();
      _stale = true;
    }
    notifyListeners();
    if (!value) await refresh();
  }

  /// Clears signed-in data and cached state when the session is signed out.
  ///
  /// In-flight responses are invalidated so they cannot repopulate the data
  /// after logout. Session changes that leave a user signed in are ignored.
  void _sessionChanged() {
    if (_session.user != null) return;
    if (kDebugMode) _service.debugOffline = false;
    _revision++;
    _pending = null;
    _data = null;
    _savedAt = null;
    _stale = false;
    _buses.clear();
    _persist(_store.clear);
    notifyListeners();
  }

  /// Runs storage operations in order so a delayed write cannot undo a clear.
  ///
  /// Storage failures are logged and swallowed so offline persistence does
  /// not prevent the in-memory sync operation from completing.
  Future<void> _persist(Future<void> Function() action) {
    return _writes = _writes.then((_) => action()).catchError((Object error) {
      debugPrint('Offline storage unavailable: ${error.runtimeType}');
    });
  }

  /// Restores the session and, when available, its matching cached snapshot.
  ///
  /// The restored data is marked stale so the app can display it immediately
  /// while a later refresh checks for updates. Invalid, outdated, or unreadable
  /// snapshots are ignored so they cannot block an online launch.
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
      // Intentionally ignore invalid cached data; an online refresh can recover.
    }
  }

  /// Starts a refresh for startup, allowing cached data to avoid a long wait.
  ///
  /// Without cached data this waits for the request to finish. With cached
  /// data it waits at most five seconds; on timeout, the response is marked
  /// stale if it is still current, and startup continues while refresh runs.
  Future<void> refreshForStartup() async {
    final saved = _data;
    final request = refresh();
    if (saved == null) {
      await request;
      return;
    }

    await request.timeout(const Duration(seconds: 5), onTimeout: () {
      if (identical(saved, _data) && !_stale) {
        _stale = true;
        notifyListeners();
      }
      return false;
    });
  }

  /// Returns the active refresh, or starts one if the session can authenticate.
  ///
  /// Calls made during the same refresh share its future. Returns `false`
  /// without a request when there is no authenticated session; otherwise it
  /// reports whether a response was applied successfully and not invalidated.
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

  /// Fetches and applies a response only if no intervening change invalidated it.
  ///
  /// A valid response updates the snapshot, bus statuses, session, and offline
  /// cache together. Expired sessions return `false`; other failures for the
  /// current revision also return `false` and leave the data marked stale.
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

  /// Invalidates pre-mutation requests and refreshes after a server-side change.
  ///
  /// Removed friends or handled requests are removed from the visible snapshot
  /// immediately, and the cache is cleared so a restart cannot restore them.
  /// Other changes retain the last usable cached snapshot while refreshing.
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

  /// Invalidates pending responses and detaches the session listener.
  @override
  void dispose() {
    _revision++;
    _session.removeListener(_sessionChanged);
    super.dispose();
  }
}
