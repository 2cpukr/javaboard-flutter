import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'paged_list.dart';

/// 글의 투표: 항목을 골라 투표하고, 공개되는 결과(표 수·비율)를 봅니다.
/// 글쓴이에게는 수정·마감·삭제 버튼이 보입니다.
class PollPanel extends StatefulWidget {
  const PollPanel(
      {super.key,
      required this.api,
      required this.articlePath,
      required this.poll,
      this.onEdit,
      this.onGone});

  final ApiClient api;
  final String articlePath;
  final Map<String, dynamic> poll;

  /// 수정 화면을 엽니다.
  final VoidCallback? onEdit;

  /// 투표를 지운 뒤에 부릅니다.
  final VoidCallback? onGone;

  @override
  State<PollPanel> createState() => _PollPanelState();
}

class _PollPanelState extends State<PollPanel> {
  late Map<String, dynamic> _poll = widget.poll;
  final _picked = <int>{};
  bool _busy = false;
  String? _message;

  /// 글을 다시 불러오면(고친 뒤, 당겨서 새로고침) 새 값을 보입니다.
  @override
  void didUpdateWidget(PollPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.poll, widget.poll)) _poll = widget.poll;
  }

  /// 글쓴이의 마감·삭제: 먼저 묻고, 안 되면 이유를 알립니다.
  Future<void> _manage(
      String question, String action, Future<void> Function() run) async {
    if (!await confirm(context, question, action: action)) return;
    setState(() => _busy = true);
    try {
      await run();
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _close() =>
      _manage('투표를 지금 마감할까요? 마감 후에는 수정할 수 없습니다.', '마감', () async {
        final json = await widget.api.post('${widget.articlePath}/poll/close')
            as Map<String, dynamic>;
        if (!mounted) return;
        setState(() => _poll = json['state'] as Map<String, dynamic>);
        toast(context, '${json['message'] ?? ''}');
      });

  Future<void> _delete() => _manage('투표를 삭제할까요? 되돌릴 수 없습니다.', '삭제', () async {
        await widget.api.delete('${widget.articlePath}/poll');
        widget.onGone?.call();
      });

  Future<void> _vote() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final json = await widget.api.post(
              '${widget.articlePath}/poll/vote', {'options': _picked.toList()})
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _poll = json['state'] as Map<String, dynamic>;
        _message = json['message'] as String?;
        _picked.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _message = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canVote = _poll['canVote'] == true;
    final shown = _poll['resultsShown'] == true;
    final max = (_poll['maxChoices'] as num?)?.toInt() ?? 1;
    final options =
        ((_poll['options'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.how_to_vote_outlined, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text('${_poll['title'] ?? '투표'}',
                  style: theme.textTheme.titleSmall),
            ),
            Text('${_poll['stateLabel'] ?? ''}',
                style: theme.textTheme.labelMedium),
          ]),
          Text(
            '${_poll['endsAt'] == null ? '' : '마감 ${_poll['endsAt']} · '}'
            '참여 ${_poll['voters'] ?? 0}명'
            '${max > 1 ? ' · $max개까지 고를 수 있음' : ''}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          for (final option in options)
            _option(theme, option, canVote, shown, max),
          if ('${_poll['visibilityNote'] ?? ''}'.isNotEmpty)
            Text('${_poll['visibilityNote']}',
                style: theme.textTheme.bodySmall),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(_message!, style: theme.textTheme.bodySmall),
            ),
          if (canVote)
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: _busy || _picked.isEmpty ? null : _vote,
                child: const Text('투표하기'),
              ),
            ),
          Wrap(spacing: 8, children: [
            if (_poll['canEdit'] == true && widget.onEdit != null)
              OutlinedButton(
                  onPressed: _busy ? null : widget.onEdit,
                  child: Text(
                      _poll['editLocked'] == true ? '마감 일시 변경' : '투표 수정')),
            if (_poll['canClose'] == true)
              OutlinedButton(
                  onPressed: _busy ? null : _close, child: const Text('지금 마감')),
            if (_poll['canDelete'] == true)
              OutlinedButton(
                  onPressed: _busy ? null : _delete,
                  style: OutlinedButton.styleFrom(
                      foregroundColor: theme.colorScheme.error),
                  child: const Text('투표 삭제')),
          ]),
        ],
      ),
    );
  }

  Widget _option(ThemeData theme, Map<String, dynamic> option, bool canVote,
      bool shown, int max) {
    final id = (option['id'] as num).toInt();
    final label = '${option['label'] ?? ''}';
    final mine = option['mine'] == true;
    if (canVote) {
      return CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(label),
        value: _picked.contains(id),
        onChanged: (on) => setState(() {
          if (on != true) {
            _picked.remove(id);
          } else {
            // 하나만 고르는 투표는 고른 것을 바꾸고, 여러 개는 한도까지만.
            if (max <= 1) _picked.clear();
            if (_picked.length < max) _picked.add(id);
          }
        }),
      );
    }
    final percent = (option['percent'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            if (mine)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(Icons.check_circle,
                    size: 16,
                    color: theme.colorScheme.primary,
                    semanticLabel: '내가 고름'),
              ),
            Expanded(child: Text(label)),
            if (shown && option['votes'] != null)
              Text('${option['votes']}표 ($percent%)',
                  style: theme.textTheme.bodySmall),
          ]),
          if (shown)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child:
                  LinearProgressIndicator(value: percent / 100, minHeight: 6),
            ),
        ],
      ),
    );
  }
}
