import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/faint_color.dart';
import '../widgets/toast.dart';
import 'article_models.dart';

/// 글 아래 추천·비추천 버튼(웹과 같은 규칙: 같은 것을 다시 누르면 취소, 다른 것이면 바꿈).
///
/// 보낸 요청의 답이 올 때까지 두 버튼을 잠가 연타해도 한 번씩만 갑니다. 답의 상태(수, 내가 누른 것)로
/// 다시 그리고 문구는 아래 알림으로. 다른 요청이 먼저 처리돼 거절(409)되면 글을 다시 읽어 지금 상태를 보입니다.
/// 로그인하지 않았으면 누를 수 없고, 내 글([mine])이면 버튼 대신 "추천 3 비추천 0"을 글자로 보입니다.
class VoteButtons extends StatefulWidget {
  const VoteButtons({
    super.key,
    required this.api,
    required this.articlePath,
    required this.votes,
    this.mine = false,
  });

  final ApiClient api;

  /// 글 주소(/api/v1/boards/{code}/articles/{id}).
  final String articlePath;
  final ArticleVotes votes;
  final bool mine;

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
      if (state is Map<String, dynamic>) {
        setState(() => _votes = ArticleVotes.from(state));
      }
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
      final votes = json['votes'];
      if (mounted && votes is Map<String, dynamic>) {
        setState(() => _votes = ArticleVotes.from(votes));
      }
    } catch (_) {
      // 다음에 글을 열 때 맞춰집니다.
    }
  }

  void _say(ScaffoldMessengerState messenger, String? message) {
    if (message == null || message.isEmpty) return;
    toastOn(messenger, TextSpan(text: message));
  }

  /// 아이콘과 수만 보입니다(글씨·테두리 없음, 누르지 않은 것은 회색, 누른 것만 옅은 바탕). 읽어 주는 기능에는 "추천 12"처럼 이름을 붙입니다.
  Widget _button(
      String type, String label, int count, IconData on, IconData off) {
    final pressed = _votes.mine == type;
    final onPressed = _votes.canVote && !_busy ? () => _vote(type) : null;
    final icon = Icon(pressed ? on : off, size: 18);
    final text = Text('$count');
    final button = pressed
        ? FilledButton.tonalIcon(onPressed: onPressed, icon: icon, label: text)
        : TextButton.icon(
            onPressed: onPressed,
            icon: icon,
            label: text,
            style: TextButton.styleFrom(
                foregroundColor:
                    Theme.of(context).colorScheme.onSurfaceVariant));
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: Semantics(
          label: '$label $count',
          selected: pressed,
          excludeSemantics: true,
          button: true,
          enabled: onPressed != null,
          child: button),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mine) {
      return Text(
          [
            if (_votes.recommend) '추천 ${_votes.recommends}',
            if (_votes.disrecommend) '비추천 ${_votes.disrecommends}',
          ].join('   '),
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: faintTextColor(context)));
    }
    return Semantics(
      container: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          if (_votes.recommend)
            _button(
              'UP',
              '추천',
              _votes.recommends,
              Icons.thumb_up,
              Icons.thumb_up_outlined,
            ),
          if (_votes.recommend && _votes.disrecommend)
            const SizedBox(width: 12),
          if (_votes.disrecommend)
            _button(
              'DOWN',
              '비추천',
              _votes.disrecommends,
              Icons.thumb_down,
              Icons.thumb_down_outlined,
            ),
        ],
      ),
    );
  }
}
