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
import 'package:javaboard_app/editor/editor_screen.dart';
import 'package:javaboard_app/editor/editor_web.dart';
import 'package:javaboard_app/widgets/form_parts.dart';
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

  void say(String type, [Map<String, dynamic> more = const {}]) =>
      events.onMessage({'type': type, ...more});

  @override
  Widget get view => const ColoredBox(key: Key('편집기'), color: Colors.white);

  @override
  Future<void> call(String function,
      [List<Object?> arguments = const []]) async {
    calls.add((function, arguments));
    if (function == 'open') say('opened', {'doc': '처음'});
    if (function == 'send') {
      say('value', {
        'doc': value?.doc ?? '처음',
        'text': value?.text ?? '',
        'html': value?.html ?? '',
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

  Future<EditorText? Function()> openEditor(WidgetTester tester, ApiClient api,
      {List<UploadFile> photos = const []}) async {
    EditorText? result;
    final title = TextEditingController();
    addTearDown(title.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async => result = await Navigator.of(context)
                    .push(MaterialPageRoute(
                        builder: (_) => EditorScreen(
                            api: api,
                            form: _form,
                            doc: '{"type":"doc"}',
                            heading: '글쓰기',
                            title: title,
                            web: make,
                            pick: ({required camera}) async => photos))),
                child: const Text('열기')))));
    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    return () => result;
  }

  testWidgets('편집기에 도구와 문서를 넘기고, 완료하면 본문을 받는다', (tester) async {
    final result = await openEditor(tester, await server());
    expect(web.page.toString(), 'http://test/app/editor');
    web.say('ready');
    await tester.pumpAndSettle();
    final (name, arguments) = web.calls.single;
    expect(name, 'open');
    expect((arguments.single as Map)['features'], ['bold', 'image']);
    expect(jsonEncode(arguments), isNot(contains('secret-token')));

    web.value =
        const EditorText(doc: '새 문서', text: '굵은 글', html: '<p>굵은 글</p>');
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(result()?.doc, '새 문서');
  });

  testWidgets('사진은 앱이 토큰으로 올리고 받아서 넘긴다', (tester) async {
    await openEditor(tester, await server(),
        photos: [UploadFile('고양이.png', pngPhoto)]);
    web.say('ready');
    await tester.pumpAndSettle();
    web.say('needImage', {'id': 7});
    await tester.pumpAndSettle();
    expect(web.calls.last.$1, 'showImage');
    expect(web.calls.last.$2.first, 7);
    expect('${web.calls.last.$2.last}', startsWith('data:image/png;base64,'));

    // 편집기의 사진 도구와 머리줄의 사진 버튼은 같은 일을 합니다.
    for (final (i, open) in [
      () async => web.say('pickImages'),
      () => tester.tap(find.byTooltip('사진 넣기')),
    ].indexed) {
      await open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('사진 고르기'));
      await tester.pumpAndSettle();
      expect(web.calls.last.$1, 'insertImage');
      expect(web.calls.last.$2.take(2), [8 + i, '고양이.png']);
    }
    expect(
        sent.every((r) => r.headers['Authorization'] == 'Bearer secret-token'),
        isTrue);
  });

  testWidgets('본문 사진을 돌려 새로 올리고, 올렸던 방향은 다시 올리지 않는다', (tester) async {
    picture = jpegPhoto;
    await openEditor(tester, await server());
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
    await openEditor(tester, await server());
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
    await openEditor(tester, await server());
    web.say('ready');
    await tester.pumpAndSettle();
    web.say('turnImage', {'id': 7, 'quarters': 1});
    await tester.pumpAndSettle();
    expect(find.text('JPEG와 PNG 사진만 돌릴 수 있습니다.'), findsOneWidget);
    expect(sent.any((r) => r.method == 'POST'), isFalse);
  });

  testWidgets('줄여도 너무 큰 사진은 올리지 않고 알린다', (tester) async {
    await openEditor(tester, await server(),
        photos: [UploadFile('큰.png', List.filled(1001, 0))]);
    web.say('ready');
    web.say('pickImages');
    await tester.pumpAndSettle();
    // 사진은 시험 시계 밖에서 풀립니다.
    await tester.runAsync(() async {
      await tester.tap(find.text('사진 고르기'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('까지 넣을 수 있습니다.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('편집기가 열리지 않으면 알리고 다시 열 수 있다', (tester) async {
    await openEditor(tester, await server());
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('편집기를 열지 못했습니다.'), findsOneWidget);
    await tester.tap(find.text('다시 열기'));
    await tester.pump();
    expect(web.reloads, 1);
    web.say('ready');
    await tester.pumpAndSettle();
    expect(find.text('편집기를 열지 못했습니다.'), findsNothing);
  });

  testWidgets('뒤로 가면 고친 것이 있을 때만 묻는다', (tester) async {
    await openEditor(tester, await server());
    web.say('ready');
    await tester.pumpAndSettle();
    web.value = const EditorText(doc: '고침', text: '고침', html: '');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('이 화면에서 고친 내용을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();
    web.value = null;
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsNothing);
  });

  Future<void> openWrite(WidgetTester tester,
      {ArticleDetail? editing,
      bool editor = true,
      String template = '',
      PostNotice? notice}) async {
    tester.view.physicalSize = const Size(1200, 3000);
    addTearDown(tester.view.reset);
    final api = await server();
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: Session(api),
            boardCode: 'free',
            board: BoardInfo(
                canWrite: true,
                editor: editor,
                writeTemplate: template,
                notice: notice),
            editing: editing,
            editorWeb: make)));
    // 편집기 화면은 열릴 때까지 도는 표시가 있어 멈추기를 기다리지 않습니다.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  const bold =
      '{"type":"doc","content":[{"type":"paragraph","content":[{"type":"text","text":"굵게","marks":[{"type":"bold"}]}]}]}';

  testWidgets('새 글은 편집기가 바로 열리고, 거기서 쓴 제목과 문서를 함께 보낸다', (tester) async {
    await openWrite(tester, template: '첫 줄\n<둘째>');
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.text('글쓰기'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '제목');
    web.say('ready');
    await tester.pumpAndSettle();
    final doc = jsonDecode((web.calls.first.$2.single as Map)['doc'] as String);
    expect(doc['content'][1]['content'][0]['text'], '<둘째>');

    web.value = const EditorText(
        doc: bold, text: '굵게\n[이미지]', html: '<p><strong>굵게</strong></p>');
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(find.text('본문 고치기'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    final body = jsonDecode(bodies.last) as Map;
    expect(body['title'], '제목');
    expect(body['contentDoc'], bold);
    expect(body['content'], '굵게\n[이미지]');
  });

  testWidgets('게시판 안내문은 제목 위에 보이고, 길어도 작은 폰에서 자판 위에 쓸 자리가 남는다', (tester) async {
    await openWrite(tester,
        notice: PostNotice(
            [for (var i = 1; i <= 40; i++) TextPart('$i번째 줄\n', null)]));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    tester.view.viewInsets = const FakeViewPadding(bottom: 270);
    await tester.pump();
    expect(find.byType(EditorScreen), findsOneWidget);
    final band = tester.getRect(find.byType(PostNoticeBand));
    expect(band.topLeft, tester.getBottomLeft(find.byType(AppBar)));
    expect(band.bottom,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(TitleField)).dy));
    expect(tester.getSize(find.byKey(const Key('편집기'))).height,
        greaterThanOrEqualTo(150));
  });

  for (final (what, title, listed) in [
    ('아무것도 안 썼으면 목록으로 바로 돌아간다', '', true),
    ('제목을 썼으면 글쓰기 화면에 남는다', '쓰던 제목', false),
  ]) {
    testWidgets('편집기에서 뒤로 가면: $what', (tester) async {
      tester.view.physicalSize = const Size(1200, 3000);
      addTearDown(tester.view.reset);
      final api = await server();
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ArticleWriteScreen(
                          session: Session(api),
                          boardCode: 'free',
                          board: const BoardInfo(canWrite: true, editor: true),
                          editorWeb: make))),
                  child: const Text('목록')))));
      await tester.tap(find.text('목록'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      web.say('ready');
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField), title);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EditorScreen), findsNothing);
      expect(find.byType(ArticleWriteScreen),
          listed ? findsNothing : findsOneWidget);
      expect(find.text('목록'), listed ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('편집기에서 완료를 눌러 나와 간단히로 쓸 수 있다', (tester) async {
    await openWrite(tester);
    web.say('ready');
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsNothing);
    await tester.tap(find.text('간단히'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '제목');
    await tester.enterText(find.byType(TextField).at(1), '내용');
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    final body = jsonDecode(bodies.last) as Map;
    expect(body['content'], '내용');
    expect(body.containsKey('contentDoc'), isFalse);
  });

  testWidgets('편집기를 받지 못하면 이유를 알리고 간단히 쓴다', (tester) async {
    editorStatus = 500;
    await openWrite(tester);
    expect(find.byType(EditorScreen), findsNothing);
    expect(find.text('편집기를 받지 못함'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '내용');
    expect(find.text('내용'), findsWidgets);
  });

  testWidgets('편집기로 쓴 글은 편집기로 고친다', (tester) async {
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
    expect(find.text('본문 고치기'), findsOneWidget);
    expect(find.textContaining('글자만 남고'), findsNothing);
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect((jsonDecode(bodies.last) as Map)['contentDoc'], _form['doc']);
  });

  test('서식이 있으면 글자만 남기기 전에 묻고, 사진 자리는 글자로 남기지 않는다', () {
    expect(EditorText.plain('가\n\n나').plain, isTrue);
    const rich = EditorText(
        doc: '{"type":"doc","content":[{"type":"image","attrs":{"id":1}}]}',
        text: '가\n[이미지]\n나\n[이미지] 상자 앞면',
        html: '');
    expect(rich.plain, isFalse);
    expect(rich.lettersOnly, '가\n나\n상자 앞면');
  });

  testWidgets('일반 텍스트 게시판에는 편집기가 없다', (tester) async {
    await openWrite(tester, editor: false);
    expect(find.text('편집기'), findsNothing);
  });
}
