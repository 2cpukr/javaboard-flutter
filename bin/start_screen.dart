import 'dart:io';

/// 안드로이드 시작 화면(앱을 켜고 첫 화면이 그려질 때까지)을 폰의 어두운 모드와 상관없이 앱의 바탕색 하나로 만듭니다.
/// `flutter create`가 만든 그대로면 어두운 모드의 폰에서 검정이었다가 밝은 앱으로 번쩍 바뀝니다. 안드로이드 폴더를
/// 만든 뒤 한 번 실행하고, 다시 실행해도 됩니다(사이트 앱에서도 씀).
///
///     dart run javaboard_app:start_screen
///
/// 색은 pubspec.yaml의 `start_screen_color: "#FFFFFF"`이고, 없으면 흰색입니다.
void main() {
  try {
    final color = startColor(File('pubspec.yaml').readAsStringSync());
    writeStartScreen(Directory('android/app/src/main/res'), color);
    stdout.writeln('안드로이드 시작 화면의 색: $color');
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  } on FileSystemException {
    stderr.writeln(
        'flutter create로 android 폴더를 만든 뒤 pubspec.yaml이 있는 폴더에서 실행하세요.');
    exitCode = 1;
  }
}

final _line = RegExp(r'^start_screen_color:(.*)$', multiLine: true);
final _color = RegExp(r'^\s*"(#[0-9A-Fa-f]{6})"\s*(#.*)?$');

/// [pubspec]에 적은 시작 화면 색(#RRGGBB).
String startColor(String pubspec) {
  final line = _line.firstMatch(pubspec);
  if (line == null) return '#FFFFFF';
  final color = _color.firstMatch(line[1]!);
  if (color == null) {
    throw const FormatException(
        'pubspec.yaml의 start_screen_color는 "#F8F9FF"처럼 적으세요.');
  }
  return color[1]!.toUpperCase();
}

/// [res](안드로이드 앱의 리소스 폴더)의 시작 화면을 [color]로 다시 씁니다.
void writeStartScreen(Directory res, String color) {
  if (!File('${res.path}/values/styles.xml').existsSync()) {
    throw FileSystemException('styles.xml이 없음', res.path);
  }
  void write(String path, String xml) => File('${res.path}/$path')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('<?xml version="1.0" encoding="utf-8"?>\n$xml');

  write('values/start_screen.xml', '''
<resources>
    <color name="start_screen">$color</color>
</resources>
''');
  write('values/styles.xml', _styles());
  // 안드로이드 12부터는 폰이 아이콘과 함께 그리는 시작 화면의 색을 따로 정합니다.
  write('values-v31/styles.xml', _styles(splash: true));
  // 어두운 모드에서도 위의 것을 쓰게 합니다.
  final night = File('${res.path}/values-night/styles.xml');
  if (night.existsSync()) night.deleteSync();
}

String _styles({bool splash = false}) => '''
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">@color/start_screen</item>
${splash ? '        <item name="android:windowSplashScreenBackground">@color/start_screen</item>\n' : ''}    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">@color/start_screen</item>
    </style>
</resources>
''';
