import 'dart:convert';

import 'package:http/http.dart' as http;

/// javaboard 서버와 통신하는 곳.
///
/// 회원용 JSON API는 아직 서버에 없습니다(지금 JSON API는 /api/admin/** 관리자용뿐).
/// 서버에 API가 생기면 여기에 메서드를 하나씩 추가합니다.
class ApiClient {
  ApiClient({required this.baseUrl, http.Client? client})
      : _client = client ?? http.Client();

  final String baseUrl;
  final http.Client _client;

  Future<dynamic> getJson(String path) async {
    final res = await _client.get(
      Uri.parse('$baseUrl$path'),
      headers: {'Accept': 'application/json'},
    );
    if (res.statusCode >= 400) {
      throw ApiException(res.statusCode, res.body);
    }
    return jsonDecode(utf8.decode(res.bodyBytes));
  }
}

class ApiException implements Exception {
  ApiException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'ApiException($statusCode)';
}
