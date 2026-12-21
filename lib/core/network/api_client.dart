import 'package:flutter/foundation.dart';
import 'package:runshaw/utils/http/http_client_factory.dart'
    if (dart.library.js_interop) 'package:runshaw/utils/http/http_client_factory_web.dart'
    as http_factory;
import 'package:runshaw/core/auth/token_storage.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:runshaw/core/auth/session_manager.dart';
import 'package:runshaw/utils/config.dart';

class ApiClient {
  factory ApiClient({http.Client? transport, TokenStorage? storage}) {
    final httpClient = transport ?? http_factory.httpClient();
    return ApiClient._(
        httpClient, SessionManager(httpClient, storage ?? TokenStorage()));
  }
  ApiClient._(this._http, this.session);

  void dispose() {
    session.dispose();
    _http.close();
  }

  final http.Client _http;
  final SessionManager session;
  bool debugOffline = false;
  static const _timeout = Duration(seconds: 30);

  Future<http.Response> get(String path) => _request('GET', path);
  Future<http.Response> delete(String path) => _request('DELETE', path);
  Future<http.Response> post(String path, {Map<String, dynamic>? body}) =>
      _request('POST', path, body);
  Future<http.Response> put(String path, {Map<String, dynamic>? body}) =>
      _request('PUT', path, body);

  Future<http.Response> _request(String method, String path,
      [Map<String, dynamic>? body]) async {
    final version = session.generation;
    final response = await _send(() async {
      final request =
          http.Request(method, Uri.parse('${MyRunshawConfig.apiUrl}$path'));
      request.headers['Content-Type'] = 'application/json';
      if (body != null) request.body = jsonEncode(body);
      return request;
    });
    final result = await http.Response.fromStream(response).timeout(_timeout);
    if (version != session.generation) throw const SessionExpired();
    return result;
  }

  Future<http.StreamedResponse> multipart(String path, String filePath) =>
      _send(() async {
        final request = http.MultipartRequest(
            'POST', Uri.parse('${MyRunshawConfig.apiUrl}$path'));
        request.files.add(await http.MultipartFile.fromPath('file', filePath));
        return request;
      });

  // Rebuild requests on retry because multipart streams are single-use.
  Future<http.StreamedResponse> _send(
      Future<http.BaseRequest> Function() build) async {
    if (kDebugMode && debugOffline) {
      throw http.ClientException('Simulated offline mode');
    }
    final version = session.generation;
    await session.prepare();
    for (var attempt = 0;; attempt++) {
      final request = await build();
      final token = session.jwt;
      if (token == null || session.generation != version) {
        throw const SessionExpired();
      }
      request.headers.addAll(
          {'Accept': 'application/json', 'Authorization': 'Bearer $token'});
      final response = await _http.send(request).timeout(_timeout);
      if (response.statusCode != 401 && version == session.generation) {
        return response;
      }
      await response.stream.drain<void>().timeout(_timeout);
      if (version != session.generation) throw const SessionExpired();
      if (attempt == 1) {
        if (token == session.jwt) await session.signOut();
        throw const SessionExpired();
      }
      await session.renew(token);
    }
  }
}

class SessionExpired implements Exception {
  const SessionExpired();
  @override
  String toString() => 'Session expired. Please sign in again.';
}

/// helper to parse standard error formats from the backend
String humanResponse(String body) {
  try {
    final jsonBody = jsonDecode(body);
    if (jsonBody["error"] != null) {
      return jsonBody["error"];
    } else if (jsonBody["detail"] != null) {
      return jsonBody["detail"];
    }
  } catch (e) {
    // not JSON, or empty response
  }
  return "An error occurred";
}
