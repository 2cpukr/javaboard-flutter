import 'package:flutter/material.dart';

/// 회원이 목록에 켜 둔 체크 버튼. 서버가 회원별로 기억해 웹과 함께 씁니다(서버 javaboard 0.7.57부터).
class ListChoice {
  const ListChoice({this.state, this.general = false});

  factory ListChoice.from(Map<dynamic, dynamic> json) => ListChoice(
      state: json['state'] as String?, general: json['general'] == true);

  /// 이 상태의 글만(중고장터의 판매중). 없으면 null.
  final String? state;

  /// 일반판매: 판매자 그룹이 아닌 회원의 글만.
  final bool general;

  bool get any => state != null || general;

  Map<String, dynamic> toJson() => {'state': state, 'general': general};
}

/// 목록 바로 위의 체크 버튼 하나("일반판매", "판매중만").
class ListCheck extends StatelessWidget {
  const ListCheck(this.label,
      {super.key, required this.on, required this.onPressed});

  final String label;
  final bool on;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = on ? colors.primary : colors.onSurfaceVariant;
    return Semantics(
      checked: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(minHeight: kMinInteractiveDimension),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(on ? Icons.check_box : Icons.check_box_outline_blank,
                  size: 20, color: color),
              const SizedBox(width: 6),
              Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: color)),
            ]),
          ),
        ),
      ),
    );
  }
}
