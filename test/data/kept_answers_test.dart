import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/kept_answers.dart';
import 'package:javaboard_app/api/kept_files.dart';
import 'package:javaboard_app/api/public_pictures.dart';

/// 서버의 답을 기기의 파일에 두는 곳.
void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('kept'));
  tearDown(() => folder.deleteSync(recursive: true));

  DeviceFiles files(String space) => DeviceFiles(space, () async => folder);

  test('앱을 껐다 켜도 읽고, 이름에 주소를 써도 되고, 칸마다 따로 지운다', () async {
    const url = 'https://site/a/b.png?size=small';
    await files('login').write('home', [1, 2]);
    await files('site').write(url, [3]);
    expect(await files('login').read('home'), [1, 2]);
    expect(await files('site').read(url), [3]);

    await files('login').clear();
    expect(await files('login').read('home'), isNull);
    expect(await files('site').read(url), [3]);
    await files('site').delete(url);
    expect(await files('site').read(url), isNull);
    // 없는 것을 지워도 됩니다.
    await files('site').delete(url);
    await files('login').clear();
  });

  test('한도를 넘으면 오래전에 둔 것부터 지운다', () async {
    for (final MapEntry(key: space, value: kept) in {
      '기기': files('pictures'),
      '메모리': MemoryFiles(),
    }.entries) {
      final names = ['a', 'b', 'c'];
      for (final (i, name) in names.indexed) {
        await kept.write(name, List.filled(10, i));
        final file = File('${folder.path}/kept/pictures/$name');
        if (file.existsSync())
          file.setLastModifiedSync(DateTime(2026, 1, 1 + i));
      }
      await kept.trim(30);
      expect(await kept.read('a'), isNotNull, reason: space);
      await kept.trim(25);
      expect([
        for (final name in names) await kept.read(name) != null
      ], [
        false,
        true,
        true
      ], reason: space);
    }
    // 아직 둔 것이 없어도 됩니다.
    await files('empty').trim(1);
  });

  test('그림을 둘 때마다 파일을 모두 훑지 않고, 한도를 넘으면 오래된 그림부터 지운다', () async {
    Uri icon(int n) => Uri.parse('https://site/level-icons/$n.png');
    const kb = 1024;
    final files = _CountedFiles();
    final pictures = PublicPictures(files, maxBytes: 2 * 1024 * kb);
    for (var n = 0; n < 50; n++) {
      await pictures.keep(icon(n), Uint8List(2 * kb));
    }
    expect(files.trims, 1);

    for (var n = 50; n < 56; n++) {
      await pictures.keep(icon(n), Uint8List(512 * kb));
    }
    expect(files.trims, 4);
    expect(await pictures.read(icon(0)), isNull);
    expect(await pictures.read(icon(55)), isNotNull);
  });

  test('쓰자마자 지우면 남지 않는다', () async {
    final login = files('login');
    final wrote = login.write('home', List.filled(100000, 1));
    await login.clear();
    await wrote;
    expect(await login.read('home'), isNull);
  });

  test('같은 서버, 같은 주인의 것만 돌려주고, 아니면 지운다', () async {
    KeptAnswers answers(String server) => KeptAnswers(files('login'), server);
    await answers('https://a').keep('home', {'x': 1}, owner: 'member');
    expect(await answers('https://a').read('home', owner: 'member'), {'x': 1});
    expect(await answers('https://a').read('home', owner: 'visitor'), isNull);
    expect(await answers('https://a').read('home', owner: 'member'), isNull);

    await answers('https://a').keep('home', {'x': 1});
    expect(await answers('https://b').read('home'), isNull);
  });

  test('잘리거나 모르는 모양의 파일은 없는 것으로 본다', () async {
    final answers = KeptAnswers(files('site'), 'https://a');
    for (final broken in ['', '{"server":"https://a","ow', '[]', '{}']) {
      await files('site').write('app', broken.codeUnits);
      expect(await answers.read('app'), isNull, reason: broken);
    }
  });
}

class _CountedFiles extends MemoryFiles {
  int trims = 0;

  @override
  Future<void> trim(int maxBytes) {
    trims++;
    return super.trim(maxBytes);
  }
}
