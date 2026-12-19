import 'dart:convert';
import 'package:runshaw/core/network/api_client.dart';

class SyncService {
  SyncService(this._client);
  final ApiClient _client;

  bool get debugOffline => _client.debugOffline;
  set debugOffline(bool value) => _client.debugOffline = value;

  Future<Map<String, dynamic>> fetch() async {
    final response = await _client.get('/api/sync');
    if (response.statusCode != 200) throw Exception('Could not sync account');
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
