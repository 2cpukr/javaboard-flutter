import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/attendance/attendance_screen.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/favorite_boards.dart';
import 'package:javaboard_app/board/my_boards_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

/// 내 게시판(별): 로그인하면 계정에 두어 웹과 같고, 마이페이지에서 순서를 바꾸고 뺍니다.
void main() {
  late List<String> sent;
  late List<String> kept;

  Object answer() => [
        for (final code in kept) {'code': code, 'name': '$code 게시판'}
      ];

  /// [kept]를 계정의 목록으로 두는 서버. 메뉴를 모르는 앞 버전입니다(javaboard 0.7.76 전).
  Map<String, Object?> server() => {
        'GET /api/v1/me/menu': json({'detail': '없음'}, 404),
        'GET /api/v1/me/boards': (http.Request _) => answer(),
        'PUT /api/v1/me/boards': (http.Request req) {
          kept = [...jsonDecode(req.body) as List];
          return answer();
        },
        for (final code in ['a', 'b', 'c']) ...{
          'PUT /api/v1/me/boards/$code': (http.Request _) {
            kept = [...kept, code];
            return answer();
          },
          'DELETE /api/v1/me/boards/$code': (http.Request _) {
            kept = [...kept]..remove(code);
            return answer();
          },
        },
      };

  setUp(() {
    sent = [];
    kept = [];
    FavoriteBoards.store = MemoryValue();
  });

  Future<Session> signIn([Map<String, Object?> answers = const {}]) async {
    final session = await sessionWith({...server(), ...answers}, sent: sent);
    await session.favorites.loaded;
    return session;
  }

  List<String> codes(Session session) =>
      [for (final board in session.favorites.boards) board.code];

  test('로그인하기 전에 이 기기에서 고른 것은 계정의 것 뒤에 옮기고, 기기에서는 지운다', () async {
    kept = ['a'];
    final store = MemoryValue(
        '[{"code":"a","name":"a 게시판"},{"code":"b","name":"b 게시판"}]');
    FavoriteBoards.store = store;
    final session = await sessionWith(server(), sent: sent, login: false);
    await session.favorites.loaded;
    expect(codes(session), ['a', 'b']);
    expect(sent, isEmpty);

    await session.login('me', 'pw');
    await session.favorites.loaded;
    expect(codes(session), ['a', 'b']);
    expect(sent, ['PUT /api/v1/me/boards/b ']);
    expect(store.value, '');
  });

  test('로그아웃하면 회원의 내 게시판이 남지 않는다', () async {
    kept = ['a'];
    final session = await signIn();
    expect(codes(session), ['a']);
    await session.logout();
    await session.favorites.loaded;
    expect(codes(session), isEmpty);
  });

  test('서버가 받지 않으면 되돌리고 까닭을 알려 준다', () async {
    kept = ['a'];
    final session = await signIn({
      'PUT /api/v1/me/boards/b': json({'detail': '볼 권한이 없습니다.'}, 403),
    });
    final change = session.favorites.toggle(const BoardItem('b', 'b 게시판'));
    expect(codes(session), ['a', 'b'], reason: '누르면 바로 보임');
    expect(await change, contains('볼 권한이 없습니다.'));
    expect(codes(session), ['a']);
  });

  test('목록을 받는 사이에 누른 별은 늦게 온 옛 목록에 지워지지 않는다', () async {
    final old = Completer<Object>();
    final session = await sessionWith(
        {...server(), 'GET /api/v1/me/boards': (_) => old.future});
    final boards = session.favorites;
    final press = boards.toggle(const BoardItem('a', 'a 게시판'));
    old.complete(const []);
    await boards.loaded;
    await press;
    expect(codes(session), ['a']);
  });

  test('이 기기에서 고른 게시판을 회원이 볼 수 없으면 그것만 빼고 옮긴다', () async {
    FavoriteBoards.store = MemoryValue(
        '[{"code":"b","name":"b 게시판"},{"code":"c","name":"c 게시판"}]');
    final session = await signIn({
      'PUT /api/v1/me/boards/b': json({'detail': '볼 권한이 없습니다.'}, 403),
    });
    expect(codes(session), ['c']);
    expect(session.favorites.error, isNull);
  });

  test('별을 잇달아 눌러도 모두 누른 차례대로 남는다', () async {
    final session = await signIn();
    await Future.wait([
      for (final code in ['c', 'a', 'b'])
        session.favorites.toggle(BoardItem(code, '$code 게시판'))
    ]);
    expect(codes(session), ['c', 'a', 'b']);
    expect(kept, ['c', 'a', 'b']);
  });

  testWidgets('마이페이지의 내 게시판: 끌어서 순서를 바꾸고 ×로 뺀다', (tester) async {
    kept = ['a', 'b', 'c'];
    final session = await signIn();
    await tester
        .pumpWidget(MaterialApp(home: MyBoardsScreen(session: session)));
    await tester.pumpAndSettle();
    final drag = await tester
        .startGesture(tester.getCenter(find.byIcon(Icons.drag_handle).first));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 4; i++) {
      await drag.moveBy(const Offset(0, 25));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(kept.first, 'b');
    expect(kept, hasLength(3));

    await tester.tap(find.byTooltip('b 게시판 빼기'));
    await tester.pumpAndSettle();
    expect(kept, isNot(contains('b')));
    expect(find.text('b 게시판'), findsNothing);
    for (final code in ['a', 'c']) {
      await tester.tap(find.byTooltip('$code 게시판 빼기'));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('☆을 누르면'), findsOneWidget);
  });

  group('메뉴를 아는 서버', () {
    late List<String> on;
    const all = {
      'attendance': '출석체크',
      'next': '모르는 것',
      '1': 'a 게시판',
      '2': 'b 게시판'
    };
    const codes = {'1': 'a', '2': 'b'};

    Map<String, Object?> item(String key) =>
        {'key': key, 'name': all[key], 'board': codes[key]};

    Object menu() => {
          'most': 3,
          'picked': [for (final key in on) item(key)],
          'groups': [
            {
              'name': '바로가기',
              'items': [item('attendance'), item('next')]
            },
            {
              'name': '이야기',
              'items': [item('1'), item('2')]
            },
          ]
        };

    Future<Session> open(WidgetTester tester) async {
      final session = await signIn({
        'GET /api/v1/me/menu': (http.Request _) => menu(),
        'PUT /api/v1/me/menu': (http.Request req) {
          on = [...jsonDecode(req.body) as List];
          return menu();
        },
        for (final key in all.keys) ...{
          'PUT /api/v1/me/menu/$key': (http.Request _) {
            on = [...on, key];
            return menu();
          },
          'DELETE /api/v1/me/menu/$key': (http.Request _) {
            on = [...on]..remove(key);
            return menu();
          },
        },
      });
      await tester
          .pumpWidget(MaterialApp(home: MyBoardsScreen(session: session)));
      await tester.pumpAndSettle();
      return session;
    }

    testWidgets('메뉴의 모든 것을 켜고 끄고, 별도 같은 목록을 바꾼다', (tester) async {
      on = [];
      final session = await open(tester);
      expect(find.textContaining('아래에서 켜거나'), findsOneWidget);
      expect(find.text('모르는 것'), findsNothing, reason: '이 앱에 화면이 없음');
      await tester.tap(find.text('출석체크'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch).at(1));
      await tester.pumpAndSettle();
      expect(on, ['attendance', '1']);
      expect(find.byTooltip('출석체크 빼기'), findsOneWidget);
      expect([
        for (final s in tester.widgetList<Switch>(find.byType(Switch))) s.value
      ], [
        true,
        true,
        false
      ]);

      expect(await session.favorites.toggle(const BoardItem('b', 'b 게시판')),
          isNull);
      expect(on, ['attendance', '1', '2']);
      expect(
          await session.favorites
              .arrange(session.favorites.picks.reversed.toList()),
          isNull);
      expect(on, ['2', '1', 'attendance']);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('a 게시판 빼기'));
      await tester.pumpAndSettle();
      expect(on, ['2', 'attendance']);
    });

    testWidgets('바로가기도 첫 화면의 한 탭이고, 제목 줄 없이 열린다', (tester) async {
      on = ['attendance', 'next'];
      final session = await open(tester);
      await tester.pumpWidget(JavaboardApp(session: session));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, '모르는 것'), findsNothing);
      await tester.tap(find.widgetWithText(Tab, '출석체크'));
      await tester.pumpAndSettle();
      expect(find.byType(AttendanceScreen), findsOneWidget);
      final bar = find.descendant(
          of: find.byType(AttendanceScreen), matching: find.byType(AppBar));
      expect(tester.getSize(bar).height, 0);
    });

    testWidgets('더 넣을 수 없으면 까닭을 알려 준다', (tester) async {
      on = ['1', '2', 'next'];
      final session = await open(tester);
      expect(find.byTooltip('모르는 것 빼기'), findsNothing);
      expect(
          await session.favorites
              .turn(const MenuPick('출석체크', key: 'attendance')),
          '내 게시판은 3개까지 넣을 수 있습니다.');
    });

    testWidgets('이름을 누르면 그 게시판이 열린다', (tester) async {
      on = ['1'];
      await open(tester);
      await tester.tap(find.text('a 게시판').first);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ArticleListScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
