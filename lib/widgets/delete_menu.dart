import 'package:flutter/material.dart';

/// 글·댓글의 "⋮" 메뉴(지금은 삭제 하나). 지울 수 있을 때만 보입니다.
/// 게시판 관리자가 남의 것을 지울 때는 확인 창에 그렇게 적습니다.
class DeleteMenu extends StatelessWidget {
  const DeleteMenu({
    super.key,
    required this.what,
    required this.asManager,
    required this.onDelete,
    this.small = false,
  });

  /// "글" 또는 "댓글".
  final String what;

  /// 내 것이 아닌데 게시판 관리자로 지움.
  final bool asManager;
  final Future<void> Function() onDelete;
  final bool small;

  Future<void> _confirm(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$what 삭제'),
        content: Text(asManager
            ? '게시판 관리자 권한으로 다른 회원의 $what을(를) 삭제합니다.'
            : '이 $what을(를) 삭제할까요?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('삭제')),
        ],
      ),
    );
    if (ok == true) await onDelete();
  }

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: '$what 메뉴',
      icon: Icon(Icons.more_vert, size: small ? 18 : null),
      padding: small ? EdgeInsets.zero : const EdgeInsets.all(8),
      constraints: const BoxConstraints(minWidth: 120),
      onSelected: (_) => _confirm(context),
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'delete',
          child: Text(asManager ? '삭제(게시판 관리자)' : '삭제'),
        ),
      ],
    );
  }
}
