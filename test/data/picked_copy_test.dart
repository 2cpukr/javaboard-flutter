import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/photo_pick.dart';

import '../support/fake_server.dart';
import '../support/photos.dart';

/// 사진과 파일을 고르면 폰이 앱의 임시 폴더에 만드는 사본: 읽은 뒤에 남지 않습니다.
void main() {
  late Directory cache;
  setUp(() {
    cache = Directory.systemTemp.createTempSync('picked');
    addTearDown(() => cache.deleteSync(recursive: true));
  });

  /// 폰의 앨범과 카메라. 고르면 [paths]의 파일을 줍니다.
  void album(List<String> paths) {
    final before = ImagePickerPlatform.instance;
    addTearDown(() => ImagePickerPlatform.instance = before);
    ImagePickerPlatform.instance = _Album(paths);
  }

  String put(String path) {
    final file = File('${cache.path}/$path')..createSync(recursive: true);
    file.writeAsBytesSync(pngPhoto);
    return file.path;
  }

  test('고른 사진은 읽은 뒤 사본과 그 폴더를 지우고, 임시 폴더의 다른 것은 그대로 둔다', () async {
    put('other.png');
    album([
      put('3f2b8c1e-5a47-4d0c-9b1e-2f6a7c8d9e01/고양이.png'),
      put('0a1b2c3d-1111-4222-8333-444455556666/강아지.png'),
    ]);
    final photos = await pickPhotos();
    expect([for (final p in photos) p.name], ['고양이.png', '강아지.png']);
    expect(photos.every((p) => listEquals(p.bytes, pngPhoto)), isTrue);
    expect([for (final left in cache.listSync()) left.uri.pathSegments.last],
        ['other.png']);
  });

  test('찍은 사진은 사본만 지운다', () async {
    album([put('shot.jpg')]);
    expect(await pickPhotos(camera: true), hasLength(1));
    expect(cache.listSync(), isEmpty);
    expect(cache.existsSync(), isTrue);
  });

  test('한 장을 읽지 못해도 사본은 모두 지운다', () async {
    album([put('a.png'), '${cache.path}/없음.png', put('b.png')]);
    await expectLater(pickPhotos(), throwsA(isA<ApiException>()));
    expect(cache.listSync(), isEmpty);
  });

  test('폰이 아니면 고른 사진 자체라 지우지 않는다', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final photo = put('내 사진.png');
    album([photo]);
    expect(await pickPhotos(), hasLength(1));
    expect(File(photo).existsSync(), isTrue);
  });

  testWidgets('글쓰기의 "파일"로 고른 파일도 읽은 뒤 사본을 지우게 한다', (tester) async {
    phone(tester);
    final before = FilePickerPlatform.instance;
    addTearDown(() => FilePickerPlatform.instance = before);
    final files = FilePickerPlatform.instance = _Files();
    await show(
        tester,
        ArticleWriteScreen(
            session: await FakeServer().session(),
            boardCode: 'free',
            board: const BoardInfo()));
    await tester.tap(find.byTooltip('파일'));
    await tester.pumpAndSettle();
    expect(files.cleared, 1);
  });
}

class _Album extends ImagePickerPlatform {
  _Album(this.paths);

  final List<String> paths;

  @override
  Future<List<XFile>> getMultiImageWithOptions(
          {MultiImagePickerOptions options =
              const MultiImagePickerOptions()}) async =>
      [for (final path in paths) XFile(path)];

  @override
  Future<XFile?> getImageFromSource(
          {required ImageSource source,
          ImagePickerOptions options = const ImagePickerOptions()}) async =>
      XFile(paths.single);
}

class _Files extends FilePickerPlatform {
  int cleared = 0;

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async =>
      [];

  @override
  Future<void> clearTemporaryFiles() async => cleared++;
}
