import 'dart:convert';
import 'dart:io' show gzip;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:runshaw/utils/config.dart';

typedef StoredSync = ({DateTime savedAt, Map<String, dynamic> data});

/// contains one atomic, compressed snapshot (no payment data or credentials)
class SnapshotStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'runshaw_sync_v1';

  Future<StoredSync?> read(String owner) async {
    final value = await _storage.read(key: _key);
    if (value == null) return null;
    final json = jsonDecode(
        kIsWeb ? value : utf8.decode(gzip.decode(base64Decode(value))));
    if (json['server'] != MyRunshawConfig.apiUrl ||
        json['data']['me']['studentId'] != owner) {
      return null;
    }
    return (
      savedAt: DateTime.parse(json['savedAt']),
      data: json['data'] as Map<String, dynamic>
    );
  }

  Future<void> write(StoredSync snapshot) {
    final json = jsonEncode({
      'server': MyRunshawConfig.apiUrl,
      'savedAt': snapshot.savedAt.toIso8601String(),
      'data': snapshot.data,
    });
    return _storage.write(
        key: _key,
        value: kIsWeb ? json : base64Encode(gzip.encode(utf8.encode(json))));
  }

  Future<void> clear() => _storage.delete(key: _key);
}
