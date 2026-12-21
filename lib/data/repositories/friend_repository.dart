import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/data/sync/sync_coordinator.dart';
import 'package:runshaw/utils/models/sync_response.dart';

class FriendRepository {
  FriendRepository(this._client, this._sync);
  final ApiClient _client;
  final SyncCoordinator _sync;
  List<SyncFriend> get friends => _sync.data?.friends ?? const [];
  List<SyncFriendRequest> get requests =>
      _sync.data?.pendingRequests ?? const [];

  Future<String> sendFriendRequest(String id) async {
    try {
      final response = await _client.post(
        '/api/friend-requests',
        body: {'receiver_id': id},
      );
      if (response.statusCode != 200) return humanResponse(response.body);
      await _sync.afterChange();
      return 'Sent friend request.';
    } catch (_) {
      return 'Could not send the request. Check your connection.';
    }
  }

  Future<void> blockUser(String id) async {
    final response = await _client.post('/api/block', body: {'blocked_id': id});
    if (response.statusCode != 200) throw humanResponse(response.body);
    await _sync.afterChange(removedFriend: id);
  }

  Future<bool> respondToFriendRequest(bool accept, int id) async {
    try {
      final response = await _client.put(
        '/api/friend-requests/$id',
        body: {'action': accept ? 'accept' : 'decline'},
      );
      if (response.statusCode != 200) return false;
      await _sync.afterChange(handledRequest: id);
      return true;
    } catch (_) {
      return false;
    }
  }
}
