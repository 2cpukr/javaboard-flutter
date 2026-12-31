import 'package:flutter/material.dart';

/// 작은 네모 칸에 이름을 적은 버튼(웹의 `.word-box`와 같음): 글 아래의 "수정"·"댓글 닫기", 댓글의 "댓글". 그림만으로는
/// 뜻을 알기 어려워 이름을 보입니다. 두 낱말이면 두 줄로 적고, [low]는 댓글 줄에 두는 한 줄 높이입니다.
class WordBox extends StatelessWidget {
  const WordBox(this.word,
      {super.key, required this.onTap, this.low = false, this.pressed});

  final String word;
  final VoidCallback? onTap;
  final bool low;

  /// 눌러 둔 것인지(추천). 누르고 말고가 없는 버튼은 null.
  final bool? pressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final twoLines = word.length > 3;
    return Semantics(
      button: true,
      label: word,
      enabled: onTap != null,
      selected: pressed,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Container(
                constraints: BoxConstraints(
                    minWidth: low ? 0 : 36, minHeight: low ? 28 : 36),
                padding: low
                    ? const EdgeInsets.symmetric(horizontal: 7)
                    : const EdgeInsets.all(2),
                decoration: BoxDecoration(
                    border: Border.all(
                        color: pressed == true
                            ? colors.primary
                            : colors.outlineVariant),
                    borderRadius: BorderRadius.circular(5)),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(_lines(word),
                      textAlign: TextAlign.center,
                      softWrap: false,
                      style: TextStyle(
                          fontSize: twoLines ? 12 : 13,
                          height: 1.15,
                          letterSpacing: -0.2,
                          fontWeight: pressed == true ? FontWeight.w700 : null,
                          color: pressed == true
                              ? colors.primary
                              : colors.onSurfaceVariant)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "댓글 닫기"는 띄어 쓴 데서, "비밀글로"는 가운데에서 나눕니다.
  static String _lines(String word) {
    if (word.contains(' ')) return word.replaceFirst(' ', '\n');
    return word.length > 3
        ? '${word.substring(0, 2)}\n${word.substring(2)}'
        : word;
  }
}
