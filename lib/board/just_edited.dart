import 'package:flutter/foundation.dart';

import 'article_models.dart';

/// 이 앱에서 방금 고친 글이나 댓글과, 방금 연 글의 댓글 수. 이미 받아 둔 목록(게시판, 첫 화면, 내 활동, 검색)이 이것을
/// 듣고, 서버에 다시 묻지 않고 그 줄의 글자와 수만 바꿉니다(보던 자리 그대로).
class JustEdited extends ChangeNotifier {
  int? _article;
  int? _comment;
  String _text = '';
  bool _secret = false;
  int? _comments;

  /// 이 앱에서 올리거나 지운 글의 수. 달라졌으면 첫 화면은 받아 둔 글을 새로 받습니다.
  int get posts => _posts;
  int _posts = 0;

  /// "일반판매"를 켜거나 끈 수. 달라졌으면 첫 화면은 이어 받은 글까지 새로 받습니다(판매자 그룹의 글이 빠지거나 돌아옴).
  int get choices => _choices;
  int _choices = 0;

  /// "일반판매"를 켜거나 끈 것이 서버에 저장됐습니다.
  void chosen() => _choices++;

  /// 글을 고쳐 저장했습니다.
  void article(int id, String title, {required bool secret}) {
    _article = id;
    _comment = null;
    _comments = null;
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

  /// 연 글의 지금 댓글 수. 방금 쓰거나 지운 댓글이 목록의 수에도 보입니다.
  void counted(int id, int comments) {
    _article = id;
    _comment = null;
    _comments = comments;
    notifyListeners();
  }

  /// 새 글을 올렸거나 글을 지웠습니다.
  void posted() {
    _article = _comment = null;
    _posts++;
    notifyListeners();
  }

  void renew(Iterable<ArticleRow> rows) {
    for (final row in rows) {
      if (row.id != _article) continue;
      if (_comments case final comments?) {
        row.comments = comments;
        continue;
      }
      row.title = _text;
      row.secret = _secret;
    }
  }

  /// 서버가 준 모양 그대로 둔 목록. 검색 결과의 제목은 조각으로 나뉘어 있습니다.
  void renewJson(Iterable<Map<String, dynamic>> rows) {
    for (final row in rows) {
      if (_article != null && (row['articleId'] ?? row['id']) == _article) {
        if (_comments case final comments?) {
          // 댓글 수를 보이지 않는 목록(검색)에는 더하지 않습니다.
          if (row['comments'] != null) row['comments'] = comments;
          continue;
        }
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
