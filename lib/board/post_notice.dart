import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/linked_text.dart';
import 'board_models.dart';
import 'rich_body.dart';

/// 게시판 안내문을 글마다 본문 위나 아래에 보이는 상자.
class PostNoticeBox extends StatelessWidget {
  const PostNoticeBox(this.notice, {super.key, required this.api});

  final PostNotice notice;
  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: _NoticeText(notice, api),
    );
  }
}

/// 게시판 안내문을 글을 쓰는 화면 맨 위에 보이는 띠. 길면 [lines]줄 높이까지만 차지하고 그 안에서 내려 봅니다.
class PostNoticeBand extends StatelessWidget {
  const PostNoticeBand(this.notice,
      {super.key, required this.api, this.lines = 6});

  final PostNotice notice;
  final ApiClient api;
  final int lines;

  static const _padding = EdgeInsets.symmetric(horizontal: 16, vertical: 10);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      // 글자를 키운 폰에서도 이 높이 그대로라 제목과 본문 칸이 밀려나지 않습니다.
      constraints: BoxConstraints(
          maxHeight: lines * _NoticeText.lineHeight + _padding.vertical + 1),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        border: Border(bottom: BorderSide(color: colors.outlineVariant)),
      ),
      child: SingleChildScrollView(
          primary: false, padding: _padding, child: _NoticeText(notice, api)),
    );
  }
}

class _NoticeText extends StatelessWidget {
  const _NoticeText(this.notice, this.api);

  final PostNotice notice;
  final ApiClient api;

  /// 글자를 키우지 않은 폰의 한 줄 높이.
  static const lineHeight = 21.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodyMedium?.copyWith(
        height: lineHeight / 14, color: theme.colorScheme.onSurfaceVariant);
    return Semantics(
      container: true,
      label: '게시판 안내',
      child: switch (notice.html) {
        final html? => RichBody(html, api: api, style: style),
        null => LinkedText(notice.parts, style: style),
      },
    );
  }
}
