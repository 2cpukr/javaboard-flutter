import 'package:flutter/material.dart';

/// 목록 위에서 하나를 고르는 단추 줄(글의 분류, 내 글의 게시판과 거래 상태). 많으면 옆으로 밉니다.
/// 값이 null인 것이 "전체"입니다.
class PickChips<T extends Object> extends StatelessWidget {
  const PickChips(
      {super.key,
      required this.choices,
      required this.picked,
      required this.onPick});

  final List<(T?, String)> choices;
  final T? picked;
  final ValueChanged<T?> onPick;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            for (final (value, name) in choices) _chip(context, value, name),
          ]),
        ),
      );

  Widget _chip(BuildContext context, T? value, String name) {
    final colors = Theme.of(context).colorScheme;
    final on = picked == value;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(name),
        selected: on,
        showCheckmark: false,
        shape: const StadiumBorder(),
        side: BorderSide(
            color: on ? colors.secondaryContainer : colors.outlineVariant),
        selectedColor: colors.secondaryContainer,
        labelStyle: TextStyle(
            color: on ? colors.onSecondaryContainer : colors.onSurfaceVariant),
        onSelected: (_) => onPick(value),
      ),
    );
  }
}
