import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/home_data.dart';

import '../support/fake_server.dart';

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

  test('회원가입 규칙과 회원에게만 보이는 댓글: 옛 서버처럼 값이 없어도 읽는다', () {
    expect(SignupForm.from(const {}).hints, isEmpty);
    expect(
        SignupForm.from(const {
          'hints': {'username': '4~50자', 'password': null}
        }).hints['username'],
        '4~50자');
    CommentPage comments(Map<String, Object?> json) => ArticleDetail.from({
          'article': {'id': 1},
          'comments': json
        }).comments;
    expect(comments({'count': 3}).membersOnly, isFalse);
    final hidden = comments({'items': null, 'count': 3, 'membersOnly': true});
    expect(
        (hidden.membersOnly, hidden.count, hidden.items.length), (true, 3, 0));
  });

  test('회원가입 규칙: 어긴 첫 규칙의 말만, 모자란 것은 모아서 한 번에 말한다', () {
    final form = SignupForm.from(FakeServer.signupForm);
    for (final (box, text, problem) in [
      ('username', 'newbie', null),
      ('username', '한글', '아이디는 영문·숫자·점·밑줄·하이픈만 됩니다.'),
      ('username', 'ab', '아이디는 4~50자여야 합니다.'),
      ('password', 'Pass!word1', null),
      ('password', 'abc', '비밀번호에 더 필요한 것: 8자 이상, 숫자, 특수문자'),
      // 서버는 이모지도 한 글자로 셉니다.
      ('nickname', '👍', '닉네임은 2~30자여야 합니다.'),
      ('nickname', '👍' * 30, null),
      ('규칙 없는 칸', '아무거나', null),
    ]) {
      expect(form.problem(box, text), problem, reason: '$box $text');
    }
    expect(SignupForm.from(const {}).problem('username', 'ab'), isNull);
  });

  test('SNS 계정: 닉네임·이메일이나 같은 이메일의 계정이 없어도 읽는다', () {
    final bare = SocialSignup(const {}, const {'provider': '애플'});
    expect((bare.nickname, bare.email, bare.account), (null, null, null));
    final hidden = SocialSignup(const {}, const {
      'provider': '애플',
      'account': {'username': null, 'refusal': '연동할 수 없습니다.'}
    });
    expect(hidden.account, (username: null, refusal: '연동할 수 없습니다.'));
  });

  test('첫 화면 글: 게시판마다의 새 글이 없어도 읽는다', () {
    final api = ApiClient(baseUrl: 'http://server');
    final old = HomePosts(api, {'recent': null});
    expect([...old.recent.rows, ...old.popular, ...old.newest.keys], isEmpty);
    final home = HomePosts(api, {
      'newest': [
        {
          'boardCode': 'free',
          'boardName': '자유',
          'article': {'id': 3}
        }
      ]
    });
    expect(home.newest, {
      'free': {'id': 3}
    });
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
    expect(
        ApiException.from(409, '{"errors":{"username":["이미 있습니다.","4자 이상"]}}')
            .fields,
        {'username': '이미 있습니다.\n4자 이상'});
    for (final body in ['', '<html>502 Bad Gateway</html>', '[]', 'null']) {
      expect(ApiException.from(502, body).message, '요청을 처리하지 못했습니다. (502)',
          reason: body);
    }
  });
}
