import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http_parser/http_parser.dart';

import 'app_version.dart';
import 'kept_answers.dart';
import 'kept_files.dart';
import 'photo_cache.dart';
import 'public_pictures.dart';
import 'recent_answers.dart';
import 'request_key.dart';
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
    this.appHeaders = const {},
    this.answerWithin = const Duration(seconds: 20),
    this.transferWithin = const Duration(minutes: 5),
  })  : _client = client ?? IOClient(HttpClient()..idleTimeout = keepOpen),
        tokens = tokens ?? MemoryTokenStore();

  /// 답을 받은 연결을 이만큼 열어 두고 다시 씁니다(새로 맺으면 보안 연결에만 약 4.6KB). 서버가 먼저 닫으면 그때
  /// 보낸 요청이 실패할 수 있어 서버(내장 톰캣 60초, nginx 기본 75초)보다 짧게.
  static const keepOpen = Duration(seconds: 55);

  static const _keyHeader = 'Idempotency-Key';

  final String baseUrl;
  final http.Client _client;
  final TokenStore tokens;

  /// 우리 서버에 보내는 모든 요청에 붙는 앱 버전·플랫폼([appVersionHeaders]).
  final Map<String, String> appHeaders;

  /// 서버가 로그인 유지 토큰을 거절해 이 기기의 로그인이 끝났을 때 부릅니다([Session]이 넣음).
  void Function()? onSignedOut;

  /// 서버가 이 시간 안에 답하지 않으면 그만 기다립니다.
  final Duration answerWithin;

  /// 파일을 올리거나 받을 때는 주고받는 시간까지 넉넉히.
  final Duration transferWithin;

  /// 요청을 보내고 답을 끝까지 받습니다. [sending]은 답이 오기 시작할 때까지,
  /// [receiving]은 다 받을 때까지 기다리는 시간입니다.
  Future<http.Response> _answer(http.BaseRequest request,
      {Duration? sending, Duration? receiving}) async {
    try {
      final res = await _client.send(request).timeout(sending ?? answerWithin);
      final answer = await http.Response.fromStream(res)
          .timeout(receiving ?? answerWithin);
      _answered = true;
      return answer;
    } on TimeoutException {
      throw ApiException(0, '서버가 답하지 않습니다. 잠시 뒤에 다시 시도해 주세요.');
    } on Exception {
      // 끊긴 인터넷, 받다가 끊김, 보안 연결 실패(로그인해야 쓰는 와이파이). 까닭에는 서버 주소가 들어 있어 버립니다.
      throw ApiException.unreachable();
    }
  }

  /// 서버가 준 주소(상대 주소일 수 있음)를 앱에서 열 수 있는 주소로 바꿉니다.
  String resolve(String url) {
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    return '$baseUrl${url.startsWith('/') ? '' : '/'}$url';
  }

  /// 우리 서버의 주소인지(주소 앞부분이 아니라 서버(origin)가 같은지 봅니다).
  bool isOurs(String url) {
    try {
      return Uri.parse(resolve(url)).origin == Uri.parse(baseUrl).origin;
    } catch (_) {
      return false;
    }
  }

  /// [within]은 서버가 답을 만드는 데 오래 걸리는 것만 넉넉히.
  Future<dynamic> get(String path, {Duration? within}) =>
      _send('GET', path, within: within);

  /// 5분([RecentAnswers.keepFor]) 안에 물은 것이면 그때의 답을 줍니다. [fresh]면 새로 묻습니다.
  Future<dynamic> getRecent(String path, {bool fresh = false}) =>
      _recent.of(path, () => get(path), fresh: fresh);

  RecentAnswers _recent = RecentAnswers();

  /// 회원의 권한이 달라졌을 때 [getRecent]가 다시 묻게 합니다.
  void forgetRecent() => _recent = RecentAnswers();

  Future<dynamic> post(String path,
          [Object? body, Map<String, String> headers = const {}]) =>
      _send('POST', path, body: body, headers: headers);

  static const _markHeader = 'X-Daily-Mark';

  /// 서버가 이 기기에 준 오늘의 표시. 누구인지는 들어 있지 않고, 앱을 끄면 잊습니다.
  String? _dailyMark;

  /// 배너·팝업을 보았다고 알립니다. 서버는 오늘의 표시마다 하루 한 번만 셉니다.
  /// 표시가 없으면(하루가 바뀌었으면) 세지 않고 표시를 주므로(202) 그것으로 한 번 더 알립니다.
  Future<void> report(String path) async {
    if (await _reported(path) == 202) await _reported(path);
  }

  Future<int> _reported(String path) async {
    final request = http.Request('POST', Uri.parse(resolve(path)));
    request.headers.addAll(appHeaders);
    final mark = _dailyMark;
    if (mark != null) request.headers[_markHeader] = mark;
    final res = await _answer(request);
    _dailyMark = res.headers[_markHeader.toLowerCase()] ?? mark;
    return res.statusCode;
  }

  /// 두 번 되면 안 되는 POST. 답을 못 받아 같은 내용을 다시 보내면 서버가 한 번만 하고 처음 답을 줍니다.
  Future<dynamic> postOnce(RequestKey key, String path, Object body) async {
    final answer = await _send('POST', path,
        body: body, key: key.forContent('$path ${jsonEncode(body)}'));
    key.done();
    return answer;
  }

  Future<dynamic> put(String path, [Object? body]) =>
      _send('PUT', path, body: body);

  Future<dynamic> delete(String path, [Object? body]) =>
      _send('DELETE', path, body: body);

  /// 파일 하나를 multipart로 올립니다(칸 이름 [field]).
  Future<dynamic> upload(
          String path, String field, List<int> bytes, String filename,
          {UploadProgress? onProgress}) =>
      _multipart(
          'POST',
          path,
          () => [
                http.MultipartFile(field, _chunks(bytes), bytes.length,
                    filename: filename)
              ],
          onProgress: onProgress);

  /// 글쓰기·수정처럼 JSON 한 칸([part])과 파일 여러 개([fileField], 기본 files)를 함께 보냅니다.
  /// [onProgress]를 주면 보낸 크기와 전체 크기(바이트)를 올리는 동안 알려 줍니다.
  /// [named]는 칸 이름이 저마다 다른 파일입니다. [once]를 주면 [postOnce]처럼 다시 보내도 한 번만 됩니다.
  Future<dynamic> sendWithFiles(String method, String path, String part,
      Map<String, dynamic> json, List<UploadFile> files,
      {UploadProgress? onProgress,
      String fileField = 'files',
      Map<String, UploadFile> named = const {},
      RequestKey? once}) async {
    final uploads = [
      for (final file in files) (fileField, file),
      for (final MapEntry(:key, :value) in named.entries) (key, value),
    ];
    final answer = await _multipart(
        method,
        path,
        () => [
              http.MultipartFile.fromString(part, jsonEncode(json),
                  contentType: MediaType('application', 'json')),
              for (final (field, file) in uploads)
                http.MultipartFile(
                    field, _chunks(file.bytes), file.bytes.length,
                    filename: file.name),
            ],
        onProgress: onProgress,
        key: once?.forContent([
          path,
          jsonEncode(json),
          for (final (field, file) in uploads)
            '$field ${file.name} ${file.bytes.length}',
        ].join(' ')));
    once?.done();
    return answer;
  }

  /// 진행 표시가 한 번에 0에서 100으로 뛰지 않게 파일을 작은 조각으로 나눠 보냅니다.
  static Stream<List<int>> _chunks(List<int> bytes) async* {
    const size = 64 * 1024;
    for (var start = 0; start < bytes.length; start += size) {
      final end = start + size < bytes.length ? start + size : bytes.length;
      yield bytes.sublist(start, end);
    }
  }

  Future<dynamic> _multipart(
      String method, String path, List<http.MultipartFile> Function() parts,
      {bool retried = false, UploadProgress? onProgress, String? key}) async {
    final request = http.MultipartRequest(method, Uri.parse(resolve(path)));
    request.headers['Accept'] = 'application/json';
    request.headers.addAll(appHeaders);
    final access = await _access();
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    if (key != null) request.headers[_keyHeader] = key;
    request.files.addAll(parts());
    final res = await _answer(
        onProgress == null ? request : _ProgressRequest(request, onProgress),
        sending: transferWithin);
    if (res.statusCode == 401 && access != null && !retried) {
      if (await _renewed(access)) {
        return _multipart(method, path, parts,
            retried: true, onProgress: onProgress, key: key);
      }
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) throw ApiException.from(res.statusCode, text);
    return text.isEmpty ? null : jsonDecode(text);
  }

  /// 누구에게나 같은 답(앱 설정, 배너)을 기기에 둔 것.
  late final keptSite = KeptAnswers(KeptFiles('site'), baseUrl);

  /// 로그인에 따라 다른 답(첫 화면 글)을 기기에 둔 것. 로그인이 바뀌면 [forgetLogin]이 지웁니다. 둘 때는 묻는 사이에
  /// [login]이 바뀌지 않았는지 봅니다.
  late final keptMine = KeptAnswers(KeptFiles('login'), baseUrl);

  /// 지금 로그인의 표시. 로그인하거나 로그아웃하거나 로그인이 끊기면 새것이 됩니다.
  Object get login => _login;
  Object _login = Object();

  /// 이 로그인으로 받아 둔 것(사진, 첫 화면 글)을 메모리와 기기에서 모두 버립니다.
  Future<void> forgetLogin() {
    _login = Object();
    _photos = PhotoCache();
    forgetRecent();
    return keptMine.forget();
  }

  /// 받아 둔 사진. 회원만 보는 사진이 있으므로 로그인이 바뀌면 [forgetLogin]으로 버립니다.
  PhotoCache _photos = PhotoCache();

  /// 이미 받아 둔 사진. 없으면 null.
  Uint8List? photo(String url) => _photos[url];

  /// 누구에게나 같은 그림(배너, 아이콘)을 기기에 둔 것. 로그인이 바뀌어도 그대로 둡니다.
  late final _pictures = PublicPictures(KeptFiles('pictures'));

  /// 사진을 받아 둡니다. 받는 사이 로그인이 바뀌면 남기지 않습니다.
  Future<Uint8List> loadPhoto(String url) async {
    final photos = _photos;
    if (!isOurs(url)) return photos[url] = await getBytes(url);
    final address = Uri.parse(resolve(url));
    if (!PublicPictures.has(address)) return photos[url] = await getBytes(url);
    final kept = await _pictures.read(address);
    final picture = photos[url] = kept ?? await getBytes(url);
    if (kept == null) unawaited(_pictures.keep(address, picture));
    return picture;
  }

  /// 사진·파일을 토큰과 함께 받습니다(회원만 보는 게시판의 사진도 보이게).
  Future<Uint8List> getBytes(String path, {bool retried = false}) async {
    final request = http.Request('GET', Uri.parse(resolve(path)));
    // 토큰과 앱 버전은 우리 서버에만 보냅니다(본문에 들어 있는 다른 사이트 사진에는 보내지 않음).
    final ours = isOurs(path);
    final access = ours ? await _access() : null;
    if (ours) request.headers.addAll(appHeaders);
    if (access != null) {
      request.headers['Authorization'] = 'Bearer $access';
    }
    final res = await _answer(request, receiving: transferWithin);
    if (res.statusCode == 401 && access != null && !retried) {
      if (await _renewed(access)) return getBytes(path, retried: true);
    }
    if (res.statusCode >= 400) {
      throw ApiException.from(
          res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true));
    }
    return res.bodyBytes;
  }

  Future<dynamic> _send(String method, String path,
      {Object? body,
      bool retried = false,
      String? key,
      Duration? within,
      Map<String, String> headers = const {}}) async {
    final request = http.Request(method, Uri.parse(resolve(path)));
    request.headers['Accept'] = 'application/json';
    request.headers.addAll(appHeaders);
    request.headers.addAll(headers);
    final access = await _access();
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    if (key != null) request.headers[_keyHeader] = key;
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.body = jsonEncode(body);
    }
    final res = await _answer(request, sending: within);
    if (res.statusCode == 401 && access != null && !retried) {
      if (await _renewed(access)) {
        return _send(method, path,
            body: body,
            retried: true,
            key: key,
            within: within,
            headers: headers);
      }
    }
    final text = utf8.decode(res.bodyBytes);
    if (res.statusCode >= 400) throw ApiException.from(res.statusCode, text);
    if (text.isEmpty) return null;
    return jsonDecode(text);
  }

  /// 요청에 붙일 접근 토큰. 끝난 토큰이면 새로 받은 뒤에 줍니다(보냈다가 401을 받고 다시 보내지 않게).
  ///
  /// 앱을 켤 때의 첫 요청들은 그대로 보냅니다. 연결을 새로 맺는 동안에는 갱신을 기다리는 쪽이 더 늦습니다.
  Future<String?> _access() async {
    final access = await tokens.accessToken();
    if (access == null || !_answered) return access;
    final until = await tokens.accessUntil();
    if (until == null || DateTime.now().isBefore(until)) return access;
    await _renewed(access);
    return tokens.accessToken();
  }

  /// 앱을 켠 뒤로 서버의 답을 받은 적이 있는지.
  bool _answered = false;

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
    final request =
        http.Request('POST', Uri.parse(resolve('/api/v1/auth/refresh')))
          ..headers.addAll({
            'Accept': 'application/json',
            'Content-Type': 'application/json; charset=utf-8',
            ...appHeaders,
          })
          ..body = jsonEncode({'refreshToken': refresh});
    final res = await _answer(request);
    if (res.statusCode != 200) {
      // 서버가 토큰을 거절했을 때(401)만 지웁니다. 서버 오류·점검(5xx, 503)이면
      // 두고 다음에 다시, 그사이 다시 로그인해 토큰이 바뀌었어도 둡니다.
      if (res.statusCode == 401 && await tokens.refreshToken() == refresh) {
        await tokens.clear();
        await forgetLogin();
        onSignedOut?.call();
      }
      return false;
    }
    await tokens
        .save(jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
    return true;
  }
}

