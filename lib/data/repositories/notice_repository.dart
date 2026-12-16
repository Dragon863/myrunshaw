import 'dart:convert';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class NoticeRepository {
  NoticeRepository(this._client);
  final ApiClient _client;
  Future<List<InAppNoticeData>> getInAppNotices() async {
    final response = await _client.get('/api/notices');
    if (response.statusCode != 200) {
      throw "Error fetching in-app notices: ${response.body}";
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map>()
        .map((notice) =>
            InAppNoticeData.fromJson(Map<String, dynamic>.from(notice)))
        .toList(growable: false);
  }
}
