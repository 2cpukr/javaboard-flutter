import 'package:flutter/foundation.dart';

import 'article_models.dart';

/// 이 앱에서 방금 고친 글이나 댓글. 이미 받아 둔 목록(게시판, 첫 화면, 내 활동, 검색)이 이것을 듣고, 서버에 다시
/// 묻지 않고 그 줄의 글자만 바꿉니다(보던 자리 그대로).
class JustEdited extends ChangeNotifier {
  int? _article;
  int? _comment;
  String _text = '';
  bool _secret = false;

  /// 글을 고쳐 저장했습니다.
  void article(int id, String title, {required bool secret}) {
    _article = id;
    _comment = null;
    _text = title;
    _secret = secret;
    notifyListeners();
  }

  /// 댓글을 고쳐 저장했습니다.
  void comment(int id, String content) {
    _article = null;
    _comment = id;
    _text = content;
    notifyListeners();
  }

  void renew(Iterable<ArticleRow> rows) {
    for (final row in rows) {
      if (row.id != _article) continue;
      row.title = _text;
      row.secret = _secret;
    }
  }

  /// 서버가 준 모양 그대로 둔 목록. 검색 결과의 제목은 조각으로 나뉘어 있습니다.
  void renewJson(Iterable<Map<String, dynamic>> rows) {
    for (final row in rows) {
      if (_article != null && (row['articleId'] ?? row['id']) == _article) {
        row['title'] = row['title'] is List
            ? [
                {'text': _text}
              ]
            : _text;
        row['secret'] = _secret;
      } else if (_comment != null && row['commentId'] == _comment) {
        row['text'] = _text;
      }
    }
  }
}
