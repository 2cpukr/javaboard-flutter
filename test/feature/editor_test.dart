import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/auth/session.dart';
import 'package:javaboard_app/board/article_models.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/board/post_notice.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/editor/editor_pane.dart';
import 'package:javaboard_app/editor/editor_text.dart';
import 'package:javaboard_app/editor/editor_web.dart';
import 'package:javaboard_app/editor/link_note.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/photos.dart';

/// 서버의 편집기 화면 대신: 앱이 부른 것을 적고, 시험이 화면의 말을 합니다.
class _FakeWeb implements EditorWeb {
  _FakeWeb(this.page, this.events);

  final Uri page;
  final EditorWebEvents events;
  final calls = <(String, List<Object?>)>[];

  /// `send`에 답할 본문.
  EditorText? value;
  int reloads = 0;

  /// 답하지 않는 편집기.
  bool silent = false;

  void say(String type, [Map<String, dynamic> more = const {}]) =>
      events.onMessage({'type': type, ...more});

  @override
  Widget get view => const ColoredBox(key: Key('편집기'), color: Colors.white);

  @override
  Future<void> call(String function,
      [List<Object?> arguments = const []]) async {
    calls.add((function, arguments));
    if (function == 'open') say('opened', {'doc': '처음'});
    if (function == 'send' && !silent) {
      say('value', {
        'doc': value?.doc ?? '처음',
        'text': value?.text ?? '',
        'html': '',
      });
    }
  }

  @override
  void reload() => reloads++;
}

const _form = {
  'enabled': true,
  'doc': '{"type":"doc","content":[]}',
  'features': ['bold', 'image'],
  'colors': ['red:빨강'],
  'uploadUrl': '/api/v1/boards/free/images',
  'imageMaxBytes': 1000,
};

