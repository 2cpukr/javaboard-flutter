import 'package:flutter/material.dart';

import '../member/member_blocks.dart' show commas;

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

/// 검색 결과의 맨 끝: 사이트가 정한 최대 수([results])까지만 보인다는 안내(웹과 같은 글과 색).
class SearchStopped extends StatelessWidget {
  const SearchStopped(this.results, {super.key});

  final int results;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      width: double.infinity,
      decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(8)),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: Color(0xFF92400E), height: 1.5),
        textAlign: TextAlign.center,
        child: Column(children: [
          Text('검색은 ${commas(results)}개까지만 볼 수 있습니다.',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const Text('찾는 글이 없으면 낱말을 더 자세히 적어 보고, 그래도 없으면 관리자에게 문의해 주세요.'),
        ]),
      ),
    );
  }
}
