/// 알림 한 줄(GET /api/v1/notifications).
class AppNotification {
  const AppNotification({
    required this.id,
    this.type = '',
    required this.label,
    required this.actor,
    required this.sentence,
    required this.post,
    required this.summary,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.from(Map<String, dynamic> json) => AppNotification(
        id: (json['id'] as num).toInt(),
        type: (json['type'] as String?) ?? '',
        label: (json['label'] as String?) ?? '',
        actor: (json['actor'] as String?) ?? '',
        sentence: (json['sentence'] as String?) ?? '',
        post: (json['post'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        read: json['read'] == true,
        createdAt: (json['createdAt'] as String?) ?? '',
      );

  final int id;

  /// 알림 종류(COMMENT, MESSAGE 등)와 그 이름(댓글, 쪽지 등).
  final String type;
  final String label;

  /// 누가(닉네임) 무엇을 했는지(sentence), 어느 글에(post) 또는 어떤 내용인지(summary).
  final String actor;
  final String sentence;
  final String post;
  final String summary;
  final bool read;
  final String createdAt;
}
