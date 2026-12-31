import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/toast.dart';
import 'article_models.dart';
import 'word_box.dart';

/// 글 아래 추천·비추천 버튼(다른 버튼처럼 네모 칸의 이름, 수는 제목 아래, 웹과 같은 규칙: 같은 것을 다시 누르면 취소, 다른 것이면 바꿈).
///
/// 보낸 요청의 답이 올 때까지 두 버튼을 잠가 연타해도 한 번씩만 갑니다. 답의 상태로 다시 그리고 [onChanged]로
/// 알리며 문구는 아래 알림으로. 다른 요청이 먼저 처리돼 거절(409)되면 글을 다시 읽어 지금 상태를 보입니다.
/// 로그인하지 않았으면 누를 수 없습니다. 내 글에는 두지 않습니다.
class VoteButtons extends StatefulWidget {
  const VoteButtons({
    super.key,
    required this.api,
    required this.articlePath,
    required this.votes,
    required this.onChanged,
  });

  final ApiClient api;

  /// 글 주소(/api/v1/boards/{code}/articles/{id}).
  final String articlePath;
  final ArticleVotes votes;

  /// 답으로 받은 지금 상태(제목 아래의 수를 맞춤).
  final ValueChanged<ArticleVotes> onChanged;

  @override
  State<VoteButtons> createState() => _VoteButtonsState();
}

class _VoteButtonsState extends State<VoteButtons> {
  late ArticleVotes _votes = widget.votes;
  bool _busy = false;

  @override
  void didUpdateWidget(VoteButtons old) {
    super.didUpdateWidget(old);
    if (old.votes != widget.votes) _votes = widget.votes;
  }

  Future<void> _vote(String type) async {
    if (_busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // 답을 못 받고 다시 눌러도 추천이 취소되지 않게, 누르면 바뀌는 POST 대신 정한 상태를 보냅니다.
      final path = '${widget.articlePath}/vote';
      final json = await (_votes.mine == type
          ? widget.api.delete(path)
          : widget.api.put(path, {'type': type})) as Map<String, dynamic>;
      final state = json['state'];
      if (!mounted) return;
      _show(state);
      _say(messenger, json['message'] as String?);
    } on ApiException catch (e) {
      _say(messenger, e.message);
      if (e.statusCode == 409) await _reload();
    } catch (_) {
      _say(messenger, '추천을 보내지 못했습니다. 잠시 후 다시 시도하세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reload() async {
    try {
      final json =
          await widget.api.get(widget.articlePath) as Map<String, dynamic>;
      if (mounted) _show(json['votes']);
    } catch (_) {
      // 다음에 글을 열 때 맞춰집니다.
    }
  }

  void _show(Object? state) {
    if (state is! Map<String, dynamic>) return;
    setState(() => _votes = ArticleVotes.from(state));
    widget.onChanged(_votes);
  }

  void _say(ScaffoldMessengerState messenger, String? message) {
    if (message == null || message.isEmpty) return;
    toastOn(messenger, TextSpan(text: message));
  }

  Widget _button(String type, String label) => WordBox(label,
      pressed: _votes.mine == type,
      onTap: _votes.canVote && !_busy ? () => _vote(type) : null);

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_votes.recommend) _button('UP', '추천'),
          if (_votes.disrecommend) _button('DOWN', '비추천'),
        ],
      );
}
