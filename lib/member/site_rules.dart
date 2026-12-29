import 'package:flutter/material.dart';

import 'member_models.dart';

/// 댓글 봇의 이름을 눌렀을 때: 회원 메뉴 자리에 봇이 어떻게 움직이는지 한 문장씩(웹과 같음).
Future<void> showSiteRules(BuildContext context, Author author) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(author.name, style: theme.textTheme.titleMedium),
                for (final rule in author.rules)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(rule, style: theme.textTheme.bodyMedium),
                  ),
              ],
            ),
          ),
        );
      },
    );
