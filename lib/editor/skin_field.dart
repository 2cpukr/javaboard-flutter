import 'package:flutter/material.dart';

import '../board/feed_row.dart';
import '../widgets/note_button.dart';
import '../widgets/required_mark.dart';

/// 글쓰기에서 스킨이 받는 칸 하나(`BoardInfo.fields`): 고르는 칸, 날짜, 숫자, 글자. 이름은 테두리 있는 칸 안에,
/// 단위(P)는 칸 뒤에, 설명은 물음표에 둡니다.
class SkinFieldInput extends StatelessWidget {
  const SkinFieldInput(this.field, this.controller, {super.key});

  final Map<String, dynamic> field;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final name = '${field['label']}';
    final unit = field['unit'] as String?;
    final note = field['note'] as String?;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 8, note == null ? 16 : 4, 8),
      child: Row(children: [
        Expanded(flex: 2, child: _box(context, name)),
        if (unit != null)
          Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(unit, style: ArticleTile.metaStyle(context))),
        if (note != null) ...[
          const Spacer(),
          NoteButton(about: name, note: note),
        ],
      ]),
    );
  }

  Widget _box(BuildContext context, String name) {
    final required = field['required'] == true;
    InputDecoration box({String? hint, Widget? end}) => InputDecoration(
          isDense: true,
          label: required ? RequiredLabel(name) : Text(name),
          hintText: hint,
          counterText: '',
          suffixIcon: end,
          border: const OutlineInputBorder(),
        );
    final choices = ((field['choices'] as List?) ?? const []).cast<String>();
    if (choices.isNotEmpty) {
      return DropdownButtonFormField<String>(
        initialValue:
            choices.contains(controller.text) ? controller.text : null,
        decoration: box(),
        items: [
          if (!required)
            const DropdownMenuItem(value: '', child: Text('선택 안 함')),
          for (final choice in choices)
            DropdownMenuItem(value: choice, child: Text(choice)),
        ],
        onChanged: (v) => controller.text = v ?? '',
      );
    }
    if (field['kind'] == 'DATE') {
      return TextField(
        controller: controller,
        readOnly: true,
        decoration:
            box(hint: '날짜를 고르세요', end: const Icon(Icons.calendar_today)),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(controller.text) ?? now,
            firstDate: DateTime(now.year - 1),
            lastDate: DateTime(now.year + 5),
          );
          if (picked != null) {
            controller.text = picked.toIso8601String().substring(0, 10);
          }
        },
      );
    }
    final number = field['kind'] == 'NUMBER';
    return TextField(
      controller: controller,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      maxLength: number ? null : (field['maxLength'] as num?)?.toInt(),
      decoration: box(hint: field['example'] as String?),
    );
  }
}
