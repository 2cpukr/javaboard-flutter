import 'dart:io';

import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/config.dart';

import '../../bin/start_screen.dart';

/// 안드로이드 시작 화면: 폰이 어두운 모드여도 앱의 바탕색으로.
void main() {
  test('pubspec.yaml의 색을 읽고, 없으면 흰색, 틀린 꼴이면 거부한다', () {
    expect(startColor('name: a\nversion: 1.0.0+1\n'), '#FFFFFF');
    expect(startColor('name: a\nstart_screen_color: "#f8f9ff" # 바탕색\n'),
        '#F8F9FF');
    for (final wrong in ['F8F9FF', '"#FFF"', '#F8F9FF', '']) {
      expect(() => startColor('start_screen_color: $wrong\n'),
          throwsFormatException,
          reason: wrong);
    }
  });

  test('이 앱의 시작 화면은 첫 화면의 바탕색과 같다', () {
    final color = startColor(File('pubspec.yaml').readAsStringSync());
    expect(
        Color(int.parse('FF${color.substring(1)}', radix: 16)).toARGB32(),
        const JavaboardConfig()
            .themeOrDefault
            .scaffoldBackgroundColor
            .toARGB32());
  });

  test('어두운 모드의 검정 화면을 없애고, 두 번 해도 같다', () {
    final res = Directory.systemTemp.createTempSync('res');
    addTearDown(() => res.deleteSync(recursive: true));
    String read(String path) => File('${res.path}/$path').readAsStringSync();
    for (final folder in ['values', 'values-night']) {
      File('${res.path}/$folder/styles.xml')
        ..createSync(recursive: true)
        ..writeAsStringSync('<resources/>');
    }
    for (var i = 0; i < 2; i++) {
      writeStartScreen(res, '#F8F9FF');
      expect(File('${res.path}/values-night/styles.xml').existsSync(), isFalse);
      expect(read('values/start_screen.xml'), contains('>#F8F9FF<'));
      for (final folder in ['values', 'values-v31']) {
        final styles = read('$folder/styles.xml');
        expect(styles, contains('name="LaunchTheme"'));
        expect(styles, contains('name="NormalTheme"'));
        expect(styles, isNot(contains('Theme.Black')));
      }
      // 안드로이드 12 앞의 폰은 이 이름을 모릅니다.
      expect(read('values-v31/styles.xml'),
          contains('windowSplashScreenBackground'));
      expect(read('values/styles.xml'),
          isNot(contains('windowSplashScreenBackground')));
    }
  });

  test('android 폴더가 없으면 알린다', () {
    expect(() => writeStartScreen(Directory('/없는/폴더'), '#FFFFFF'),
        throwsA(isA<FileSystemException>()));
  });
}
