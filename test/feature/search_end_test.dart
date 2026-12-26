import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/search_screen.dart';
import 'package:javaboard_app/widgets/search_row.dart';

/// 검색 결과의 끝: 서버가 센 데까지 다 보면 이어서 찾고, 사이트가 정한 최대 수에서 멈추면 알립니다.
///
/// 두 쪽까지 센 뒤 이어서 물으면 [last]쪽까지 주는 서버. [stoppedAt]은 마지막 쪽에서 멈춘 수이고,
/// 이보다 뒤를 물으면 마지막 쪽을 다시 줍니다.
Session _session(List<int> asked, {required int last, int stoppedAt = 0}) =>
    Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          Object body = const {};
          final page = int.tryParse(req.url.queryParameters['page'] ?? '');
          if (page != null) {
            asked.add(page);
            final given = page.clamp(1, last);
            final rows = [
              for (var i = 1; i <= 20; i++)
                {
                  'id': given * 100 + i,
                  'title': req.url.path.endsWith('/search')
                      ? [
                          {'text': '글 $given-$i', 'match': false}
                        ]
                      : '글 $given-$i',
                  'author': '글쓴이',
                  'boardCode': 'free',
                }
            ];
            body = {
              'rows': rows,
              'results': rows,
              'total': given < 3 ? 40 : last * 20,
              'capped': given < 3 || stoppedAt > 0,
              'stoppedAt': given < 3 ? 0 : stoppedAt,
              'page': given,
              'totalPages': given < 3 ? 2 : last,
            };
          }
          return http.Response.bytes(utf8.encode(jsonEncode(body)), 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        })));

Future<void> _toTheEnd(WidgetTester tester, Finder list) async {
  for (var i = 0; i < 12; i++) {
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
  }
}

void main() {
  final screens = <String, Future<Finder> Function(WidgetTester, Session)>{
    '통합 검색': (tester, session) async {
      await tester.pumpWidget(
          MaterialApp(home: SearchScreen(session: session, query: '메모리')));
      await tester.pumpAndSettle();
      return find.byType(ListView);
    },
    '게시판 검색': (tester, session) async {
      await tester.pumpWidget(MaterialApp(
          home: ArticleListScreen(
              session: session, board: const BoardItem('free', '자유'))));
      await tester.pumpAndSettle();
      return find.byType(ListView);
    },
  };
  for (final MapEntry(key: name, value: open) in screens.entries) {
    testWidgets('$name: 센 데까지 다 보면 이어서 찾고, 최대 수에서 멈추면 안내한다', (tester) async {
      final asked = <int>[];
      final list =
          await open(tester, _session(asked, last: 4, stoppedAt: 2500));
      expect(find.byType(SearchStopped), findsNothing);
      await _toTheEnd(tester, list);
      expect(asked, [1, 2, 3, 4]);
      expect(find.text('검색은 2,500개까지만 볼 수 있습니다.'), findsOneWidget);
      expect(find.textContaining('관리자에게 문의해 주세요'), findsOneWidget);
    });

    testWidgets('$name: 다 찾았으면 안내 없이 끝난다', (tester) async {
      final asked = <int>[];
      await _toTheEnd(tester, await open(tester, _session(asked, last: 3)));
      expect(asked, [1, 2, 3]);
      expect(find.text('글 3-20', findRichText: true), findsOneWidget);
      expect(find.byType(SearchStopped), findsNothing);
    });

    testWidgets('$name: 더 있다면서 같은 쪽을 다시 주면 되풀이하지 않는다', (tester) async {
      final asked = <int>[];
      await _toTheEnd(tester, await open(tester, _session(asked, last: 2)));
      expect(asked, [1, 2, 3]);
    });
  }
}
