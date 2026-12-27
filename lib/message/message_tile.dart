import 'package:flutter/material.dart';

import '../board/feed_row.dart';
import '../board/read_mark.dart';

/// 쪽지함의 한 줄(글·알림 목록과 같은 두 줄): 위 줄은 제목, 아래 줄은 상대와 시각.
/// 안 읽은 쪽지는 굵은 제목과 N, 보낸 쪽지는 상대가 아직 안 읽은 것만 "안 읽음"(웹과 같음).
class MessageTile extends StatelessWidget {
  const MessageTile(
    this.message, {
    super.key,
    required this.inKept,
    required this.onTap,
    required this.onLongPress,
    this.picked,
  });

  /// GET /api/v1/messages의 rows 한 줄.
  final Map<String, dynamic> message;

  /// 보관함의 줄인지. 받은 것과 보낸 것이 섞여 있어 보낸 것을 알립니다.
  final bool inKept;

  /// 골랐는지. 고르는 중이 아니면 null.
  final bool? picked;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final received = message['received'] == true;
    final read = message['readAt'] != null;
    final unread = received && !read;
    final photos = message['photos'] == true;
    final site = message['fromSite'] == true ? '[사이트] ' : '';
    return MergeSemantics(
      child: Material(
        color: picked == true
            ? ArticleTile.faintTone(context)
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: EdgeInsets.fromLTRB(picked == null ? 16 : 6, 9, 16, 9),
            child: Row(children: [
              // 줄 어디를 눌러도 고르므로 작게 두어, 고르기를 시작해도 줄 높이가 그대로입니다.
              if (picked != null)
                Checkbox(
                    value: picked,
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onChanged: (_) => onTap()),
              Expanded(
                child: TwoLines(
                  '${message['title'] ?? ''}',
                  strong: unread,
                  mark: unread || photos
                      ? Row(mainAxisSize: MainAxisSize.min, children: [
                          if (photos)
                            Icon(Icons.attach_file,
                                size: 14,
                                semanticLabel: '사진 있음',
                                color: Theme.of(context).colorScheme.outline),
                          if (unread) const NewMark('N', label: '안 읽음'),
                        ])
                      : null,
                  meta: [
                    '$site${message['counterpart'] ?? ''}',
                    '${message['sentAt'] ?? ''}',
                    if (inKept && !received) '보냄',
                    if (!received && !read) '안 읽음',
                    if (message['kept'] == true && !inKept) '보관',
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
