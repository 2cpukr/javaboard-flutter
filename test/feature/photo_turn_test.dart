import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/auth/session.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/board/rich_body.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/photo/auth_image.dart';
import 'package:javaboard_app/photo/photo_turn.dart';

import '../support/photos.dart';

/// 화면에 보이는 크기와, 위쪽(세운 사진) 또는 왼쪽(누운 사진)이 빨간지.
Future<(int, int, bool)> _shown(Uint8List bytes) async {
  final image =
      (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
  final pixels = (await image.toByteData())!;
  final at = (image.width > image.height
          ? image.height ~/ 2 * image.width + 4
          : 4 * image.width + image.width ~/ 2) *
      4;
  return (
    image.width,
    image.height,
    pixels.getUint8(at) > pixels.getUint8(at + 2)
  );
}

/// 기능: 사진을 90도씩 돌리고, 글 속 사진을 크게 봅니다.
void main() {
  for (final (name, photo) in [('JPEG', jpegPhoto), ('PNG', pngPhoto)]) {
    testWidgets('$name 사진을 오른쪽으로 90도씩 돌린다', (tester) async {
      await tester.runAsync(() async {
        expect(await _shown(photo), (40, 20, true));
        expect(await _shown((await turnPhoto(photo, 1))!), (20, 40, true));
        expect(await _shown((await turnPhoto(photo, 2))!), (40, 20, false));
        expect(await _shown((await turnPhoto(photo, 3))!), (20, 40, false));
        // 하나씩 이어서 돌려도 같고, 네 번이면 처음 모양입니다.
        var turned = photo;
        for (var i = 0; i < 4; i++) {
          turned = (await turnPhoto(turned, 1))!;
        }
        expect(await _shown(turned), (40, 20, true));
      });
    });
  }

  test('돌리지 못하는 파일은 그대로 두게 알린다', () async {
    final gif = ascii.encode('GIF89a-------');
    expect(canTurnPhoto(gif), isFalse);
    expect(await turnPhoto(gif, 1), isNull);
    expect(await turnPhoto([0xFF, 0xD8, 0xFF, 0xE1, 0xFF, 0xFF, 1], 1), isNull);
    expect(await turnPhoto([0xFF, 0xD8, 1, 2, 3], 1), isNull);
  });

  testWidgets('글쓰기: 고른 사진을 돌려 붙이고, 사진이 아니면 돌리기가 없다', (tester) async {
    http.BaseRequest? sent;
    List<int> body = const [];
    final tokens = MemoryTokenStore();
    await tokens.save({'accessToken': 'a', 'refreshToken': 'r'});
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: tokens,
        client: MockClient((request) async {
          sent = request;
          body = request.bodyBytes;
          return http.Response('{"id":5}', 201);
        })));
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'free',
            board: BoardInfo.from(const {
              'board': {'secretMode': 'OFF', 'listScope': 'ALL'},
              'permissions': {'write': true},
              'postForm': true,
            }),
            pickPhotos: ({required camera}) async =>
                [UploadFile('사진.jpg', jpegPhoto)],
            pickFiles: () async => [
                  const UploadFile('메모.txt', [65, 66, 67])
                ])));
    for (final button in ['사진', '파일']) {
      await tester.tap(find.byTooltip(button));
      await tester.pumpAndSettle();
    }
    final turn = find.byTooltip('오른쪽으로 90도 돌리기');
    expect(turn, findsOneWidget);
    await tester.ensureVisible(turn);
    await tester.tap(turn);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '제목');
    await tester.enterText(find.byType(TextField).last, '내용');
    await tester.ensureVisible(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    expect(sent, isNotNull);
    final turned = (await turnPhoto(jpegPhoto, 1))!;
    expect(latin1.decode(body), contains(latin1.decode(turned)));
  });

  testWidgets('글 속 사진을 누르면 다시 받지 않고 화면 가득 연다', (tester) async {
    var asked = 0;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((request) async {
          asked++;
          return http.Response.bytes(pngPhoto, 200);
        }));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body:
                RichBody('<p>글</p><img src="/images/3" alt="풍경">', api: api))));
    await tester.pumpAndSettle();
// 사진은 시험 시계 밖에서 풀립니다.
    await tester.runAsync(() => precacheImage(
        tester.widget<Image>(find.byType(Image)).image,
        tester.element(find.byType(Image))));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TapPhoto));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(asked, 1);
  });
}
