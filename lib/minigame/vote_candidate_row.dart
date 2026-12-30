import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import '../widgets/faint_color.dart';
import '../widgets/place_mark.dart';
import '../widgets/word_text.dart';
import 'vote_models.dart';

/// 올라온 vs 한 줄: 순위, 두 말, 올린 회원과 할 수 있는 일, 오른쪽 끝에 추천.
class VoteCandidateRow extends StatelessWidget {
  const VoteCandidateRow(this.row,
      {super.key,
      required this.api,
      required this.missed,
      this.onRecommend,
      this.onEdit,
      this.onDelete,
      this.onReport});

  final VoteCandidate row;
  final ApiClient api;

  /// 미진행 목록의 줄: 추천한 수만 보입니다.
  final bool missed;
  final VoidCallback? onRecommend;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final faint =
        theme.textTheme.bodySmall?.copyWith(color: faintTextColor(context));
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        SizedBox(
          width: missed ? 44 : 28,
          child: row.day != null
              ? Text(row.day!, style: faint)
              : row.rank > 0
                  ? PlaceMark(row.rank)
                  : const SizedBox.shrink(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            WordText(row.words,
                lead: row.closed
                    ? const Padding(
                        padding: EdgeInsets.only(right: 4),
                        child: Icon(Icons.lock_outline,
                            size: 16, semanticLabel: '비밀로 닫힘'),
                      )
                    : null,
                style: theme.textTheme.bodyLarge),
            VoteLine(
                row.author,
                [
                  if (onEdit != null) ('수정', '${row.words} 수정', onEdit!),
                  if (onDelete != null) ('삭제', '${row.words} 삭제', onDelete!),
                  if (onReport != null) ('신고', '${row.words} 신고', onReport!),
                ],
                next: row.next),
            if (row.photos.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(children: [
                  for (final (side, name) in [('A', row.a), ('B', row.b)])
                    SizedBox.square(
                      dimension: 50,
                      child: switch (row.photos[side]) {
                        null => null,
                        final photo => Padding(
                            padding: const EdgeInsets.only(right: 2, bottom: 2),
                            child: _Thumb(photo, api: api, label: '$name 사진')),
                      },
                    ),
                ]),
              ),
          ]),
        ),
        const SizedBox(width: 8),
        missed
            ? Text('추천 ${row.recommends}', style: faint)
            : _Recommend(row, onPressed: onRecommend),
      ]),
    );
  }
}

/// 이름 뒤에 누르는 작은 말들. 글은 작아도 누르는 자리는 손가락만큼 둡니다.
class VoteLine extends StatelessWidget {
  const VoteLine(this.author, this.acts, {super.key, this.next = false});

  final String author;

  /// (글자, 낭독기가 읽을 말, 할 일)
  final List<(String, String, VoidCallback)> acts;

  /// 다음에 걸릴 vs.
  final bool next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final faint =
        theme.textTheme.bodySmall?.copyWith(color: faintTextColor(context));
    return Wrap(children: [
      if (author.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 8),
          child: Text(author, style: faint),
        ),
      if (next)
        Padding(
          padding: const EdgeInsets.only(right: 6, bottom: 8),
          child: Text('다음',
              style: faint?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600)),
        ),
      for (final (word, about, act) in acts)
        Semantics(
          button: true,
          label: about,
          excludeSemantics: true,
          onTap: act,
          child: InkWell(
            onTap: act,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              child: Align(
                alignment: Alignment.topCenter,
                widthFactor: 1,
                heightFactor: 1,
                child: Text(word, style: faint),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb(this.photo, {required this.api, required this.label});

  final VotePhoto photo;
  final ApiClient api;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        onTapHint: '크게 보기',
        child: InkWell(
          onTap: () => showPhoto(context, api, photo.url, label),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: AuthImage(photo.small, api: api, label: label, cover: true),
          ),
        ),
      );
}

/// 글의 추천과 같은 엄지와 "추천 12". 추천한 뒤에는 엄지가 채워지고, 내 것은 테두리 없이 수만 보입니다.
class _Recommend extends StatelessWidget {
  const _Recommend(this.row, {this.onPressed});

  final VoteCandidate row;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final own = row.mine || row.closed;
    final on = row.recommended;
    final ink = on ? colors.primary : colors.onSurfaceVariant;
    final box = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            border: Border.all(
                color: own
                    ? Colors.transparent
                    : on
                        ? colors.primary
                        : colors.outlineVariant),
            borderRadius: BorderRadius.circular(8)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(on ? Icons.thumb_up : Icons.thumb_up_outlined,
              size: 18, color: ink),
          const SizedBox(width: 6),
          Text('추천 ${row.recommends}',
              style: TextStyle(
                  color: ink, fontWeight: on ? FontWeight.w700 : null)),
        ]),
      ),
    );
    final about = '${row.words} 추천 ${row.recommends}';
    if (own) {
      return Semantics(
          label: about,
          excludeSemantics: true,
          child: IntrinsicWidth(child: box));
    }
    return Semantics(
      button: true,
      toggled: on,
      label: about,
      excludeSemantics: true,
      onTap: onPressed,
      child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(8),
          child: IntrinsicWidth(child: box)),
    );
  }
}
