import 'package:pub_semver/pub_semver.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class UpdatePrompt {
  const UpdatePrompt(this.version, this.level, this.reason);
  final String version;
  final int level;
  final String? reason;

  bool get critical => level == 3;

  factory UpdatePrompt.fromJson(Map<String, dynamic> json) => UpdatePrompt(
        json['version'] as String,
        json['level'] as int,
        json['reason'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'version': version,
        'level': level,
        'reason': reason,
      };
}

class Changelog {
  const Changelog(this.version, this.title, this.description);
  final String version;
  final String title;
  final String description;

  bool shouldShow(String? previous, String installed) =>
      previous != null &&
      version == installed &&
      Version.parse(installed) > Version.parse(previous);
}

class NoticeResponse {
  const NoticeResponse(
      this.notices, this.supported, this.update, this.changelog);
  final List<InAppNoticeData> notices;
  // Older servers only send a list, which cannot revoke a cached requirement.
  final bool? supported;
  final UpdatePrompt? update;
  final Changelog? changelog;

  factory NoticeResponse.fromJson(dynamic data) {
    final body = data is List ? null : data as Map<String, dynamic>;
    final notices = (body == null ? data : body['notices']) as List;
    final release = body?['changelog'] as Map<String, dynamic>?;
    final prompt = body?['update'] as Map<String, dynamic>?;
    final supported = body?['supported'] as bool?;
    return NoticeResponse(
      notices
          .map((n) => InAppNoticeData.fromJson(n as Map<String, dynamic>))
          .toList(),
      supported,
      supported == false && prompt != null
          ? UpdatePrompt.fromJson(prompt)
          : null,
      release == null
          ? null
          : Changelog(release['version'] as String, release['title'] as String,
              release['description'] as String),
    );
  }
}
