import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/read_posts.dart';

/// 기기에 남기는 읽은 글 기록.
void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('read-posts'));
  tearDown(() => folder.deleteSync(recursive: true));

  FileReadPostStore store() => FileReadPostStore(() async => folder);
  File file() => File('${folder.path}/read-posts.txt');

  test('앱을 다시 켜도 남고, 같은 글은 마지막에 읽은 것만 안다', () async {
    final reads = ReadPosts(store());
    await reads.loaded;
    await reads.add(7, (comments: 3, last: 30));
    await reads.add(8, (comments: 5, last: null));
    await reads.add(7, (comments: 4, last: 41));

    final again = ReadPosts(store());
    await again.loaded;
    expect(again[7], (comments: 4, last: 41));
    expect(again[8], (comments: 5, last: null));
    expect(again[9], isNull);
  });

  test('개수 한도가 없다: 오래전에 읽은 글도 남는다', () async {
    file().writeAsStringSync(
        [for (var i = 1; i <= 50000; i++) '$i 1 $i\n'].join());
    final reads = ReadPosts(store());
    await reads.loaded;
    expect(reads[1], (comments: 1, last: 1));
    expect(reads[50000], isNotNull);
  });

  test('깨진 줄은 건너뛰고 나머지는 그대로 쓴다', () async {
    file().writeAsBytesSync([
      0xff,
      0xfe,
      10,
      ...'1 2 3\n글자\n4 x 5\n6 7 -\n8 9'.codeUnits.map((c) => c & 0xff)
    ]);
    expect((await store().read()).keys, [1, 6]);
  });

  test('쓰다가 잘린 줄 뒤에 읽은 글도 기록된다', () async {
    file().writeAsStringSync('1 2 3\n4 5');
    final reads = ReadPosts(store());
    await reads.loaded;
    await reads.add(6, (comments: 0, last: 0));
    expect((await store().read()).keys, [1, 6]);
  });

  test('같은 글을 거듭 읽어 늘어난 줄은 켤 때 줄인다', () async {
    file()
        .writeAsStringSync([for (var i = 0; i < 500; i++) '1 $i $i\n'].join());
    expect(await store().read(), {1: (comments: 499, last: 499)});
    expect(file().readAsLinesSync(), ['1 499 499']);
  });

  test('저장할 수 없는 기기에서는 이번에 읽은 글만 안다', () async {
    final reads =
        ReadPosts(FileReadPostStore(() async => throw Exception('없음')));
    await reads.loaded;
    await reads.add(1, (comments: 1, last: 1));
    expect(reads[1], isNotNull);
  });
}
