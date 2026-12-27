import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';

/// 지금 차단할 수 있는지(GET /api/v1/messages/blocks/allowed, 웹의 차단 규칙과 같음).
class BlockCheck {
  const BlockCheck(
      {required this.enabled,
      required this.allowed,
      this.cost = 0,
      this.rules = const []});

  factory BlockCheck.from(Map<String, dynamic> json) => BlockCheck(
        enabled: json['enabled'] != false,
        allowed: json['allowed'] == true,
        cost: (json['cost'] as num?)?.toInt() ?? 0,
        rules: ((json['rules'] as List?) ?? const []).cast<String>(),
      );

  /// 차단 기능이 꺼졌을 때(이미 차단한 회원은 풀 수만 있음).
  static const off = BlockCheck(enabled: false, allowed: false);

  /// 회원 차단이 켜져 있는지(관리자 설정).
  final bool enabled;

  /// 지금 차단 조건을 채우는지([member]를 물었으면 그 회원도 따짐).
  final bool allowed;

  /// 한 명을 차단할 때 빠지는 포인트(0이면 없음).
  final int cost;

  /// 켜진 차단 규칙 문구(차단 관리 화면에 그대로 보임).
  final List<String> rules;

  /// 차단 기능이 꺼졌으면 묻지 않고 [off]를 줍니다. 묻다가 실패해도 [off](차단 버튼을 숨김).
  static Future<BlockCheck> load(Session session, {String? member}) async {
    if (!session.memberBlocks) return off;
    try {
      final query =
          member == null ? '' : '?member=${Uri.encodeQueryComponent(member)}';
      return BlockCheck.from(
          await session.api.get('/api/v1/messages/blocks/allowed$query')
              as Map<String, dynamic>);
    } catch (_) {
      return off;
    }
  }
}

/// 1,000처럼 세 자리마다 쉼표.
String commas(num value) => value
    .toInt()
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');

/// 차단해도 되는지 묻습니다(포인트가 빠지면 그 점수도 알림).
Future<bool> confirmBlock(BuildContext context, String name, int cost) =>
    confirm(
        context,
        '$name님을 차단할까요? 서로 쪽지를 보낼 수 없고 글·댓글 내용이 가려집니다.'
        '${cost > 0 ? ' 포인트 ${commas(cost)}점이 빠집니다.' : ''}',
        action: '차단');
