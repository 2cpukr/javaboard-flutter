import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/hidden_notices.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/slashed_icon.dart';

import '../support/fake_server.dart';

/// 글 목록에서 검색을 열면 나오는 "공지 숨기기" 아이콘.
void main() {
  final toggle = find.byTooltip('공지 숨기기');

  /// 공지가 [site](전체 공지)와 [notices](이 게시판 공지)인 글 목록.
  Map<String, Object?> list(
          {List<int> site = const [], List<int> notices = const []}) =>
      {
        'globalNotices': [
          for (final id in site)
            {
              'boardCode': 'news',
              'article': {'id': id, 'title': '공지 $id'}
            }
        ],
        'notices': [
          for (final id in notices) {'id': id, 'title': '공지 $id'}
        ],
        'rows': [
          {'id': 1, 'title': '글 1'}
        ],
        'page': 1,
        'totalPages': 1,
      };

  /// 글 목록을 열고, 아이콘이 있는 검색 줄까지 엽니다.
  Future<void> openWith(WidgetTester tester, Session session) async {
    await show(
        tester,
        ArticleListScreen(
            key: UniqueKey(),
            session: session,
            board: const BoardItem('free', '자유게시판')));
    expect(toggle, findsNothing);
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Map<String, Object?> list) async =>
      openWith(tester,
          await sessionWith({'GET /api/v1/boards/free/articles': list}));

  /// 켜져 있는지(확성기에 빗금).
  bool hiding(WidgetTester tester) {
    final on = tester
        .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.campaign_outlined))
        .isSelected!;
    expect(find.byType(SlashedIcon), on ? findsOneWidget : findsNothing);
    return on;
  }

  /// 보이는 공지의 번호.
  List<int> notices() => [
        for (var id = 900; id < 910; id++)
          if (find.text('공지 $id').evaluate().isNotEmpty) id
      ];

  setUp(() => HiddenNotices.store = MemoryValue());

  testWidgets('누르면 이 목록의 공지가 모두 사라지고, 다시 누르면 보인다', (tester) async {
    phone(tester);
    await open(tester, list(site: [901], notices: [902, 903]));
    expect(hiding(tester), isFalse);
    expect(notices(), [901, 902, 903]);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notices(), isEmpty);
    expect(hiding(tester), isTrue);
    expect(find.text('글 1'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notices(), [901, 902, 903]);
    expect(hiding(tester), isFalse);
  });

  testWidgets('숨긴 공지는 앱을 다시 켜도 다른 게시판에서도 안 보이고, 새 공지는 보인다', (tester) async {
    phone(tester);
    await open(tester, list(site: [901], notices: [902]));
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    // 다시 켠 앱(새 세션)에서 전체 공지 901은 그대로, 903은 처음 보는 공지입니다.
    await open(tester, list(site: [901], notices: [903]));
    expect(notices(), [903]);
    expect(hiding(tester), isFalse);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notices(), isEmpty);
    await open(tester, list(site: [901], notices: [902, 903]));
    expect(notices(), isEmpty);
    expect(hiding(tester), isTrue);
  });

  testWidgets('공지뿐인 게시판에서 숨기면 글이 없다고 알리고, 아이콘은 남는다', (tester) async {
    phone(tester);
    await open(tester, {
      ...list(notices: [901]),
      'rows': const <Object>[]
    });
    expect(find.text('글이 없습니다.'), findsNothing);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('글이 없습니다.'), findsOneWidget);
    expect(toggle, findsOneWidget);
  });

  testWidgets('공지가 없는 목록(검색 결과)에는 아이콘이 없고, 다시 받는 동안에는 그대로 있다', (tester) async {
    phone(tester);
    final server = FakeServer();
    await openWith(tester, await server.session());
    expect(toggle, findsOneWidget);
    final answer = Completer<void>();
    server.wait = (_) => answer.future;
    await tester.enterText(find.byType(TextField), '메모리');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(toggle, findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.text('찾은 글 메모리'), findsOneWidget);
    expect(toggle, findsNothing);
  });

  testWidgets('갤러리 게시판에서도 공지만 사라지고 사진 카드는 남는다', (tester) async {
    phone(tester);
    await open(tester, {
      ...list(notices: [901]),
      'pictures': {'1': '/api/v1/boards/free/1/files/5/image'},
    });
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(notices(), isEmpty);
    expect(find.text('글 1'), findsOneWidget);
  });
}