/// 올릴 파일 하나.
class UploadFile {
  const UploadFile(this.name, this.bytes);

  final String name;
  final List<int> bytes;
}

class ApiException implements Exception {
  ApiException(this.statusCode, this.message,
      {this.fields = const {}, this.code});

  /// 서버 오류(ProblemDetail의 detail)에서 사람이 읽을 문장을 꺼냅니다.
  factory ApiException.from(int status, String body) {
    String? message;
    String? code;
    var fields = const <String, String>{};
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        code = json['code']?.toString();
        // 칸별 이유: {"content": ["댓글은 5자 이상 입력하세요."]}
        final errors = json['errors'];
        if (errors is Map) {
          fields = {
            for (final MapEntry(:key, :value) in errors.entries)
              '$key': value is List ? value.join('\n') : '$value'
          };
        }
        if (fields.isNotEmpty) {
          message = fields.values.join('\n');
        } else if (errors is List && errors.isNotEmpty) {
          message = errors.join('\n');
        } else {
          message = (json['detail'] ?? json['message'])?.toString();
        }
      }
    } catch (_) {}
    return ApiException(status, message ?? '요청을 처리하지 못했습니다. ($status)',
        fields: fields, code: code);
  }

  /// 서버에 닿지 못함.
  ApiException.unreachable()
      : this(0, '서버에 연결하지 못했습니다.\n인터넷 연결을 확인하고 다시 시도해 주세요.');

  /// 서버의 답(HTTP 상태). 답을 받지 못했으면 0.
  final int statusCode;
  final String message;

  /// 틀린 칸 이름과 그 이유. 칸 때문이 아니면 비어 있습니다.
  final Map<String, String> fields;

  /// 앱이 이어서 할 일이 있는 거절의 이름(예: [humanCheck]). 없으면 null.
  final String? code;

  /// 가입하려면 먼저 사람인지 확인해야 합니다.
  static const humanCheck = 'HUMAN_CHECK_REQUIRED';

  bool get notFound => statusCode == 404;

  /// 볼 권한이 없음(로그인하지 않은 때면 로그인하면 될 수도 있음).
  bool get refused => statusCode == 401 || statusCode == 403;

  /// 다시 하면 될 수도 있음(답을 받지 못함, 요청이 몰림, 서버 문제).
  bool get temporary =>
      statusCode == 0 || statusCode == 429 || statusCode >= 500;

  @override
  String toString() => message;
}

/// 올리는 동안 보낸 크기와 전체 크기(바이트)를 받습니다.
typedef UploadProgress = void Function(int sent, int total);

/// multipart 요청을 그대로 보내면서 보낸 크기를 셉니다.
class _ProgressRequest extends http.BaseRequest {
  _ProgressRequest(this._inner, this._onProgress)
      : super(_inner.method, _inner.url);

  final http.MultipartRequest _inner;
  final UploadProgress _onProgress;

  @override
  http.ByteStream finalize() {
    final total = _inner.contentLength;
    final body = _inner.finalize();
    headers.addAll(_inner.headers);
    contentLength = total;
    super.finalize();
    var sent = 0;
    return http.ByteStream(body.map((chunk) {
      sent += chunk.length;
      _onProgress(sent, total);
      return chunk;
    }));
  }
}
