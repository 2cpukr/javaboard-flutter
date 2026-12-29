import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/feed_row.dart';
import '../widgets/place_mark.dart';
import 'member_models.dart';
import 'member_name.dart';

/// 순위의 한 줄: 등수, 이름(누르면 회원 메뉴), 점수. 내 줄은 옅은 바탕으로 찾기 쉽게.
/// [place]는 서버가 준 `{rank, name, key, icon}`.
class PlaceRow extends StatelessWidget {
  const PlaceRow(this.place,
      {super.key,
      required this.score,
      required this.session,
      this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4)});

  final Map<String, dynamic> place;
  final String score;
  final Session session;
  final EdgeInsets padding;

  static Widget name(Map<String, dynamic> place, Session session,
          {bool strong = false}) =>
      Align(
        alignment: Alignment.centerLeft,
        child: MemberName(
            Author(
                name: '${place['name'] ?? ''}',
                key: place['key'] as String?,
                icon: place['icon'] as String?),
            api: session.api,
            signedIn: session.signedIn,
            session: session,
            style:
                strong ? const TextStyle(fontWeight: FontWeight.w700) : null),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rank = (place['rank'] as num).toInt();
    final medal = PlaceMark.medal(rank);
    return Container(
      color: place['name'] == session.nickname
          ? ArticleTile.faintTone(context)
          : null,
      constraints: const BoxConstraints(minHeight: 38),
      padding: padding,
      child: Row(children: [
        PlaceMark(rank),
        const SizedBox(width: 10),
        Expanded(child: name(place, session, strong: medal)),
        Text(score,
            style: theme.textTheme.bodyMedium?.copyWith(
                color: medal ? null : theme.colorScheme.onSurfaceVariant,
                fontWeight: medal ? FontWeight.w700 : null)),
      ]),
    );
  }
}
