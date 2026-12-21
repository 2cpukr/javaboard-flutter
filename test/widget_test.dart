import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 테스트 분류: 기능, 성능, 화면(접근성 포함), 보안, 데이터.
/// GitHub 검사가 이 폴더마다 따로 돌므로, 폴더 밖에 둔 테스트는 돌지 않습니다.
const categories = ['feature', 'performance', 'screen', 'security', 'data'];

/// 이 파일 이름은 바꾸지 않습니다: 없으면 `flutter create`가 견본 테스트를 여기에 만듭니다.
void main() {
  test('모든 테스트는 분류 폴더에 있고, 빈 분류가 없다', () {
    final files = [
      for (final file in Directory('test').listSync(recursive: true))
        if (file.path.endsWith('_test.dart'))
          file.path.replaceAll(r'\', '/').substring('test/'.length)
    ]..remove('widget_test.dart');
    expect(files.map((f) => f.split('/').first).toSet(), categories.toSet());
  });
}
