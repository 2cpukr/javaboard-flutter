import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'profile_dialog.dart';

/// 글쓴이 이름. 닉네임 아이콘이 있으면 이름 대신 아이콘을 보여 줍니다(웹과 같음).
/// 아이콘 그림은 2배 크기로 오므로 높이 20으로 그립니다.
/// 프로필을 볼 수 있는 글쓴이는 누르면 프로필 팝업이 뜹니다.
class MemberName extends StatelessWidget {
  const MemberName(this.author, {super.key, required this.api, this.style});

  static const iconHeight = 20.0;

  final Author author;
  final ApiClient api;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = Text(author.name, style: style);
    final Widget label = author.icon == null
        ? text
        : Tooltip(
            message: author.name,
            child: Semantics(
              label: author.name,
              image: true,
              child: Image.network(
                api.resolve(author.icon!),
                height: iconHeight,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => text,
              ),
            ),
          );
    if (!author.profile || author.key == null) return label;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => showProfileDialog(context, api, author),
      child: Semantics(button: true, hint: '프로필 보기', child: label),
    );
  }
}
