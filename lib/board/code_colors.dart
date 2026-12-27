import 'dart:async';
import 'dart:collection';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:val_highlight/languages/bash.dart';
import 'package:val_highlight/languages/cpp.dart';
import 'package:val_highlight/languages/dockerfile.dart';
import 'package:val_highlight/languages/html.dart';
import 'package:val_highlight/languages/ini.dart';
import 'package:val_highlight/languages/java.dart';
import 'package:val_highlight/languages/javascript.dart';
import 'package:val_highlight/languages/json.dart';
import 'package:val_highlight/languages/nginx.dart';
import 'package:val_highlight/languages/php.dart';
import 'package:val_highlight/languages/python.dart';
import 'package:val_highlight/languages/sql.dart';
import 'package:val_highlight/languages/xml.dart';
import 'package:val_highlight/languages/yaml.dart';
import 'package:val_highlight/val_highlight.dart';

/// 색이 다른 낱말의 종류.
enum CodeColor { comment, string, number, keyword, name }

/// 색을 입힐 곳: [start]부터 [end] 앞까지.
typedef ColoredWord = ({int start, int end, CodeColor color});

/// 코드가 어떤 언어인지 짐작해 색을 입힐 낱말을 찾습니다. 화면이 멈추지 않게 따로 돌리고(isolate),
/// [limit] 안에 못 끝내면 그만둡니다. 글 하나에 코드가 많아도 앱 전체에서 한 번에 하나씩만 돕니다.
class CodeColors {
  /// 다 찾으면 [onFound]를 한 번 부릅니다. 모르는 언어이거나 오래 걸리면 부르지 않습니다.
  CodeColors(this._code, this._onFound) {
    if (_code.length > _longest) return;
    _waiting.add(this);
    _next();
  }

  static const limit = Duration(seconds: 1);

  /// 이보다 긴 코드는 색 없이 보입니다.
  static const _longest = 20000;

  static final _waiting = Queue<CodeColors>();
  static CodeColors? _running;

  final String _code;
  final void Function(List<ColoredWord> words) _onFound;
  ReceivePort? _answer;
  Isolate? _isolate;
  Timer? _timer;

  /// 화면을 떠나면 하던 일을 그만둡니다.
  void cancel() {
    _waiting.remove(this);
    if (_running != this) return;
    _timer?.cancel();
    _answer?.close();
    _isolate?.kill(priority: Isolate.immediate);
    _running = null;
    _next();
  }

  static void _next() {
    if (_running != null || _waiting.isEmpty) return;
    _running = _waiting.removeFirst().._run();
  }

  Future<void> _run() async {
    _timer = Timer(limit, cancel);
    final answer = _answer = ReceivePort();
    answer.listen((found) {
      cancel();
      // 실패하면 다른 것(오류, 끝났다는 null)이 옵니다. 색은 없어도 되지만 코드는 보여야 합니다.
      if (found is Uint16List) {
        _onFound([
          for (var i = 0; i < found.length; i += 3)
            (
              start: found[i],
              end: found[i + 1],
              color: CodeColor.values[found[i + 2]]
            )
        ]);
      }
    });
    try {
      _isolate = await Isolate.spawn(_find, (answer.sendPort, _code),
          onError: answer.sendPort, onExit: answer.sendPort);
      // 띄우는 사이에 그만두었으면.
      if (_running != this) _isolate!.kill(priority: Isolate.immediate);
    } catch (_) {
      cancel();
    }
  }

  static void _find((SendPort, String) message) {
    final (answer, code) = message;
    answer.send(Uint16List.fromList([
      for (final word in coloredWords(code)) ...[
        word.start,
        word.end,
        word.color.index
      ]
    ]));
  }
}

/// 언어마다 낱말 종류(val_highlight의 scope)의 색. 여기 없는 것은 색이 없습니다.
const _common = {
  'type.builtin': CodeColor.keyword,
  'keyword': CodeColor.keyword,
  'tag': CodeColor.keyword,
  'heading': CodeColor.keyword,
  'number': CodeColor.number,
  'literal': CodeColor.number,
  'string.escape': CodeColor.number,
  'property': CodeColor.name,
};
const _markup = {..._common, 'attribute': CodeColor.name};
final _languages = <Grammar, Map<String, CodeColor>>{
  bashLanguage: {
    ..._common,
    'function': CodeColor.keyword,
    'variable': CodeColor.name
  },
  cppLanguage: _common,
  dockerfileLanguage: _common,
  htmlLanguage: _markup,
  iniLanguage: _common,
  javaLanguage: _common,
  javascriptLanguage: _common,
  jsonLanguage: _common,
  nginxLanguage: {
    ..._common,
    'property': CodeColor.keyword,
    'variable': CodeColor.name
  },
  phpLanguage: _common,
  pythonLanguage: _common,
  sqlLanguage: {..._common, 'function': CodeColor.keyword},
  xmlLanguage: _markup,
  yamlLanguage: {
    ..._common,
    'punctuation': CodeColor.number,
    '': CodeColor.string
  },
};

/// 이 안에 있는 것은 모두 같은 색입니다(문자열 속의 셸 변수만 빼고).
const _whole = {
  'comment': CodeColor.comment,
  'meta': CodeColor.comment,
  'string': CodeColor.string,
  'regexp': CodeColor.string,
};

/// 바로 뒤에 새 이름이 오는 낱말(`class Disk`, `def main`).
const _declaring = {
  'class', 'interface', 'enum', 'struct', 'namespace', 'extends', //
  'implements', 'def', 'function',
};

/// [code]에서 색을 입힐 낱말을 앞에서부터. 모르는 언어이면 비어 있습니다.
/// 이상한 코드에서는 몇 초가 걸릴 수 있어 화면에서는 [CodeColors]로 씁니다.
List<ColoredWord> coloredWords(String code) {
  final language =
      const LanguageDetector().detect(code, _languages.keys)?.language;
  if (language == null) return const [];
  final colors = _languages[language]!;
  final words = <ColoredWord>[];
  // 새로 만드는 이름에만 색이 있고, 부르는 이름(`load()`)에는 없습니다.
  var declared = false; // 바로 앞이 `class`, `def` 같은 낱말
  var typed = false; // 바로 앞이 자료형(`int main()`)
  for (final token
      in const Highlighter().highlight(code, language: language).tokens) {
    final text = token.text.trim();
    if (text.isEmpty) continue;
    final scope = token.scope ?? '';
    final color = scope == 'function' && (declared || typed) ||
            scope == 'type' && declared
        ? CodeColor.name
        : _color(token.scopes, colors);
    if (color != null) {
      words.add((start: token.start, end: token.end, color: color));
    }
    declared = _declaring.contains(text);
    // `List<String> find()`의 `>`도.
    typed = scope.startsWith('type') || typed && text == '>';
  }
  return words;
}

CodeColor? _color(List<String> scopes, Map<String, CodeColor> colors) {
  final scope = scopes.lastOrNull ?? '';
  if (scope == 'variable' && colors.containsKey(scope)) return colors[scope];
  for (final outer in scopes) {
    // 문자열 밖의 string.escape(`&amp;`)는 아래에서.
    final color = _whole[outer] ?? _whole[outer.split('.').first];
    if (color != null && outer != 'string.escape') return color;
  }
  return colors[scope];
}
