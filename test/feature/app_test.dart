import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/my_profile_screen.dart';
import 'package:javaboard_app/member/sign_in_history_screen.dart';
import 'package:javaboard_app/photo/auth_image.dart';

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
    expect((image.image as ServerPicture).url, '/files/icon.png');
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

  testWidgets('내 정보: 자기소개와 아이콘은 켠 것만 보이고, 둘 다 끄면(404) 메뉴도 없다', (tester) async {
    for (final (bio, icon) in [
      (true, true),
      (true, false),
      (false, true),
      (false, false)
    ]) {
      final session = _session((req) async => switch (req.url.path) {
            '/api/v1/me/profile' => _json({
                'profile': {'nickname': '나', 'iconUrl': null}
              }),
            '/api/v1/me/icon' when icon => _json({
                'iconUrl': '/level-icons/a.png',
                'height': 20,
                'maxWidth': 80,
                'maxKb': 50
              }),
            '/api/v1/me/bio' when bio =>
              _json({'content': '소개', 'open': true, 'maxLength': 200}),
            _ => _json({'detail': '없음'}, 404),
          });
      await tester.pumpWidget(MaterialApp(
          key: UniqueKey(), home: MyProfileScreen(session: session)));
      await tester.pumpAndSettle();
      final menu = find.text('자기소개·아이콘');
      expect(menu, bio || icon ? findsOneWidget : findsNothing);
      if (!bio && !icon) continue;
      await tester.tap(menu);
      await tester.pumpAndSettle();
      expect(find.text('자기소개 저장'), bio ? findsOneWidget : findsNothing);
      expect(find.text('닉네임 아이콘'), icon ? findsOneWidget : findsNothing);
      expect(find.text('지우기'), icon ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('로그인 기록: 초 없이 새것부터, 끝에 가까워지면 다음 페이지를 불러온다', (tester) async {
    final asked = <String>[];
    final session = _session((req) async {
      if (req.url.path == '/api/v1/me/devices') return _json([]);
      asked.add(req.url.query);
      final page = int.parse(req.url.queryParameters['page']!);
      return _json({
        'rows': [
          for (var i = 10; i < (page == 1 ? 30 : 15); i++)
            {
              'time': '2026-12-${17 - page} 10:$i:59',
              'success': i.isEven,
              'method': '아이디',
              'result': i.isEven ? '성공' : '비밀번호 틀림',
              'ipAddress': '1.2.3.$i',
              'browser': 'Chrome, Android',
            }
        ],
        'total': 25,
        'page': page,
        'totalPages': 2,
      });
    });
    await tester
        .pumpWidget(MaterialApp(home: SignInHistoryScreen(api: session.api)));
    await tester.pumpAndSettle();
    expect(asked, ['page=1']);
    expect(find.text('12-16 10:10   성공'), findsOneWidget);
    expect(find.text('아이디  1.2.3.10  Chrome, Android'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('12-15 10:14   성공'), 400,
        scrollable: find.byType(Scrollable).first);
    expect(asked, ['page=1', 'page=2']);
  });

  testWidgets('로그인한 기기: 이 기기에는 로그아웃이 없고, 누른 기기만 묻고 나서 끊는다', (tester) async {
    final sent = <String>[];
    var devices = [
      {
        'key': 'app-7',
        'kind': 'PHONE',
        'name': 'Android 앱',
        'ipAddress': '1.2.3.4',
        'used': '방금',
        'current': true
      },
      {
        'key': 'web-a',
        'kind': 'COMPUTER',
        'name': 'Whale, Windows',
        'ipAddress': '1.2.3.5',
        'used': '2시간 전',
        'current': false
      },
      {
        'key': 'app-9',
        'kind': 'AI',
        'name': 'Claude, AI 앱',
        'ipAddress': '1.2.3.6',
        'used': '12-24 09:31',
        'current': false
      },
    ];
    final session = _session((req) async {
      if (req.method == 'DELETE') {
        sent.add(req.url.path);
        devices = devices
            .where((each) => !req.url.path.endsWith('/${each['key']}'))
            .toList();
        return http.Response('', 204);
      }
      return req.url.path == '/api/v1/me/devices'
          ? _json(devices)
          : _json({'rows': [], 'total': 0, 'page': 1, 'totalPages': 1});
    });
    await tester
        .pumpWidget(MaterialApp(home: SignInHistoryScreen(api: session.api)));
    await tester.pumpAndSettle();
    expect(find.text('Android 앱  지금 이 기기'), findsOneWidget);
    expect(find.text('로그아웃'), findsNWidgets(2));
    expect(find.text('1.2.3.5  2시간 전'), findsOneWidget);

    await tester.tap(find.text('로그아웃').first);
    await tester.pumpAndSettle();
    expect(find.text('Whale, Windows에서 로그아웃할까요?'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, '로그아웃'));
    await tester.pumpAndSettle();
    expect(sent, ['/api/v1/me/devices/web-a']);
    expect(find.text('Whale, Windows'), findsNothing);
    expect(find.text('Claude, AI 앱'), findsOneWidget);
    expect(find.text('로그아웃했습니다.'), findsOneWidget);
  });
}