/// 기능: 웹과 같은 편집기로 글을 쓰고 고칩니다.
void main() {
  late List<http.BaseRequest> sent;
  late List<String> bodies;
  late _FakeWeb web;
  var editorStatus = 200;
  var nextImage = 8;
  List<int> picture = const [0x89, 0x50, 1, 2];

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  Future<ApiClient> server() async {
    final tokens = MemoryTokenStore();
    await tokens.save({'accessToken': 'secret-token', 'refreshToken': 'r'});
    return ApiClient(
        baseUrl: 'http://test',
        tokens: tokens,
        client: MockClient((request) async {
          sent.add(request);
          bodies.add(utf8.decode(request.bodyBytes, allowMalformed: true));
          final path = request.url.path;
          if (path == '/api/v1/app') return json({'maxContentLength': 20000});
          if (path.endsWith('/editor')) {
            return editorStatus == 200
                ? json(_form)
                : json({'detail': '편집기를 받지 못함'}, editorStatus);
          }
          if (path == '/api/v1/editor/video') {
            return request.url.queryParameters['url']!.contains('good')
                ? json({'id': '7234567890123456789'})
                : json({'detail': '동영상을 찾지 못했습니다.'}, 400);
          }
          if (request.method == 'POST' && path.endsWith('/images')) {
            final id = nextImage++;
            return json({'id': id, 'url': '$path/$id'}, 201);
          }
          if (path.contains('/images/')) {
            return http.Response.bytes(picture, 200);
          }
          return json({'id': 77}, 201);
        }));
  }

  setUp(() {
    sent = [];
    bodies = [];
    editorStatus = 200;
    nextImage = 8;
    picture = const [0x89, 0x50, 1, 2];
  });

  EditorWeb make(Uri page, EditorWebEvents events) =>
      web = _FakeWeb(page, events);

  Future<void> openWrite(WidgetTester tester,
      {ArticleDetail? editing,
      BoardInfo board = const BoardInfo(canWrite: true, editor: true),
      List<UploadFile> photos = const [],
      List<UploadFile> files = const [],
      bool info = false}) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    final session = Session(await server());
    if (info) await session.loadAppInfo();
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () =>
                    Navigator.of(context).push<int>(MaterialPageRoute(
                        builder: (_) => ArticleWriteScreen(
                            session: session,
                            boardCode: 'free',
                            board: board,
                            editing: editing,
                            editorWeb: make,
                            pickPhotos: ({required camera}) async => [
                                  for (final photo in photos)
                                    UploadFile(
                                        camera
                                            ? '찍은 ${photo.name}'
                                            : photo.name,
                                        photo.bytes)
                                ],
                            pickFiles: () async => files))),
                child: const Text('목록')))));
    await tester.tap(find.text('목록'));
    // 편집기는 열릴 때까지 도는 표시가 있어 멈추기를 기다리지 않습니다.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> openEditor(WidgetTester tester,
      {List<UploadFile> photos = const []}) async {
    await openWrite(tester, photos: photos);
    sent.clear();
  }

  final submit = find.widgetWithText(FilledButton, '글쓰기');
  final title = find.byType(TextField);

  testWidgets('편집기에 도구와 문서를 넘기고, 토큰은 넘기지 않는다', (tester) async {
    await openEditor(tester);
    expect(web.page.toString(), 'http://test/app/editor');
    expect(tester.widget<FilledButton>(submit).enabled, isFalse);
    web.say('ready');
    await tester.pumpAndSettle();
    final (name, arguments) = web.calls.single;
    expect(name, 'open');
    expect((arguments.single as Map)['features'], ['bold', 'image']);
    expect(jsonEncode(arguments), isNot(contains('secret-token')));
    expect(tester.widget<FilledButton>(submit).enabled, isTrue);
  });

  testWidgets('사진은 앱이 토큰으로 올리고 받아서 넘긴다', (tester) async {
    await openEditor(tester, photos: [UploadFile('고양이.png', pngPhoto)]);
    web.say('ready');
    await tester.pumpAndSettle();
    web.say('needImage', {'id': 7});
    await tester.pumpAndSettle();
    expect(web.calls.last.$1, 'showImage');
    expect(web.calls.last.$2.first, 7);
    expect('${web.calls.last.$2.last}', startsWith('data:image/png;base64,'));

    // 편집기의 사진 도구는 고르고, 아래 줄의 사진 찍기는 찍습니다.
    for (final (i, name, open) in [
      (0, '고양이.png', () async => web.say('pickImages')),
      (1, '찍은 고양이.png', () => tester.tap(find.byTooltip('사진 찍기'))),
    ]) {
      await open();
      await tester.pumpAndSettle();
      expect(web.calls.last.$1, 'insertImage');
      expect(web.calls.last.$2.take(2), [8 + i, name]);
    }
    expect(
        sent.every((r) => r.headers['Authorization'] == 'Bearer secret-token'),
        isTrue);
  });

  testWidgets('본문 사진을 돌려 새로 올리고, 올렸던 방향은 다시 올리지 않는다', (tester) async {
    picture = jpegPhoto;
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    expect((web.calls.first.$2.single as Map)['turnsImages'], isTrue);
    int uploads() => sent.where((r) => r.method == 'POST').length;

    Future<void> turn(int id, int quarters, int newId) async {
      web.say('turnImage', {'id': id, 'quarters': quarters});
      await tester.pumpAndSettle();
      expect(web.calls.last.$1, 'replaceImage');
      expect(web.calls.last.$2.take(2), [id, newId]);
    }

    await turn(7, 1, 8);
    await turn(8, 1, 9);
    expect(uploads(), 2);
    await turn(9, 3, 8);
    await turn(8, 3, 7);
    expect(uploads(), 2);
  });

  testWidgets('틱톡의 짧은 주소는 서버에 물어 영상 번호를 넘기고, 못 찾으면 알린다', (tester) async {
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    expect((web.calls.single.$2.single as Map)['readsVideos'], isTrue);
    web.say('readVideo', {'address': 'https://vt.tiktok.com/good1/?a=1&b=2'});
    await tester.pumpAndSettle();
    expect(sent.last.url.queryParameters,
        {'url': 'https://vt.tiktok.com/good1/?a=1&b=2'});
    final (name, arguments) = web.calls.last;
    expect((name, arguments.single), ('insertVideo', '7234567890123456789'));

    web.say('readVideo', {'address': 'https://vt.tiktok.com/gone1/'});
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('찾지 못했습니다'), findsOneWidget);
    expect(web.calls.where((call) => call.$1 == 'insertVideo'), hasLength(1));
    await tester.pumpAndSettle();
  });

  testWidgets('돌릴 수 없는 본문 사진은 알린다', (tester) async {
    picture = ascii.encode('GIF89a-------');
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    web.say('turnImage', {'id': 7, 'quarters': 1});
    await tester.pumpAndSettle();
    expect(find.text('JPEG와 PNG 사진만 돌릴 수 있습니다.'), findsOneWidget);
    expect(sent.any((r) => r.method == 'POST'), isFalse);
  });

  testWidgets('줄여도 너무 큰 사진은 올리지 않고 알린다', (tester) async {
    await openEditor(tester,
        photos: [UploadFile('큰.png', List.filled(1001, 0))]);
    web.say('ready');
    await tester.pumpAndSettle();
    // 사진은 시험 시계 밖에서 풀립니다.
    await tester.runAsync(() async {
      web.say('pickImages');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('까지 넣을 수 있습니다.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('편집기가 열리지 않으면 알리고 다시 열 수 있다', (tester) async {
    await openEditor(tester);
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('편집기를 열지 못했습니다.'), findsOneWidget);
    await tester.tap(find.text('다시 열기'));
    await tester.pump();
    expect(web.reloads, 1);
    web.say('ready');
    await tester.pumpAndSettle();
    expect(find.text('편집기를 열지 못했습니다.'), findsNothing);
  });

  testWidgets('편집기가 열리지 않으면 간단히 쓸 수 있다', (tester) async {
    await openEditor(tester);
    await tester.pump(const Duration(seconds: 21));
    await tester.tap(find.text('간단히 쓰기'));
    await tester.pumpAndSettle();
    expect(find.byType(EditorPane), findsNothing);
    await tester.enterText(title.at(1), '내용');
    expect(find.text('내용'), findsWidgets);
  });

  testWidgets('뒤로 가면 쓴 것이 있을 때만 한 번 묻는다', (tester) async {
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    web.value = const EditorText(doc: '고침', text: '고침');
    await back();
    expect(find.text('쓰던 글을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();

    web.value = null;
    await tester.enterText(title, '쓰던 제목');
    await back();
    expect(find.text('쓰던 글을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();
    expect(find.text('쓰던 제목'), findsOneWidget);

    await tester.enterText(title, '');
    await back();
    expect(find.byType(ArticleWriteScreen), findsNothing);
    expect(find.text('목록'), findsOneWidget);
  });

  testWidgets('편집기가 답하지 않으면 알리고, 뒤로 갈 때는 버릴지 묻는다', (tester) async {
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    web.silent = true;
    await tester.tap(submit);
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('본문을 받지 못했습니다. 다시 눌러 주세요.'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('쓰던 글을 버릴까요?'), findsOneWidget);
  });

  const bold =
      '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"굵게","marks":[{"type":"bold"}]}]}]}';

  testWidgets('새 글은 편집기가 바로 열리고, 한 화면에서 제목과 문서를 함께 보낸다', (tester) async {
    await openWrite(tester,
        board: const BoardInfo(
            name: '자유게시판',
            canWrite: true,
            editor: true,
            writeTemplate: '첫 줄\n<둘째>'));
    expect(find.widgetWithText(AppBar, '자유게시판'), findsOneWidget);
    await tester.enterText(title, '제목');
    web.say('ready');
    await tester.pumpAndSettle();
    final doc = jsonDecode((web.calls.first.$2.single as Map)['doc'] as String);
    expect(doc['content'][1]['content'][0]['text'], '<둘째>');

    web.value = const EditorText(doc: bold, text: '굵게\n[이미지]');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final body = jsonDecode(bodies.last) as Map;
    expect(body['title'], '제목');
    expect(body['contentDoc'], bold);
    expect(body['content'], '굵게\n[이미지]');
    expect(find.byType(ArticleWriteScreen), findsNothing);
  });

  testWidgets('편집기가 홀로 있는 링크를 알려 주면 요약이 언제 나오는지 알린다', (tester) async {
    await openWrite(tester,
        board: const BoardInfo(
            canWrite: true, editor: true, noSummarySites: ['x.com']));
    web.say('ready');
    await tester.pumpAndSettle();
    web.say('length', {
      'length': 24,
      'links': ['https://x.com/hong/status/1']
    });
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(LinkNote.text), findsNothing);
    web.say('length', {
      'length': 40,
      'links': ['https://a.kr/1']
    });
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(LinkNote.text), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('빈 글은 보내지 않고, 쓰던 편집기는 그대로 있다', (tester) async {
    await openEditor(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(find.text('제목과 내용을 입력해 주세요.'), findsOneWidget);
    expect(sent, isEmpty);
    expect(find.byKey(const Key('편집기')), findsOneWidget);
    expect(web.calls.where((call) => call.$1 == 'open'), hasLength(1));
  });

  testWidgets('아래 줄: 편집기가 알려 준 글자 수, 붙인 파일 수와 한도, 비밀글', (tester) async {
    await openWrite(tester,
        board: const BoardInfo(
            canWrite: true, editor: true, secretChoice: true, maxFiles: 2),
        files: [
          for (final name in ['가.txt', '나.txt', '다.txt'])
            UploadFile(name, const [65])
        ],
        info: true);
    web.say('ready');
    await tester.pumpAndSettle();
    // 옛 서버의 편집기는 글자 수를 알려 주지 않습니다.
    expect(find.textContaining('/ 20,000'), findsNothing);
    web.say('length', {'length': 1234});
    await tester.pumpAndSettle();
    expect(find.text('1,234 / 20,000'), findsOneWidget);

    expect(find.text('0/2'), findsOneWidget);
    await tester.tap(find.byTooltip('파일'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('파일은 2개까지 붙일 수 있습니다.'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('나.txt'), findsOneWidget);
    expect(find.text('다.txt'), findsNothing);
    // 알림은 아래 줄을 잠깐 덮습니다.
    for (var i = 0; i < 2; i++) {
      await tester.pumpAndSettle(const Duration(seconds: 5));
    }

    await tester.tap(find.text('비밀글'));
    await tester.pump();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('첨부를 쓰지 않는 게시판에는 파일 버튼이 없다', (tester) async {
    await openWrite(tester,
        board: const BoardInfo(canWrite: true, editor: true, maxFiles: 0));
    expect(find.byTooltip('파일'), findsNothing);
    expect(find.byTooltip('사진 찍기'), findsOneWidget);
    expect(find.text('0/0'), findsNothing);
  });

  testWidgets('작은 폰: 본문을 쓰는 동안 안내문과 스킨 칸을 접고, 제목을 누르면 다시 보인다', (tester) async {
    await openWrite(tester,
        board: BoardInfo(
            canWrite: true,
            editor: true,
            fields: [
              for (var i = 1; i <= 5; i++)
                {'name': 'f$i', 'label': '칸 $i', 'kind': 'TEXT'}
            ],
            notice: PostNotice(
                [for (var i = 1; i <= 40; i++) TextPart('$i번째 줄\n', null)])));
    web.say('ready');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    await tester.pumpAndSettle();
    final editor = find.byKey(const Key('편집기'));
    double room() => tester.getSize(editor).height;
    expect(tester.getTopLeft(find.byType(PostNoticeBand)),
        tester.getBottomLeft(find.byType(AppBar)));
    expect(title.at(0).hitTestable(), findsOneWidget);
    await tester.ensureVisible(find.text('칸 5'));
    expect(title.at(5).hitTestable(), findsOneWidget);
    expect(room(), greaterThanOrEqualTo(150));

    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pumpAndSettle();
    expect(find.byType(PostNoticeBand), findsNothing);
    expect(find.text('칸 1'), findsNothing);
    expect(title.at(0).hitTestable(), findsOneWidget);
    expect(room(), greaterThanOrEqualTo(190));

    await tester.tap(title.at(0));
    await tester.pumpAndSettle();
    expect(find.text('칸 1'), findsOneWidget);
    expect(room(), greaterThanOrEqualTo(150));
    expect(web.calls.where((call) => call.$1 == 'open'), hasLength(1),
        reason: '편집기는 다시 열리지 않음');
    expect(tester.takeException(), isNull);
  });

  testWidgets('간단히로 바꾸면 쓰던 글자가 그대로이고, 편집기로 다시 바꿀 수 있다', (tester) async {
    await openWrite(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    Future<void> choose(String mode) async {
      await tester.tap(find.byTooltip('글쓰기 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(mode));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    web.value = EditorText.plain('쓰던 글');
    await choose('간단히 쓰기');
    expect(find.byType(EditorPane), findsNothing);
    expect(tester.widget<TextField>(title.at(1)).controller!.text, '쓰던 글');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('쓰던 글을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();

    await choose('편집기로 쓰기');
    web.say('ready');
    await tester.pumpAndSettle();
    expect((web.calls.first.$2.single as Map)['doc'], contains('쓰던 글'));

    web.value = const EditorText(doc: bold, text: '굵게');
    await choose('간단히 쓰기');
    expect(find.textContaining('글자만 남고'), findsOneWidget);
    await tester.tap(find.text('글자만 남기기'));
    await tester.pumpAndSettle();
    await tester.enterText(title.at(0), '제목');
    await tester.tap(submit);
    await tester.pumpAndSettle();
    final body = jsonDecode(bodies.last) as Map;
    expect(body['content'], '굵게');
    expect(body.containsKey('contentDoc'), isFalse);
  });

  testWidgets('편집기를 받지 못하면 이유를 알리고 간단히 쓴다', (tester) async {
    editorStatus = 500;
    await openWrite(tester);
    expect(find.byType(EditorPane), findsNothing);
    expect(find.text('편집기를 받지 못함'), findsOneWidget);
    await tester.enterText(title.at(1), '내용');
    expect(find.text('내용'), findsWidgets);
  });

  testWidgets('편집기로 쓴 글은 바로 편집기로 고친다', (tester) async {
    final article = ArticleDetail.from({
      'article': {
        'id': 9,
        'title': '사진 글',
        'contentHtml': '<p>본문</p>',
        'mine': true,
      },
    });
    await openWrite(tester, editing: article);
    expect(sent.single.url.query, 'article=9');
    expect(find.widgetWithText(AppBar, '글 수정'), findsOneWidget);
    expect(find.textContaining('글자만 남고'), findsNothing);
    web.say('ready');
    await tester.pumpAndSettle();
    expect((web.calls.single.$2.single as Map)['doc'], _form['doc']);
    web.value = const EditorText(doc: bold, text: '굵게');
    await tester.tap(find.widgetWithText(FilledButton, '수정'));
    await tester.pumpAndSettle();
    expect(sent.last.method, 'PUT');
    expect((jsonDecode(bodies.last) as Map)['contentDoc'], bold);
  });

  test('서식이 있으면 글자만 남기기 전에 묻고, 사진 자리는 글자로 남기지 않는다', () {
    expect(EditorText.plain('가\n\n나').plain, isTrue);
    const rich = EditorText(
        doc: '{"type":"doc","content":[{"type":"image","attrs":{"id":1}}]}',
        text: '가\n[이미지]\n나\n[이미지] 상자 앞면');
    expect(rich.plain, isFalse);
    expect(rich.lettersOnly, '가\n나\n상자 앞면');
  });

  testWidgets('일반 텍스트 게시판에는 편집기가 없다', (tester) async {
    await openWrite(tester, board: const BoardInfo(canWrite: true));
    expect(find.byType(EditorPane), findsNothing);
    expect(find.byTooltip('글쓰기 메뉴'), findsNothing);
  });
}
