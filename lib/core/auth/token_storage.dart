import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef Tokens = ({String jwt, String? refresh});

/// Store the pair together so a rotated token never belongs to a different login.
class TokenStorage {
  static const _key = 'runshaw_session';
  static const _storage = FlutterSecureStorage();

  Future<Tokens?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    final data = jsonDecode(raw);
    return (jwt: data['jwt'] as String, refresh: data['refresh'] as String?);
  }

  Future<void> write(Tokens tokens) => _storage.write(
        key: _key,
        value: jsonEncode({'jwt': tokens.jwt, 'refresh': tokens.refresh}),
      );

  Future<void> clear() => _storage.delete(key: _key);

  // Only the foreground session migrates. The widget is a read-only consumer.
  Future<Tokens?> restore() async {
    var tokens = await read();
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString('jwt_token');
    if (tokens == null && legacy != null) {
      tokens = (jwt: legacy, refresh: prefs.getString('ms_refresh_token'));
      await write(tokens);
    }
    if (legacy != null) await prefs.remove('jwt_token');
    if (prefs.containsKey('ms_refresh_token')) {
      await prefs.remove('ms_refresh_token');
    }
    return tokens;
  }
}
