import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/widgets/auth_image.dart';
import 'package:javaboard_app/widgets/comment_box.dart';
import 'package:javaboard_app/widgets/comment_media.dart';

import '../support/photos.dart';

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Future<Session> _signedIn(
    Future<http.Response> Function(http.Request) handler) async {
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async => req.url.path == '/api/v1/auth/login'
          ? _json({
              'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
              'member': {'nickname': '나'}
            })
          : handler(req))));
  await session.login('me', 'pw');
  return session;
}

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
    final session = await _signedIn((req) async {
      if (req.method == 'POST') {
        sent.add(req.body);
        return _json({'id': 9}, 201);
      }
      return _json(_article(const []));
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
    await tester.tap(find.byTooltip('댓글 올리기'));
    await tester.pumpAndSettle();
    expect(jsonDecode(sent.single), {
      'content': '영상 댓글',
      'secret': false,
      'videoUrl': 'https://youtu.be/dQw4w9WgXcQ',
    });
  });

  testWidgets('댓글 칸: 사진·동영상을 켜지 않은 게시판과 댓글 수정에는 아이콘이 없다', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: [
          CommentBox(
              focusNode: FocusNode(),
              onSend: (_, __, ___) async {},
              onCancel: () {}),
          CommentBox(
              focusNode: FocusNode(),
              photos: true,
              videos: true,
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
    await tester.tap(find.byTooltip('댓글 올리기'));
    await tester.pumpAndSettle();
    expect(media?.photo?.name, 'a.png');
    expect(media?.videoUrl, isNull);
    expect(find.text('사진 1장'), findsNothing);
  });

  testWidgets('댓글: 사진은 작은 사진으로, 동영상은 누르면 댓글 안에서 재생하고 원래 주소 링크', (tester) async {
    final session = await _signedIn((req) async => _json(_article([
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
              client: MockClient((_) async => _json(null))),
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
