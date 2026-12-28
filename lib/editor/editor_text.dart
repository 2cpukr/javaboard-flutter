import 'dart:convert';

/// 편집기로 쓴 본문: 서버에 보낼 문서와 그 글자.
class EditorText {
  const EditorText({required this.doc, required this.text});

  /// 일반 글자를 줄마다 한 문단인 문서로 바꿉니다.
  factory EditorText.plain(String text) {
    final lines = text.trim().isEmpty ? const [''] : text.split('\n');
    return EditorText(
      doc: jsonEncode({
        'type': 'doc',
        'content': [
          for (final line in lines)
            {
              'type': 'paragraph',
              if (line.isNotEmpty)
                'content': [
                  {'type': 'text', 'text': line}
                ],
            },
        ],
      }),
      text: text,
    );
  }

  final String doc;
  final String text;

  /// 서식 없는 문단뿐인지(글자만 남겨도 잃는 것이 없음).
  bool get plain {
    bool simple(Object? node) =>
        node is Map &&
        const {'doc', 'paragraph', 'text', 'hardBreak'}
            .contains(node['type']) &&
        ((node['marks'] as List?) ?? const []).isEmpty &&
        (node['attrs'] as Map?)?['textAlign'] == null &&
        ((node['content'] as List?) ?? const []).every(simple);
    return simple(jsonDecode(doc));
  }

  /// 간단히 쓰기로 바꿀 때 남는 글자(사진·동영상 자리는 뺌, 사진 설명은 남김).
  String get lettersOnly => text
      .split('\n')
      .where((line) => line != '[이미지]' && line != '[동영상]')
      .map((line) => line.startsWith('[이미지] ') ? line.substring(6) : line)
      .join('\n')
      .trim();
}
