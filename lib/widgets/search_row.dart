import 'package:flutter/material.dart';

/// 머리줄의 돋보기 버튼. 누르면 [SearchRow]를 펴고, 다시 누르면 접습니다.
class SearchToggle extends StatelessWidget {
  const SearchToggle({super.key, required this.open, required this.onPressed});

  final bool open;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: open ? '검색 닫기' : '검색',
        icon: Icon(open ? Icons.search_off : Icons.search),
        onPressed: onPressed,
      );
}

/// 머리줄 아래에 펴는 찾기 줄(높이 [height]): 찾을 곳([fields], 있으면), 찾을 말, 찾기 버튼.
class SearchRow extends StatelessWidget {
  const SearchRow({
    super.key,
    required this.controller,
    required this.onFind,
    this.hint = '검색어',
    this.fields = const [],
    this.field,
    this.onField,
  });

  static const height = 56.0;

  final TextEditingController controller;
  final VoidCallback onFind;
  final String hint;

  /// 찾을 곳(값, 이름)과 지금 고른 값.
  final List<(String, String)> fields;
  final String? field;
  final ValueChanged<String>? onField;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
        child: Row(children: [
          if (fields.isNotEmpty) ...[
            DropdownButton<String>(
              value: field,
              underline: const SizedBox.shrink(),
              items: [
                for (final (value, name) in fields)
                  DropdownMenuItem(value: value, child: Text(name)),
              ],
              onChanged: (value) {
                if (value != null) onField?.call(value);
              },
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(hintText: hint, isDense: true),
              onSubmitted: (_) => onFind(),
            ),
          ),
          IconButton(
              tooltip: '찾기', icon: const Icon(Icons.search), onPressed: onFind),
        ]),
      );
}
