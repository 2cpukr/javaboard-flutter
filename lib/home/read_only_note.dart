import 'package:flutter/material.dart';

/// 관리자가 사이트를 읽기 전용으로 둔 동안 첫 화면 맨 위의 안내. [reason]은 관리자가 적은 까닭.
class ReadOnlyNote extends StatelessWidget {
  const ReadOnlyNote(this.reason, {super.key});

  final String reason;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            border: Border.all(color: const Color(0xFFFDE68A)),
            borderRadius: BorderRadius.circular(8)),
        child: Text.rich(TextSpan(
            style: const TextStyle(
                color: Color(0xFF92400E), fontSize: 14, height: 1.45),
            children: [
              const TextSpan(
                  text: '지금은 읽기만 할 수 있습니다.',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              if (reason.isNotEmpty) TextSpan(text: ' $reason'),
            ])),
      );
}
