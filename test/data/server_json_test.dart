import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';

/// 서버가 준 JSON을 앱이 바르게 읽는지: 빠진 칸, 큰 번호, 한글·그림 글자, 오류 모양.
void main() {
  test('글: 칸이 빠지거나 null이어도 읽는다', () {
    final article = ArticleDetail.from({
      'article': {'id': 1, 'title': null, 'content': null, 'author': null},
      'comments': null,
      'attachments': null,
      'votes': null,
      'poll': null,
    });
    expect(article.id, 1);
    expect(article.title, '');
    expect(article.body, '');
    expect(article.comments.items, isEmpty);
    expect(article.votes, isNull);
  });

  test('글 목록: 모르는 칸은 무시하고, 큰 글 번호도 그대로 읽는다', () {
    final row = ArticleRow.from({
      'id': 9007199254740991,
      'title': '제목',
      'author': '글쓴이',
      '새로 생긴 칸': {'a': 1},
    });
    expect(row.id, 9007199254740991);
    expect(row.comments, 0);
    expect(row.secret, isFalse);
  });

  test('한글과 그림 글자(이모지)가 깨지지 않고 오간다', () async {
    const text = '안녕하세요 👨‍👩‍👧 "따옴표" \\ \n둘째 줄';
    final api = ApiClient(
        baseUrl: 'http://server',
        // 받은 것을 글자 종류(charset) 표시 없이 그대로 돌려줍니다.
        client:
            MockClient((req) async => http.Response.bytes(req.bodyBytes, 200)));
    expect(await api.post('/echo', {'content': text}), {'content': text});
  });

  test('오류: 서버의 이유를 보이고, JSON이 아니면(프록시 오류 화면) 기본 문구', () {
    expect(ApiException.from(400, '{"detail":"제목을 입력하세요."}').message,
        '제목을 입력하세요.');
    expect(ApiException.from(400, '{"detail":"x","errors":["가","나"]}').message,
        '가\n나');
    // 입력 검사에 걸리면 서버는 칸마다 이유를 줍니다.
    expect(
        ApiException.from(
                400,
                '{"detail":"요청 필드 검증에 실패했습니다.","errors":'
                '{"title":["제목을 입력하세요."],"content":["너무 짧습니다."]}}')
            .message,
        '제목을 입력하세요.\n너무 짧습니다.');
    for (final body in ['', '<html>502 Bad Gateway</html>', '[]', 'null']) {
      expect(ApiException.from(502, body).message, '요청을 처리하지 못했습니다. (502)',
          reason: body);
    }
  });
}
