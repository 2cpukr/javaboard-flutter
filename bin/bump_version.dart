import 'dart:io';

/// 앱을 새로 낼 때 지금 폴더의 pubspec.yaml 버전을 올립니다(사이트 앱에서도 씀).
///
///     dart run javaboard_app:bump_version          # 0.1.1+2 → 0.1.2+3
///     dart run javaboard_app:bump_version 1.0.0    # 0.1.1+2 → 1.0.0+3
void main(List<String> args) {
  final file = File('pubspec.yaml');
  try {
    final before = file.readAsStringSync();
    final after = bumpVersion(before, args.isEmpty ? null : args.first);
    file.writeAsStringSync(after);
    stdout.writeln('${_version.firstMatch(before)![0]} → '
        '${_version.firstMatch(after)![0]!.substring('version: '.length)}');
  } on FormatException catch (e) {
    stderr.writeln(e.message);
    exitCode = 1;
  } on FileSystemException {
    stderr.writeln('pubspec.yaml이 있는 폴더에서 실행하세요.');
    exitCode = 1;
  }
}

final _version =
    RegExp(r'^version: (\d+)\.(\d+)\.(\d+)\+(\d+)', multiLine: true);
final _wanted = RegExp(r'^(\d+)\.(\d+)\.(\d+)$');

/// [pubspec]의 버전을 [to]로(없으면 끝자리를 하나) 올리고, 스토어가 보는 빌드 번호(+ 뒤)도
/// 하나 올립니다. 지금보다 높지 않은 버전은 거부합니다.
String bumpVersion(String pubspec, [String? to]) {
  final now = _version.firstMatch(pubspec);
  if (now == null) {
    throw const FormatException('pubspec.yaml에 version: 1.2.3+4 꼴의 줄이 없습니다.');
  }
  final [major, minor, patch, build] =
      now.groups([1, 2, 3, 4]).map((g) => int.parse(g!)).toList();
  var next = [major, minor, patch + 1];
  if (to != null) {
    final wanted = _wanted.firstMatch(to);
    if (wanted == null) {
      throw const FormatException('버전은 1.2.3처럼 숫자 세 개로 적으세요.');
    }
    next = wanted.groups([1, 2, 3]).map((g) => int.parse(g!)).toList();
    if (!_higher(next, [major, minor, patch])) {
      throw FormatException('지금 버전 $major.$minor.$patch보다 높아야 합니다.');
    }
  }
  return pubspec.replaceRange(
      now.start, now.end, 'version: ${next.join('.')}+${build + 1}');
}

bool _higher(List<int> a, List<int> b) {
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}
