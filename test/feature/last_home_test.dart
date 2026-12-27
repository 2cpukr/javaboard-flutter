import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/api/kept_files.dart';
import 'package:javaboard_app/home/home_shell.dart';

import '../support/fake_server.dart';
import '../support/one_phone.dart';

/// 앱을 다시 켜면 지난번 첫 화면을 먼저 보이고, 새 답이 오면 바꿉니다.
void main() {
  /// 묻는 대로 [until]이 끝난 뒤에 답하는 서버.
  FakeServer late(Future<void> until, {String title = '새 글'}) =>
      FakeServer(title: title)..wait = (_) => until;

  testWidgets('새 답을 기다리는 동안 지난번 글과 바로가기를 보이고, 답이 오면 그 자리에서 바꾼다',
      (tester) async {
    final phone = OnePhone(tester);
    await phone.logIn();
    await phone.open(FakeServer(title: '지난 글'));
    await phone.close();

    final answer = Completer<void>();
    await phone.open(late(answer.future), settle: false);
    expect(find.bySemanticsLabel('불러오는 중'), findsNothing);
    expect(find.text('지난 글 1'), findsOneWidget);
    expect(find.byTooltip('출석체크'), findsOneWidget);
    expect(find.byTooltip('스크랩'), findsOneWidget);
    final before = tester.getTopLeft(find.text('지난 글 1'));

    answer.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('지난 글'), findsNothing);
    expect(tester.getTopLeft(find.text('새 글 1')), before);
    expect(find.byTooltip('글쓰기'), findsOneWidget);
  });

  testWidgets('지난번 글은 그사이 지워졌을 수 있어, 새로 온 글보다 오래된 것도 남기지 않는다', (tester) async {
    final phone = OnePhone(tester);
    Object home(List<int> ids) => {
          'popular': const [],
          'newest': const [],
          'recent': [
            for (final id in ids)
              {
                'boardCode': 'free',
                'boardName': '자유게시판',
                'article': {'id': id, 'title': '글 $id', 'author': '나'}
              }
          ],
        };
    await phone.open(FakeServer(), home: home([5, 4, 3, 2, 1]));
    expect(find.text('글 2'), findsOneWidget);
    await phone.close();

    // 2가 지워지고 6, 7이 올라왔습니다.
    await phone.open(FakeServer(), home: home([7, 6, 5, 4, 3]));
    for (final id in [7, 6, 5, 4, 3]) {
      expect(find.text('글 $id'), findsOneWidget);
    }
    expect(find.text('글 2'), findsNothing);
    expect(find.text('글 1'), findsNothing);
  });

  testWidgets('서버에 닿지 못하면 지난번 글을 두고 알리며, 앱으로 돌아오면 다시 받는다', (tester) async {
    final phone = OnePhone(tester);
    await phone.logIn();
    await phone.open(FakeServer(title: '지난 글'));
    await phone.close();

    var offline = true;
    await phone.open(FakeServer(title: '새 글'), answer: (_) {
      if (offline) throw http.ClientException('no network');
      return null;
    });
    expect(find.text('지난 글 1'), findsOneWidget);
    expect(find.text('새 글을 받지 못해 지난번 글을 보여 드립니다.'), findsOneWidget);
    expect(find.byTooltip('스크랩'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    offline = false;
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('새 글 1'), findsOneWidget);
  });

  testWidgets('지난번에 점검 중이었어도 이번 답이 오기 전에는 막지 않는다', (tester) async {
    final phone = OnePhone(tester);
    await phone.open(FakeServer());
    await phone.open(FakeServer(), app: {'maintenance': true});
    expect(find.byType(HomeShell), findsNothing);
    await phone.close();

    final answer = Completer<void>();
    await phone.open(late(answer.future), settle: false);
    expect(find.byType(HomeShell), findsOneWidget);
    answer.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('저장한 것을 읽지 못해도 앱은 켜진다', (tester) async {
    final phone = OnePhone(tester);
    phone.kept['login'] = _Broken();
    phone.kept['site'] = _Broken();
    await phone.open(FakeServer());
    expect(find.text('글 제목 1'), findsOneWidget);
  });

  testWidgets('기기에서 읽는 것이 멈춰도 새 글은 보인다', (tester) async {
    final phone = OnePhone(tester);
    phone.kept['login'] = _Stuck();
    phone.kept['site'] = _Stuck();
    await phone.open(FakeServer());
    expect(find.text('글 제목 1'), findsOneWidget);
  });
}

class _Broken implements KeptFiles {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('고장');
}

class _Stuck extends MemoryFiles {
  @override
  Future<Uint8List?> read(String name) => Completer<Uint8List?>().future;
}
