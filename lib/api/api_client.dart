import 'dart:convert';

import 'package:http/http.dart' as http;

import 'token_store.dart';

/// javaboard 서버(/api/v1)와 통신하는 곳.
///
/// 로그인하면 접근 토큰을 Authorization: Bearer 헤더로 보내고, 401이 오면
/// 로그인 유지 토큰으로 한 번 새로 받은 뒤 다시 시도합니다.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    http.Client? client,
    TokenStore? tokens,
  })  : _client = client ?? http.Client(),
        tokens = tokens ?? MemoryTokenStore();

  static const appVersion = '0.1.0';

  final String baseUrl;
  final http.Client _client;
  final TokenStore tokens;

  /// 서버가 준 주소(상대 주소일 수 있음)를 앱에서 열 수 있는 주소로 바꿉니다.
  String resolve(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$baseUrl${url.startsWith('/') ? '' : '/'}$url';
  }

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, [Object? body]) =>
      _send('POST', path, body: body);

  Future<dynamic> put(String path, [Object? body]) =>
      _send('PUT', path, body: body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  /// 파일 하나를 multipart로 올립니다(칸 이름 [field]).
  Future<dynamic> upload(
      String path, String field, List<int> bytes, String filename,
      {bool retried = false}) async {
    final request = http.MultipartRequest('POST', Uri.parse(resolve(path)));
    request.headers['Accept'] = 'application/json';
    request.headers['X-App-Version'] = appVersion;
    final access = await tokens.accessToken();
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    request.files
        .add(http.MultipartFile.fromBytes(field, bytes, filename: filename));
    final res = await http.Response.fromStream(await _client.send(request));
    if (res.statusCode == 401 && access != null && !retried) {
      if (await _refresh()) {
        return upload(path, field, bytes, filename, retried: true);
      }
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) throw ApiException.from(res.statusCode, text);
    return text.isEmpty ? null : jsonDecode(text);
  }

  Future<dynamic> _send(String method, String path,
      {Object? body, bool retried = false}) async {
    final request = http.Request(method, Uri.parse(resolve(path)));
    request.headers['Accept'] = 'application/json';
    request.headers['X-App-Version'] = appVersion;
    final access = await tokens.accessToken();
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final res = await http.Response.fromStream(await _client.send(request));
    if (res.statusCode == 401 && access != null && !retried) {
      if (await _refresh()) {
        return _send(method, path, body: body, retried: true);
      }
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) throw ApiException.from(res.statusCode, text);
    if (text.isEmpty) return null;
    return jsonDecode(text);
  }

  Future<bool> _refresh() async {
    final refresh = await tokens.refreshToken();
    if (refresh == null) return false;
    final res = await _client.post(
      Uri.parse(resolve('/api/v1/auth/refresh')),
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=utf-8',
        'X-App-Version': appVersion,
      },
      body: jsonEncode({'refreshToken': refresh}),
    );
    if (res.statusCode != 200) {
      await tokens.clear();
      return false;
    }
    await tokens
        .save(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    return true;
  }
}

class ApiException implements Exception {
  ApiException(this.statusCode, this.message);

  /// 서버 오류(ProblemDetail의 detail)에서 사람이 읽을 문장을 꺼냅니다.
  factory ApiException.from(int status, String body) {
    String? message;
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final errors = json['errors'];
        if (errors is List && errors.isNotEmpty) {
          message = errors.join('\n');
        } else {
          message = (json['detail'] ?? json['message'])?.toString();
        }
      }
    } catch (_) {}
    return ApiException(status, message ?? '요청을 처리하지 못했습니다. ($status)');
  }

  final int statusCode;
  final String message;

  bool get notFound => statusCode == 404;

  @override
  String toString() => message;
}
