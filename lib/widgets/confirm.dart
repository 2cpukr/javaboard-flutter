import 'package:flutter/material.dart';

/// 예/아니오를 묻습니다. [action]은 확인 버튼 글자.
Future<bool> confirm(BuildContext context, String question,
        {String action = '삭제', String keep = '취소'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(keep)),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action)),
        ],
      ),
    ) ==
    true;
