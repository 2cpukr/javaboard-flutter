import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/editor/link_note.dart';

import '../support/fake_server.dart';

/// 글을 쓸 때 AI 요약이 붙을 링크를 넣으면 요약이 언제 나오는지 한 번 알립니다.
void main() {
  LinkNote note(void Function() told, {String start = ''}) => LinkNote(
      noSummarySites: const ['x.com', 'youtube.com', 'instagram.com'],
      server: 'https://2cpu.example.com/',
      start: start,
      tell: () {
        told();
        return true;
      });

  testWidgets('한 줄에 홀로 있는 새 링크에만, 한 번 알린다', (tester) async {
    var told = 0;
    final links = note(() => told++, start: 'https://a.kr/old');
    for (final text in [
      '보세요 https://a.kr/1',
      'https://a.kr/old',
      'https://x.com/hong/status/20',
      'https://m.youtube.com/watch?v=1',
      'https://www.instagram.com/reel/C9xAbCdEf12/',
      'https://2cpu.example.com/boards/free/1',
      'https://',
    ]) {
      links.look(text);
      await tester.pump(const Duration(seconds: 1));
      expect(told, 0, reason: text);
    }
    links.look('글\nhttps://a.kr/1');
    await tester.pump(const Duration(milliseconds: 300));
    expect(told, 0, reason: '아직 치는 중');
    links.look('글\nhttps://a.kr/12');
    await tester.pump(const Duration(milliseconds: 700));
    expect(told, 1);
    links.look('https://b.kr/2');
    await tester.pump(const Duration(seconds: 1));
    expect(told, 1);
  });

  testWidgets('글쓰기 화면: 요약이 붙는 게시판에서만 알린다', (tester) async {
    phone(tester);
    Future<void> write(BoardInfo board) async {
      await show(
          tester,
          ArticleWriteScreen(
              key: ValueKey(board.noSummarySites),
              session: await sessionWith({}),
              boardCode: 'free',
              board: board));
      await tester.enterText(
          find.byType(EditableText).last, '이 기사 보셨나요?\nhttps://a.kr/1');
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    await write(BoardInfo.from(const {'postForm': true}));
    expect(find.text(LinkNote.text), findsNothing);
    await write(
        BoardInfo.from(const {'postForm': true, 'noSummarySites': <String>[]}));
    expect(find.text(LinkNote.text), findsOneWidget);
  });
}
