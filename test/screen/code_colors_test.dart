import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/widgets/code_colors.dart';

/// 글 속 코드에서 어떤 낱말에 어떤 색이 붙는지(웹처럼 언어를 짐작해서).
void main() {
  /// 색이 붙은 낱말마다 `낱말:색`.
  Set<String> colored(String code) => {
        for (final word in coloredWords(code))
          '${code.substring(word.start, word.end).trim()}:${word.color.name}'
      };

  for (final (language, code, expected) in [
    (
      '셸',
      '#!/bin/bash\n# 백업\nfor f in *.log; do\n  echo "지움: \$f"\ndone',
      {'# 백업:comment', 'for:keyword', 'echo:keyword', '\$f:name'}
    ),
    (
      'C++',
      '#include <iostream>\nint main() {\n  run(1); // 끝\n  return 0;\n}',
      {
        '#include <iostream>:comment',
        'int:keyword',
        'main:name',
        '1:number',
        '// 끝:comment'
      }
    ),
    (
      'Dockerfile',
      'FROM debian\nRUN apt-get update\nEXPOSE 80\nCMD ["sh"]',
      {'FROM:keyword', 'RUN:keyword', '80:number', '"sh":string'}
    ),
    (
      '설정 파일(ini)',
      '; 공유\n[share]\npath = /srv\nport = 445',
      {'; 공유:comment', '[share]:keyword', 'path:name', '445:number'}
    ),
    (
      '자바',
      'public class Disk {\n  List<String> find(int n) { return load("a"); }\n}',
      {
        'public:keyword',
        'class:keyword',
        'Disk:name',
        'find:name',
        '"a":string'
      }
    ),
    (
      '자바스크립트',
      "function load(url) {\n  const a = `b\${url}`;\n  return fetch('/a', null);\n}",
      {'function:keyword', 'load:name', "'/a':string", 'null:number'}
    ),
    (
      'JSON',
      '{"name": "a", "port": 80, "on": true}',
      {'"name":name', '"a":string', '80:number', 'true:number'}
    ),
    (
      'nginx',
      'server {\n  listen 80;\n  proxy_set_header Host \$host;\n}',
      {'server:keyword', 'listen:keyword', '80:number', '\$host:name'}
    ),
    (
      'PHP',
      '<?php\nfunction get(\$a) {\n  return sql_query("select \$a");\n}',
      {'<?php:comment', 'function:keyword', 'get:name'}
    ),
    (
      '파이썬',
      '@app.get\ndef main(n=3):\n    """설명"""\n    return None',
      {'def:keyword', 'main:name', '3:number', 'None:number'}
    ),
    (
      'SQL',
      "-- 찾기\nSELECT COUNT(*) FROM users WHERE name = 'a' LIMIT 10;",
      {'-- 찾기:comment', 'SELECT:keyword', 'COUNT:keyword', "'a':string"}
    ),
    (
      'HTML',
      '<div class="a">글 &amp; 글</div>',
      {'div:keyword', 'class:name', '"a":string', '&amp;:number'}
    ),
    (
      'XML',
      '<?xml version="1.0"?>\n<a b="c">1</a>',
      {'a:keyword', 'b:name', '"c":string'}
    ),
    (
      'YAML',
      'services:\n  db:\n    image: postgres\n    port: 80 # 문',
      {'services:name', ': postgres:string', '80:number', '# 문:comment'}
    ),
  ]) {
    test('$language 코드에 색이 붙는다', () {
      expect(colored(code), containsAll(expected));
    });
  }

  test('부르는 이름, 보통 글, 명령의 결과에는 색이 없다', () {
    expect(colored('def main():\n    return load(1)'),
        isNot(contains(startsWith('load:'))));
    expect(coloredWords('오늘은 그냥 글'), isEmpty);
    expect(
        coloredWords('Dec 27 10:11:12 nas kernel: ata1.00: error: { UNC }\n'
            '[  5]   0.00-1.00   sec  1.09 GBytes  9.41 Gbits/sec'),
        isEmpty);
  });
}
