import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import '../widgets/faint_color.dart';
import 'vote_candidate_row.dart';
import 'vote_models.dart';

/// 지금 걸린 vs: 고르기 전에는 두 버튼, 고른 뒤에는 같은 자리에 몫을 채운 결과. 사진은 자기 쪽 아래에.
class VoteTodayBox extends StatelessWidget {
  const VoteTodayBox(this.today,
      {super.key, required this.api, this.onVote, this.onReport});

  final VoteToday today;
  final ApiClient api;
  final void Function(String side)? onVote;

  /// 신고할 수 없으면 null.
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final faint =
        theme.textTheme.bodySmall?.copyWith(color: faintTextColor(context));
    final shown = today.a != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(today.term,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600)),
        ),
        if (today.done && today.total != null)
          Text('${today.total}명', style: faint),
      ]),
      if (today.author != null || onReport != null)
        VoteLine(today.author ?? '', [
          if (onReport != null) ('신고', '지금 걸린 vs 신고', onReport!),
        ]),
      const SizedBox(height: 10),
      if (!shown)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text('비밀로 닫힌 vs입니다.', textAlign: TextAlign.center),
        )
      else
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _side(context, 'A', today.a!)),
            const SizedBox(width: 8),
            Expanded(child: _side(context, 'B', today.b!)),
          ]),
        ),
      if (shown && today.photos.isNotEmpty) ...[
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _photo('A', today.a!)),
          const SizedBox(width: 8),
          Expanded(child: _photo('B', today.b!)),
        ]),
      ],
    ]);
  }

  /// 한 장뿐이어도 자기 쪽에만 둡니다(웹과 같음).
  Widget _photo(String side, String name) => switch (today.photos[side]) {
        null => const SizedBox.shrink(),
        final photo => ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: AspectRatio(
                aspectRatio: 4 / 3,
                child: TapPhoto(photo.url,
                    api: api, label: '$name 사진', cover: true)),
          ),
      };

  Widget _side(BuildContext context, String side, String name) {
    final colors = Theme.of(context).colorScheme;
    final mine = today.mine == side;
    final percent = today.percent[side]!;
    final style = Theme.of(context).textTheme.bodyLarge?.copyWith(
        color: mine ? colors.primary : colors.onSurface,
        fontWeight: mine ? FontWeight.w700 : null);
    final box = Container(
      constraints: const BoxConstraints(minHeight: 48),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
          border:
              Border.all(color: mine ? colors.primary : colors.outlineVariant),
          borderRadius: BorderRadius.circular(8)),
      child: Stack(alignment: Alignment.center, children: [
        if (today.done)
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percent / 100,
              child: ColoredBox(
                  color: mine
                      ? colors.primaryContainer
                      : colors.surfaceContainerHigh),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: today.done
              ? Row(children: [
                  Expanded(child: Text(name, style: style)),
                  const SizedBox(width: 6),
                  Text('$percent%', style: style),
                ])
              : Text(name, textAlign: TextAlign.center, style: style),
        ),
      ]),
    );
    if (today.done) {
      return Semantics(
          label: '$name $percent%${mine ? ' (내가 고른 것)' : ''}',
          excludeSemantics: true,
          child: box);
    }
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onVote == null ? null : () => onVote!(side),
        borderRadius: BorderRadius.circular(8),
        child: box,
      ),
    );
  }
}
