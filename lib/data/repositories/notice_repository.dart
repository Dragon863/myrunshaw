import 'dart:convert';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/utils/models/notice_response.dart';

class NoticeRepository {
  NoticeRepository(this._client);
  final ApiClient _client;
  Future<NoticeResponse> getInAppNotices(
      String version, String platform) async {
    final uri = Uri(
      path: '/api/notices',
      queryParameters: platform == 'android' || platform == 'ios'
          ? {'version': version, 'platform': platform}
          : {
              'version': version,
              'platform': 'android', // fallback for web and desktop testing
            },
    );
    final response = await _client.get(uri.toString());
    if (response.statusCode != 200) {
      throw "Error fetching in-app notices: ${response.body}";
    }

    return NoticeResponse.fromJson(jsonDecode(response.body));
  }
}
