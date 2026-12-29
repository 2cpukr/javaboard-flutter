import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/board/comment_media.dart';
import 'package:javaboard_app/board/comment_row.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/auth_image.dart';

import '../support/fake_server.dart' show json, signedIn;
import '../support/photos.dart';

Map<String, dynamic> _article(List<Map<String, dynamic>> comments) => {
      'article': {
        'id': 12,
        'title': '제목',
        'content': '본문',
        'author': '글쓴이',
        'writtenAt': '2026-12-21',
        'views': 3,
        'canReply': true,
      },
      'permissions': {'comment': true, 'reply': true},
      'comments': {
        'items': comments,
        'count': comments.length,
        'pages': {'current': 1, 'total': 1},
      },
    };

BoardInfo _board({bool photos = true, bool videos = true}) => BoardInfo.from({
      'board': {'commentPhotos': photos, 'commentVideos': videos},
      'permissions': {'comment': true},
    });

const _youtube = {
  'site': 'YOUTUBE',
  'id': 'dQw4w9WgXcQ',
  'vertical': false,
  'url': 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
  'embedUrl': 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ',
  'linkText': '유튜브에서 보기',
};

void main() {
  testWidgets('댓글 칸: 게시판이 켠 것만 아이콘으로, 동영상 링크를 넣어 보낸다', (tester) async {
    final sent = <String>[];
    final session = await signedIn((req) async {
      if (req.method == 'POST') {
        sent.add(req.body);
        return json({'id': 9}, 201);
      }
      return json(_article(const []));
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session, boardCode: 'free', articleId: 12, board: _board()),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('사진 넣기'), findsOneWidget);
    expect(find.byTooltip('동영상 링크 넣기'), findsOneWidget);
    // 아이콘만, 글자 없음.
    expect(find.text('사진'), findsNothing);

    await tester.tap(find.byTooltip('동영상 링크 넣기'));
    await tester.pumpAndSettle();
    // 동영상 링크를 넣는 동안 사진 아이콘은 못 누름(하나만).
    final photo = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.image_outlined),
        matching: find.byType(IconButton)));
    expect(photo.onPressed, isNull);
    await tester.enterText(
        find.widgetWithText(TextField, '동영상 링크 (유튜브·쇼츠·틱톡·릴스)'),
        'https://youtu.be/dQw4w9WgXcQ');
    await tester.enterText(
        find.widgetWithText(TextField, '댓글을 입력하세요'), '영상 댓글');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pumpAndSettle();
    expect(jsonDecode(sent.single), {
      'content': '영상 댓글',
      'secret': false,
      'videoUrl': 'https://youtu.be/dQw4w9WgXcQ',
    });
  });

  testWidgets('댓글 칸: 사진·동영상을 켜지 않은 게시판에는 새 댓글에도 수정에도 아이콘이 없다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          CommentBox(
              focusNode: FocusNode(),
              onSend: (_, __, ___) async {},
              onCancel: () {}),
          CommentBox(
              focusNode: FocusNode(),
              editing: const Comment(
                  id: 1,
                  reply: false,
                  deleted: false,
                  hidden: false,
                  author: Author(name: '나'),
                  writtenAt: '',
                  content: '고칠 댓글'),
              onSend: (_, __, ___) async {},
              onCancel: () {}),
        ]),
      ),
    ));
    expect(find.byTooltip('사진 넣기'), findsNothing);
    expect(find.byTooltip('동영상 링크 넣기'), findsNothing);
  });

  testWidgets('댓글 칸: 사진을 고르면 동영상 아이콘은 못 누르고, 사진과 함께 보낸다', (tester) async {
    CommentMedia? media;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CommentBox(
          focusNode: FocusNode(),
          photos: true,
          videos: true,
          pickPhoto: () async => UploadFile('a.png', pngPhoto),
          onSend: (_, __, m) async => media = m,
          onCancel: () {},
        ),
      ),
    ));
    await tester.tap(find.byTooltip('사진 넣기'));
    await tester.pumpAndSettle();
    expect(find.text('사진 1장'), findsOneWidget);
    final video = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.videocam_outlined),
        matching: find.byType(IconButton)));
    expect(video.onPressed, isNull);
    await tester.enterText(find.byType(TextField), '사진 댓글');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pumpAndSettle();
    expect(media?.photo?.name, 'a.png');
    expect(media?.videoUrl, isNull);
    expect(find.text('사진 1장'), findsNothing);
  });

  /// 사진 댓글 하나를 고치는 칸을 엽니다. 저장하는 요청은 [saved]에 남깁니다.
  Future<void> openEdit(WidgetTester tester, List<http.Request> saved,
      {bool photos = true, Map<String, dynamic>? video}) async {
    final session = await signedIn((req) async {
      if (req.url.path.contains('/comment-images/')) {
        return http.Response.bytes(pngPhoto, 200);
      }
      if (req.method == 'PUT') saved.add(req);
      return json(_article([
        {
          'id': 1,
          'author': '나',
          'writtenAt': '12-21',
          'content': '사진 댓글',
          'mine': true,
          if (video == null) 'imageId': 5 else 'video': video,
        },
      ]));
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: _board(photos: photos)),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
        of: find.byType(CommentRow),
        matching: find.byWidgetPredicate((w) => w is PopupMenuButton)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정').last);
    await tester.pumpAndSettle();
  }

  testWidgets('댓글 수정: 있던 사진은 ✕로만 지우고, 지우면 사진 아이콘이 나온다', (tester) async {
    final saved = <http.Request>[];
    await openEdit(tester, saved);
    expect(find.text('사진 1장'), findsOneWidget);
    expect(find.byTooltip('사진 넣기'), findsNothing);
    await tester.tap(find.byTooltip('사진 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('사진 1장'), findsNothing);
    expect(find.byTooltip('사진 넣기'), findsOneWidget);
    // 저장하기 전에는 지우지 않습니다.
    expect(saved, isEmpty);
    await tester.tap(find.byTooltip('수정').last);
    await tester.pumpAndSettle();
    expect(jsonDecode(saved.single.body),
        {'content': '사진 댓글', 'secret': false, 'removePhoto': true});
  });

  testWidgets('댓글 수정: 사진을 건드리지 않으면 사진 이야기를 보내지 않는다', (tester) async {
    final saved = <http.Request>[];
    await openEdit(tester, saved);
    await tester.enterText(find.byType(TextField), '고친 댓글');
    await tester.pump();
    await tester.tap(find.byTooltip('수정').last);
    await tester.pumpAndSettle();
    expect(
        jsonDecode(saved.single.body), {'content': '고친 댓글', 'secret': false});
  });

  testWidgets('댓글 수정: 사진을 끈 게시판에서는 사진을 지우기만 한다', (tester) async {
    await openEdit(tester, [], photos: false);
    await tester.tap(find.byTooltip('사진 삭제'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('사진 넣기'), findsNothing);
  });

  testWidgets('댓글 수정: 있던 동영상 링크는 ✕로 지우고 다시 넣는다', (tester) async {
    final saved = <http.Request>[];
    await openEdit(tester, saved, video: _youtube);
    expect(find.text('동영상 링크'), findsOneWidget);
    expect(find.byTooltip('사진 넣기'), findsNothing);
    expect(find.byTooltip('동영상 링크 넣기'), findsNothing);
    await tester.tap(find.byTooltip('동영상 링크 삭제'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('사진 넣기'), findsOneWidget);
    await tester.tap(find.byTooltip('동영상 링크 넣기'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.widgetWithText(TextField, '동영상 링크 (유튜브·쇼츠·틱톡·릴스)'),
        'https://youtu.be/aaaaaaaaaaa');
    await tester.pump();
    await tester.tap(find.byTooltip('수정').last);
    await tester.pumpAndSettle();
    expect(jsonDecode(saved.single.body), {
      'content': '사진 댓글',
      'secret': false,
      'removeVideo': true,
      'videoUrl': 'https://youtu.be/aaaaaaaaaaa',
    });
  });

  testWidgets('댓글 수정: 지우고 다시 고른 사진을 함께 보낸다', (tester) async {
    CommentMedia? media;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CommentBox(
          focusNode: FocusNode(),
          photos: true,
          editing: const Comment(
              id: 1,
              reply: false,
              deleted: false,
              hidden: false,
              author: Author(name: '나'),
              writtenAt: '',
              content: '사진 댓글',
              imageId: 5),
          editingPhoto: const SizedBox(),
          pickPhoto: () async => UploadFile('b.png', pngPhoto),
          onSend: (_, __, m) async => media = m,
          onCancel: () {},
        ),
      ),
    ));
    await tester.tap(find.byTooltip('사진 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('사진 넣기'));
    await tester.pumpAndSettle();
    expect(find.text('사진 1장'), findsOneWidget);
    expect(find.byTooltip('사진 넣기'), findsNothing);
    await tester.tap(find.byTooltip('수정'));
    await tester.pumpAndSettle();
    expect(media?.photo?.name, 'b.png');
    expect(media?.removePhoto, isTrue);
  });

  testWidgets('댓글: 사진은 작은 사진으로, 동영상은 누르면 댓글 안에서 재생하고 원래 주소 링크', (tester) async {
    final session = await signedIn((req) async => json(_article([
          {
            'id': 1,
            'author': '남',
            'writtenAt': '12-21',
            'content': '사진 댓글',
            'imageId': 5,
          },
          {
            'id': 2,
            'author': '남',
            'writtenAt': '12-21',
            'content': '영상 댓글',
            'video': _youtube,
          },
        ])));
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session, boardCode: 'free', articleId: 12, board: _board()),
    ));
    await tester.pumpAndSettle();
    final image = tester.widget<AuthImage>(find.byType(AuthImage));
    expect(image.url, '/api/v1/boards/free/12/comment-images/5?size=small');
    expect(find.text('유튜브에서 보기'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_fill), findsOneWidget);
  });

  testWidgets('동영상: 누르기 전에는 플레이어를 불러오지 않는다', (tester) async {
    String? played;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CommentVideoView(
          api: ApiClient(
              baseUrl: 'http://server',
              client: MockClient((_) async => json(null))),
          video: CommentVideo.from(Map<String, dynamic>.from(_youtube)),
          player: (video) {
            played = video.embedUrl;
            return const Text('플레이어');
          },
        ),
      ),
    ));
    expect(played, isNull);
    await tester.tap(find.byIcon(Icons.play_circle_fill));
    await tester.pump();
    expect(played, 'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ');
    expect(find.text('플레이어'), findsOneWidget);
  });
}
