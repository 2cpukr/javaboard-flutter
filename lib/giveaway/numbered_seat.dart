import 'package:flutter/material.dart';

/// 번호 자리 하나: 위에 닉네임(아이콘이 있는 회원은 [icon]), 아래에 번호(사다리의 시작 자리, 선착순의 자리). 빈 자리는 [onChoose]가 있으면
/// 눌러 고릅니다.
class NumberedSeat extends StatelessWidget {
  const NumberedSeat(this.index,
      {super.key,
      this.name,
      this.icon,
      this.mine = false,
      this.chosen = false,
      this.onChoose});

  /// 0부터(보이는 번호는 1부터).
  final int index;

  /// 자리를 가진 회원의 닉네임. 비었으면 null.
  final String? name;

  /// 닉네임 대신 보일 아이콘. 없으면 null(읽어 주는 이름은 [name]).
  final Widget? icon;
  final bool mine;
  final bool chosen;
  final ValueChanged<int>? onChoose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final choose = onChoose;
    final seat = Column(mainAxisSize: MainAxisSize.min, children: [
      SizedBox(
        height: 18,
        child: icon ??
            Text(name ?? '',
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                    color: mine ? colors.primary : null,
                    fontWeight: mine ? FontWeight.w700 : null)),
      ),
      Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: mine
              ? colors.primary
              : chosen
                  ? colors.primaryContainer
                  : name != null
                      ? colors.surfaceContainerHighest
                      : null,
          border: Border.all(
              color: mine || choose != null
                  ? colors.primary
                  : colors.outlineVariant,
              width: chosen ? 3 : 2),
        ),
        child: Text('${index + 1}',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: mine
                    ? colors.onPrimary
                    : chosen
                        ? colors.onPrimaryContainer
                        : choose != null
                            ? colors.primary
                            : colors.onSurfaceVariant)),
      ),
    ]);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '${index + 1}번 자리${name == null ? '' : ', $name'}${mine ? ', 내 자리' : ''}',
      inMutuallyExclusiveGroup: choose != null ? true : null,
      checked: choose != null ? chosen : null,
      onTap: choose == null ? null : () => choose(index),
      child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: choose == null ? null : () => choose(index),
          child: seat),
    );
  }
}
