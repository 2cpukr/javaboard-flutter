import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../member/member_models.dart';
import '../member/member_name.dart';

/// 추첨에서 회원 하나: 글쓴이 이름처럼 닉네임 아이콘이 있으면 아이콘으로 보입니다(웹과 같음). 누르는 곳이 아닙니다.
/// [member]는 서버가 준 `{name, icon}`. [besideIcon]이면 아이콘과 닉네임을 함께 보입니다.
class GiveawayMember extends StatelessWidget {
  const GiveawayMember(this.member,
      {super.key, required this.api, this.besideIcon = false, this.style});

  final Map<String, dynamic> member;
  final ApiClient api;
  final bool besideIcon;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => MemberName(
      Author(name: '${member['name'] ?? ''}', icon: member['icon'] as String?),
      api: api,
      signedIn: false,
      besideIcon: besideIcon,
      style: style);
}
