import 'dart:convert';

import 'kept_files.dart';

/// 지난번에 받은 서버의 답(JSON). 앱을 켤 때 새 답을 기다리는 동안 먼저 보입니다.
///
/// 저장하거나 읽지 못해도 앱은 그대로 돌아야 하므로, 실패하면 없는 것으로 봅니다.
class KeptAnswers {
  KeptAnswers(this._files, this._server);

  final KeptFiles _files;

  /// 받은 서버의 주소. 다른 서버의 답은 쓰지 않습니다.
  final String _server;

  /// [name]으로 둔 답. [owner]가 둘 때와 다르면(회원이 받은 것을 방문자가 볼 때 등) 지우고 null.
  Future<Map<String, dynamic>?> read(String name, {String owner = ''}) async {
    try {
      final bytes = await _files.read(name);
      if (bytes == null) return null;
      final kept = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (kept['server'] == _server && kept['owner'] == owner) {
        return kept['answer'] as Map<String, dynamic>;
      }
      await _files.delete(name);
    } catch (_) {}
    return null;
  }

  Future<void> keep(String name, Map<String, dynamic> answer,
      {String owner = ''}) async {
    try {
      await _files.write(
          name,
          utf8.encode(jsonEncode(
              {'server': _server, 'owner': owner, 'answer': answer})));
    } catch (_) {}
  }

  /// [name]으로 둔 답만 지웁니다.
  Future<void> drop(String name) async {
    try {
      await _files.delete(name);
    } catch (_) {}
  }

  Future<void> forget() async {
    try {
      await _files.clear();
    } catch (_) {}
  }
}
