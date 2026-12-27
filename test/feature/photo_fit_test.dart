import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as image;
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/icon_editor.dart';
import 'package:javaboard_app/photo/photo_fit.dart';

import '../support/fake_server.dart';
import '../support/photos.dart';

/// 점마다 색이 달라 잘 줄어들지 않는 사진(진짜 사진처럼 큼).
image.Image _noisy(int width, int height) {
  final random = Random(1);
  final bytes = Uint8List(width * height * 3);
  for (var i = 0; i < bytes.length; i++) {
    bytes[i] = random.nextInt(256);
  }
  return image.Image.fromBytes(
      width: width, height: height, bytes: bytes.buffer);
}

UploadFile _png(int width, int height) =>
    UploadFile('풍경.png', image.encodePng(_noisy(width, height), level: 0));

image.Image _jpeg(UploadFile file) =>
    image.decodeJpg(Uint8List.fromList(file.bytes))!;

/// 큰 사진 줄이기: 한도 안으로, 방향과 모양은 그대로, 바꾸면 안 되는 것은 두기.
void main() {
  test('한도 안의 사진은 그대로 둔다', () async {
    final photo = UploadFile('작은.png', pngPhoto);
    expect(await fitPhoto(photo), same(photo));
  });

  test('큰 사진은 비율을 지켜 한도 안의 JPEG로 줄인다', () async {
    final photo = _png(1200, 600);
    const max = 400 * 1024;
    expect(photo.bytes.length, greaterThan(max));
    final small = await fitPhoto(photo, maxBytes: max, maxWidth: 800);
    expect(small.name, '풍경.jpg');
    expect(small.bytes.length, lessThanOrEqualTo(max));
    final shown = _jpeg(small);
    expect((shown.width, shown.height), (800, 400));
  });

  test('폰을 세워 찍은 사진(EXIF 방향)은 바로 선 채로 줄인다', () async {
    final photo = _noisy(600, 300)..exif.imageIfd.orientation = 6;
    final small = await fitPhoto(
        UploadFile('세움.jpg', image.encodeJpg(photo, quality: 100)),
        maxBytes: 100 * 1024,
        maxWidth: 200);
    final shown = _jpeg(small);
    expect((shown.width, shown.height), (200, 400));
    expect(shown.exif.imageIfd.orientation ?? 1, 1);
  });

  test('비치는 곳은 흰 바탕으로 채우고, 서버가 받지 않는 형식은 작아도 바꾼다', () async {
    final clear = image.Image(width: 40, height: 40, numChannels: 4);
    final white = _jpeg(await fitPhoto(
        UploadFile('비침.png', image.encodePng(clear, level: 0)),
        maxBytes: 1000));
    expect(white.getPixel(20, 20).r, greaterThan(250));

    final bmp = UploadFile('그림.bmp', image.encodeBmp(_noisy(40, 20)));
    final jpeg = await fitPhoto(bmp);
    expect(jpeg.name, '그림.jpg');
    expect(_jpeg(jpeg).width, 40);
  });

  test('움직이는 사진, 읽지 못하는 사진, 줄여도 큰 사진은 그대로 둔다', () async {
    final moving = image.GifEncoder();
    for (var i = 0; i < 2; i++) {
      moving.addFrame(_noisy(60, 60), duration: 10);
    }
    for (final photo in [
      UploadFile('움직임.gif', moving.finish()!),
      const UploadFile('모름.heic', [1, 2, 3]),
      _png(60, 60),
    ]) {
      expect(await fitPhoto(photo, maxBytes: 1000), same(photo));
    }
  });

  testWidgets('댓글 사진은 1MB가 넘으면 줄여 보낸다', (tester) async {
    CommentMedia? sent;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CommentBox(
                focusNode: FocusNode(),
                photos: true,
                pickPhoto: () async => _png(1200, 600),
                onSend: (_, __, media) async => sent = media,
                onCancel: () {}))));
    await tester.tap(find.byTooltip('사진 넣기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '사진');
    await tester.pump();
    // 사진은 시험 시계 밖에서 풀립니다.
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('댓글'));
      while (sent == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(sent!.photo!.name, '풍경.jpg');
    expect(sent!.photo!.bytes.length, lessThanOrEqualTo(1024 * 1024));
  });

  testWidgets('닉네임 아이콘은 앨범에서 고른 큰 사진을 줄여 보낸다', (tester) async {
    phone(tester);
    final big = _png(1600, 1200);
    http.Request? sent;
    final api = ApiClient(
        baseUrl: 'http://test',
        client: MockClient((req) async {
          if (req.method == 'POST') sent = req;
          return http.Response(
              '{"iconUrl":null,"height":20,"maxWidth":80,"maxKb":20480}', 200,
              headers: {'content-type': 'application/json; charset=utf-8'});
        }));
    await show(
        tester,
        Scaffold(
            body: IconEditor(
                api: api, nickname: '나', pickPhoto: () async => big)));
    await tester.runAsync(() async {
      await tester.tap(find.text('아이콘 올리기'));
      while (sent == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(sent!.url.path, '/api/v1/me/icon');
    expect(sent!.bodyBytes.length, lessThan(1100 * 1024));
  });

  testWidgets('글에 붙이는 사진은 5MB가 넘으면 줄이고, 파일로 붙이면 그대로 붙인다', (tester) async {
    phone(tester);
    final big = _png(1600, 1200);
    expect(big.bytes.length, greaterThan(5 * 1024 * 1024));
    await show(
        tester,
        ArticleWriteScreen(
            session: await FakeServer().session(),
            boardCode: 'free',
            board: const BoardInfo(canWrite: true),
            pickPhotos: ({required camera}) async => [big],
            pickFiles: () async => [big]));
    await tester.tap(find.byTooltip('파일'));
    await tester.pumpAndSettle();
    expect(find.text('풍경.png'), findsOneWidget);

    bool ready() => tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, '글쓰기'))
        .enabled;
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('사진'));
      await tester.pump();
      // 붙이는 동안에는 올릴 수 없습니다(붙이던 사진이 빠지지 않게).
      expect(ready(), isFalse);
      while (!ready()) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    expect(find.text('풍경.jpg'), findsOneWidget);
  });
}
