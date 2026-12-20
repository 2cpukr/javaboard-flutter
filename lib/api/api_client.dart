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
      if (await _renewed(access)) {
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
      if (await _renewed(access)) {
        return _send(method, path, body: body, retried: true);
      }
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) throw ApiException.from(res.statusCode, text);
    if (text.isEmpty) return null;
    return jsonDecode(text);
  }

  /// 지금 하고 있는 토큰 갱신. 401이 여러 개 겹쳐도 갱신은 한 번만 합니다.
  Future<bool>? _refreshing;

  /// [used] 접근 토큰이 401을 받은 뒤: 그사이 다른 요청이 이미 새 토큰을 받았으면
  /// 그것으로 다시 시도하고, 아니면 갱신합니다(겹친 요청은 같은 갱신을 기다림).
  ///
  /// 서버는 로그인 유지 토큰을 한 번만 받아 주므로(쓰면 바뀜), 같은 토큰으로 두 번
  /// 갱신하면 하나는 401이 되어 로그아웃되던 것을 막습니다.
  Future<bool> _renewed(String used) async {
    if (await tokens.accessToken() != used) return true;
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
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
      // 서버가 토큰을 거절했을 때(401)만 지웁니다. 서버 오류·점검(5xx, 503)이면
      // 두고 다음에 다시, 그사이 다시 로그인해 토큰이 바뀌었어도 둡니다.
      if (res.statusCode == 401 && await tokens.refreshToken() == refresh) {
        await tokens.clear();
      }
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
