import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/my_profile_screen.dart';
import 'package:javaboard_app/screens/sign_in_history_screen.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _comment(int id, {String? icon, bool profile = true}) => {
      'id': id,
      'reply': false,
      'deleted': false,
      'hidden': false,
      'author': '회원$id',
      'authorKey': 'key$id',
      'authorProfile': profile,
      'authorIcon': icon,
      'writtenAt': '12-15',
      'content': '내용 $id',
    };

Map<String, dynamic> _articleJson({List<Map<String, String?>>? bio}) => {
      'article': {
        'id': 12,
        'title': '제목',
        'content': '본문',
        'contentHtml': null,
        'author': '글쓴이',
        'authorKey': 'writer',
        'authorProfile': true,
        'authorBio': bio,
        'authorIcon': null,
        'writtenAt': '2026-12-15',
        'views': 3,
      },
      'comments': {
        'items': [_comment(1)],
        'count': 2,
        'pages': {'current': 1, 'total': 2},
      },
    };

Session _session(Future<http.Response> Function(http.Request) handler) =>
    Session(ApiClient(baseUrl: 'http://server', client: MockClient(handler)));

void main() {
  testWidgets('첫 화면이 뜬다', (tester) async {
    final session = _session((_) async => _json([]));
    await tester.pumpWidget(JavaboardApp(session: session));
    expect(find.text('javaboard'), findsOneWidget);
  });

  testWidgets('사이트 앱 설정: 이름과 메뉴를 바꿀 수 있다', (tester) async {
    final session = _session((_) async => _json([]));
    await tester.pumpWidget(JavaboardApp(
      session: session,
      config: JavaboardConfig(
        appName: '2CPU',
        menus: [
          JavaboardMenu(
            label: '사이트 메뉴',
            icon: Icons.star,
            builder: (_, __) => const Scaffold(body: Text('사이트 화면')),
          ),
        ],
      ),
    ));
    expect(find.text('2CPU'), findsOneWidget);
    expect(find.text('javaboard'), findsNothing);
    await tester.tap(find.byTooltip('사이트 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('사이트 화면'), findsOneWidget);
  });

  testWidgets('아이콘이 없으면 닉네임, 있으면 높이 20 그림', (tester) async {
    final api = ApiClient(baseUrl: 'http://server');
    await tester.pumpWidget(MaterialApp(
      home: Column(children: [
        MemberName(const Author(name: '철수'), api: api, signedIn: true),
        MemberName(const Author(name: '영희', icon: '/files/icon.png'),
            api: api, signedIn: true),
      ]),
    ));
    expect(find.text('철수'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.height, 20);
    expect((image.image as NetworkImage).url, 'http://server/files/icon.png');
  });

  testWidgets('닉네임을 누르면 프로필 팝업, 주소는 링크', (tester) async {
    final session = _session((req) async {
      expect(req.url.path, '/api/v1/members/key1/profile');
      return _json({
        'nickname': '회원1',
        'parts': [
          {'text': '안녕하세요 ', 'href': null},
          {'text': 'https://a.com', 'href': 'https://a.com'},
        ],
      });
    });
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberName(
          const Author(name: '회원1', key: 'key1', profile: true),
          api: session.api,
          signedIn: true,
        ),
      ),
    ));
    await tester.tap(find.text('회원1'));
    await tester.pumpAndSettle();
    expect(find.text('회원1 프로필'), findsOneWidget);
    expect(find.textContaining('https://a.com', findRichText: true),
        findsOneWidget);
  });

  testWidgets('프로필 기능이 꺼져 404면 빈 팝업', (tester) async {
    final session = _session((_) async => _json({'detail': '없음'}, 404));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberName(
          const Author(name: '회원1', key: 'key1', profile: true),
          api: session.api,
          signedIn: true,
        ),
      ),
    ));
    await tester.tap(find.text('회원1'));
    await tester.pumpAndSettle();
    expect(find.text('회원1 프로필'), findsOneWidget);
    expect(find.text('닫기'), findsOneWidget);
  });

  testWidgets('프로필 볼 수 없는 회원은 눌러도 팝업 없음', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberName(const Author(name: '회원1', key: 'key1'),
            api: ApiClient(baseUrl: 'http://server'), signedIn: true),
      ),
    ));
    await tester.tap(find.text('회원1'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('30자 닉네임은 한 줄로 줄여 넘치지 않는다', (tester) async {
    const long = '가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          child: Row(children: [
            Flexible(
                child: MemberName(const Author(name: long),
                    api: ApiClient(baseUrl: 'http://server'), signedIn: true)),
          ]),
        ),
      ),
    ));
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('로그인하지 않은 방문자는 눌러도 팝업 없음', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MemberName(const Author(name: '회원1', key: 'key1', profile: true),
            api: ApiClient(baseUrl: 'http://server'), signedIn: false),
      ),
    ));
    await tester.tap(find.text('회원1'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('글 아래 공개 프로필: 있으면 보이고, 없으면 숨김', (tester) async {
    for (final bio in [
      [
        {'text': '자기소개', 'href': null}
      ],
      null,
    ]) {
      final session = _session((_) async => _json(_articleJson(bio: bio)));
      await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            key: UniqueKey(),
            session: session,
            boardCode: 'free',
            articleId: 12),
      ));
      await tester.pumpAndSettle();
      expect(find.text('글쓴이 프로필'), bio == null ? findsNothing : findsOneWidget);
      expect(
          find.byType(AuthorBio), bio == null ? findsNothing : findsOneWidget);
    }
  });

  testWidgets('댓글은 스크롤하면 다음 페이지를 불러온다', (tester) async {
    final asked = <String>[];
    final session = _session((req) async {
      asked.add(req.url.toString());
      if (req.url.path.endsWith('/comments')) {
        return _json({
          'items': [_comment(2, icon: '/files/i.png')],
          'count': 2,
          'pages': {'current': 2, 'total': 2},
        });
      }
      return _json(_articleJson());
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(session: session, boardCode: 'free', articleId: 12),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('댓글 더 보기'));
    await tester.pumpAndSettle();
    expect(
        asked,
        contains(
            'http://server/api/v1/boards/free/articles/12/comments?page=2'));
    expect(find.text('내용 2'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('댓글 더 보기'), findsNothing);
  });

  test('편집기 글 HTML은 글자만 남긴다', () {
    expect(htmlToText('<p>안녕 &amp; <b>반가워</b></p><p>둘째</p>'), '안녕 & 반가워\n둘째');
  });

  testWidgets('내 정보: 아이콘·프로필 기능이 꺼지면(404) 칸을 숨긴다', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    addTearDown(tester.view.resetPhysicalSize);
    for (final enabled in [true, false]) {
      final session = _session((req) async {
        switch (req.url.path) {
          case '/api/v1/me/profile':
            return _json({
              'profile': {'nickname': '나', 'iconUrl': null}
            });
          case '/api/v1/me/icon':
            return enabled
                ? _json({
                    'iconUrl': '/level-icons/a.png',
                    'height': 20,
                    'maxWidth': 80,
                    'maxKb': 50
                  })
                : _json({'detail': '없음'}, 404);
          case '/api/v1/me/bio':
            return enabled
                ? _json({'content': '소개', 'open': true, 'maxLength': 200})
                : _json({'detail': '없음'}, 404);
        }
        return _json({}, 500);
      });
      await tester.pumpWidget(MaterialApp(
          home: MyProfileScreen(key: UniqueKey(), session: session)));
      await tester.pumpAndSettle();
      final shown = enabled ? findsOneWidget : findsNothing;
      expect(find.text('닉네임 아이콘'), shown);
      expect(find.text('아이콘 지우기'), shown);
      expect(find.text('프로필 저장'), shown);
    }
  });

  testWidgets('비밀번호 눈 아이콘: 관리자 설정을 따르고, 값이 없으면 보임', (tester) async {
    for (final (info, shown) in [
      (<String, dynamic>{}, true),
      (<String, dynamic>{'passwordReveal': true}, true),
      (<String, dynamic>{'passwordReveal': false}, false),
    ]) {
      final session = _session((_) async => _json(info));
      await session.loadAppInfo();
      await tester.pumpWidget(
          MaterialApp(home: LoginScreen(key: UniqueKey(), session: session)));
      expect(find.byTooltip('비밀번호 보기'), shown ? findsOneWidget : findsNothing);
      if (shown) {
        await tester.tap(find.byTooltip('비밀번호 보기'));
        await tester.pump();
        final field = tester.widget<TextField>(find.byType(TextField).last);
        expect(field.obscureText, isFalse);
        expect(find.byTooltip('비밀번호 숨기기'), findsOneWidget);
      }
    }
  });

  Map<String, dynamic> signIn(int i) => {
        'time': '12-16 10:$i',
        'success': i.isEven,
        'method': '아이디',
        'result': i.isEven ? '성공' : '비밀번호 틀림',
        'ipAddress': '1.2.3.$i',
        'browser': 'Chrome · Android',
      };

  testWidgets('로그인 기록: 최근 10개, 전체 보기는 페이지를 이어 불러온다', (tester) async {
    final asked = <String>[];
    final session = _session((req) async {
      asked.add(req.url.query);
      final page = int.parse(req.url.queryParameters['page']!);
      return _json({
        'rows': [for (var i = 0; i < (page == 1 ? 20 : 5); i++) signIn(i)],
        'total': 25,
        'page': page,
        'totalPages': 2,
      });
    });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: RecentSignIns(api: session.api)))));
    await tester.pumpAndSettle();
    expect(find.byType(SignInTile), findsNWidgets(10));
    await tester.tap(find.text('전체 보기'));
    await tester.pumpAndSettle();
    expect(find.text('로그인 기록 (25)'), findsOneWidget);
    // 스크롤해서 끝에 가까워지면 다음 페이지를 불러온다.
    await tester.drag(find.byType(ListView), const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(asked, contains('page=2'));
    expect(find.byType(SignInTile), findsWidgets);
    expect(find.text('더 보기'), findsNothing);
  });

  test('서버 주소: 출시 빌드는 https만, 개발 빌드는 http도', () {
    expect(serverAddressProblem('https://a.com', release: true), isNull);
    expect(
        serverAddressProblem('http://10.0.2.2:8080', release: false), isNull);
    expect(serverAddressProblem('http://a.com', release: true), isNotNull);
    expect(serverAddressProblem('', release: true), isNotNull);
    expect(serverAddressProblem('ftp://a.com', release: false), isNotNull);
  });
}
