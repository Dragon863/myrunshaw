import 'dart:convert';
import 'package:http/http.dart' as http;
import 'dart:math' as math;
import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter/foundation.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

import 'token_storage.dart';
import 'package:runshaw/utils/models/current_user.dart';
import 'package:runshaw/utils/config.dart';

enum AccountStatus { uninitialized, unauthenticated, authenticated }

class SessionManager extends ChangeNotifier {
  SessionManager(this._http, this._storage);
  final http.Client _http;
  final TokenStorage _storage;
  Tokens? _tokens;
  String? get jwt => _tokens?.jwt;
  // The backend issues sub = studentId. Only used to scope local data.
  String? get studentId {
    final token = jwt;
    if (token == null) return null;
    try {
      return _claims(token)['sub'] as String?;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic> _claims(String token) => jsonDecode(utf8
          .decode(base64Url.decode(base64Url.normalize(token.split('.')[1]))))
      as Map<String, dynamic>;

  CurrentUser? _user;
  CurrentUser? get user => _user;
  AccountStatus _status = AccountStatus.uninitialized;
  AccountStatus get status => _status;
  int _generation = 0;
  int get generation => _generation;
  Future<void>? _refreshing;

  Future<void> restore() async {
    if (_tokens != null) return;
    final version = _generation;
    final saved = await _storage.restore();
    if (_generation != version) return;
    _tokens = saved;
    if (saved == null) _status = AccountStatus.unauthenticated;
  }

  void authenticated(CurrentUser user) {
    _user = user;
    _status = AccountStatus.authenticated;
    notifyListeners();
  }

  Future<void> _replace(Tokens? tokens) async {
    _generation++;
    _refreshing = null;
    _tokens = tokens;
    _user = null;
    _status = tokens == null
        ? AccountStatus.unauthenticated
        : AccountStatus.uninitialized;
    notifyListeners();
    if (tokens == null) {
      await _storage.clear();
    } else {
      await _storage.write(tokens);
    }
  }

  Future<void> signOut() => _replace(null);

  Future<void> prepare() async {
    final token = jwt;
    if (token != null && _tokens?.refresh != null && _isJwtExpired(token)) {
      await renew(token);
    }
  }

  Future<void> renew(String rejected) async {
    if (jwt != rejected) return;
    final version = _generation;
    await (_refreshing ??= _refresh(version).whenComplete(() {
      if (_generation == version) _refreshing = null;
    }));
  }

  Future<void> _refresh(int version) async {
    final refresh = _tokens?.refresh;
    if (refresh == null) return signOut();
    final response = await _tokenRequest({
      'grant_type': 'refresh_token',
      'refresh_token': refresh,
      'scope': 'openid profile email offline_access',
    });
    if (_generation != version) return;
    if (response.statusCode == 400 &&
        jsonDecode(response.body)['error'] == 'invalid_grant') {
      return signOut();
    }
    if (response.statusCode != 200) {
      throw Exception('Cannot refresh Microsoft session');
    }
    final data = jsonDecode(response.body);
    final result = await _exchange(data['id_token']);
    if (_generation != version) return;
    if (result.statusCode == 401) return signOut();
    final tokens = (
      jwt: _parseJwt(result),
      refresh: data['refresh_token'] as String? ?? refresh
    );
    await _storage.write(tokens);
    if (_generation == version) _tokens = tokens;
  }

  Future<http.Response> _tokenRequest(Map<String, String> fields) => _http.post(
          Uri.parse(
              'https://login.microsoftonline.com/$_tenantId/oauth2/v2.0/token'),
          body: {
            'client_id': _clientId,
            ...fields
          }).timeout(const Duration(seconds: 20));

  Future<http.Response> _exchange(String idToken) =>
      _post('login', {'providerToken': idToken});

  Future<http.Response> _post(String path, Map<String, String> body) => _http
      .post(Uri.parse('${MyRunshawConfig.apiUrl}/api/auth/$path'),
          headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
      .timeout(const Duration(seconds: 20));

  String _parseJwt(http.Response response) {
    if (response.statusCode != 200) throw Exception('Sign-in failed');
    return jsonDecode(response.body)['token'] as String;
  }

  Future<void> loginWithBypassSecret(String secret) async {
    final result = await _post('demo', {'secret': secret});
    await _replace((jwt: _parseJwt(result), refresh: null));
  }

  final String _tenantId = MyRunshawConfig.entraTenantId;
  final String _clientId = MyRunshawConfig.entraClientId;
  final String _callbackUrlScheme = MyRunshawConfig.oauthCallbackScheme;

  Future<void> loginWithMicrosoft() async {
    // now uses PKCE for security, and requests offline_access for refresh tokens
    try {
      final verifier = _generateCodeVerifier();
      final challenge = _generateCodeChallenge(verifier);

      final authUrl =
          'https://login.microsoftonline.com/$_tenantId/oauth2/v2.0/authorize'
          '?client_id=$_clientId'
          '&response_type=code'
          '&scope=openid%20profile%20email%20offline_access'
          '&redirect_uri=$_callbackUrlScheme://callback'
          '&code_challenge_method=S256'
          '&code_challenge=$challenge'
          '&prompt=select_account';

      final resultUrl = await FlutterWebAuth2.authenticate(
        url: authUrl,
        callbackUrlScheme: _callbackUrlScheme,
      );

      final queryParams = Uri.parse(resultUrl).queryParameters;
      final code = queryParams['code'];

      if (code == null) {
        throw 'Authentication failed: No authorization code received.';
      }

      final response = await _tokenRequest({
        'grant_type': 'authorization_code',
        'code': code,
        'redirect_uri': '$_callbackUrlScheme://callback',
        'code_verifier': verifier,
      });
      if (response.statusCode != 200) {
        throw Exception('Microsoft sign-in failed');
      }
      final data = jsonDecode(response.body);
      final result = await _exchange(data['id_token']);
      await _replace(
          (jwt: _parseJwt(result), refresh: data['refresh_token'] as String?));
    } catch (e) {
      if (e.toString().contains('CANCELED')) throw 'Login cancelled';
      rethrow;
    }
  }

  bool _isJwtExpired(String token) {
    try {
      final payload = _claims(token);
      final exp = payload["exp"] * 1000;
      // better to refresh a bit early as a precaution (5 minutes before expiry)
      return DateTime.now().millisecondsSinceEpoch > (exp - 300000);
    } catch (e) {
      return true;
    }
  }

  String _generateCodeVerifier() {
    final random = math.Random.secure();
    final values = List<int>.generate(32, (i) => random.nextInt(256));
    return base64UrlEncode(values).replaceAll('=', '');
  }

  String _generateCodeChallenge(String verifier) {
    final bytes = utf8.encode(verifier);
    final digest = crypto.sha256.convert(bytes);
    return base64UrlEncode(digest.bytes).replaceAll('=', '');
  }
}
