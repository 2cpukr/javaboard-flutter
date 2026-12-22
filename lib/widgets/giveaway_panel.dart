import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'ladder_board.dart';
import 'paged_list.dart';

/// 글의 나눔: 조건과 기간을 보고 신청·신청 취소를 하고, 추첨 뒤 당첨자를 봅니다. 사다리 타기면
/// 당첨자 대신 사다리와 결과를 봅니다.
/// 글쓴이는 추첨 전에 나눔을 취소할 수 있습니다.
class GiveawayPanel extends StatefulWidget {
  const GiveawayPanel(
      {super.key,
      required this.api,
      required this.articlePath,
      required this.giveaway,
      this.onGone});

  final ApiClient api;
  final String articlePath;
  final Map<String, dynamic> giveaway;

  /// 신청한 사람이 없어 취소하면서 지워진 뒤에 부릅니다.
  final VoidCallback? onGone;

  @override
  State<GiveawayPanel> createState() => _GiveawayPanelState();
}

class _GiveawayPanelState extends State<GiveawayPanel> {
  late Map<String, dynamic> _giveaway = widget.giveaway;
  late Ladder? _ladder = _ladderOf(_giveaway);
  bool _busy = false;

  static Ladder? _ladderOf(Map<String, dynamic> giveaway) =>
      giveaway['ladder'] is Map<String, dynamic>
          ? Ladder.from(giveaway['ladder'] as Map<String, dynamic>)
          : null;

  void _show(Map<String, dynamic> giveaway) {
    _giveaway = giveaway;
    _ladder = _ladderOf(giveaway);
  }

  /// 당첨되면 내는 포인트와 당첨되지 않아도 내는 포인트(신청할 때가 아니라 추첨 때 빠짐).
  int get _cost => (_giveaway['costPoints'] as num?)?.toInt() ?? 0;
  int get _loserFee => (_giveaway['loserFee'] as num?)?.toInt() ?? 0;

  /// 글을 다시 불러오면(당겨서 새로고침) 새 신청 수·상태를 보입니다.
  @override
  void didUpdateWidget(GiveawayPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.giveaway, widget.giveaway)) _show(widget.giveaway);
  }

  Future<void> _send(String action) async {
    if (action == 'apply' &&
        _cost > 0 &&
        !await confirm(
            context, '나눔을 신청할까요? 당첨되면 $_cost점, 안 되면 $_loserFee점이 빠집니다.',
            action: '신청')) {
      return;
    }
    if (!mounted) return;
    if (action == 'cancel' &&
        !await confirm(context, '취소할까요? 신청한 회원이 있으면 되돌릴 수 없습니다.',
            action: _ladder == null ? '나눔 취소' : '사다리 취소', keep: '닫기')) {
      return;
    }
    setState(() => _busy = true);
    try {
      final json =
          await widget.api.post('${widget.articlePath}/giveaway/$action')
              as Map<String, dynamic>;
      if (!mounted) return;
      toast(context, '${json['message'] ?? ''}');
      final state = json['state'] as Map<String, dynamic>?;
      state == null ? widget.onGone?.call() : setState(() => _show(state));
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final winners = ((_giveaway['winnerList'] as List?) ?? const [])
        .map((w) => '${(w as Map)['name']}')
        .toList();
    final ladder = _ladder;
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
            Icon(ladder == null ? Icons.card_giftcard : Icons.stairs_outlined,
                size: 20),
            const SizedBox(width: 6),
            Expanded(
                child: Text(
                    ladder == null
                        ? '나눔 · ${_giveaway['methodLabel'] ?? ''}'
                        : '사다리 타기',
                    style: theme.textTheme.titleSmall)),
            Text('${_giveaway['stateLabel'] ?? ''}',
                style: theme.textTheme.labelMedium),
          ]),
          const SizedBox(height: 4),
          Text(
              '${_giveaway['winners'] ?? 0}명 · 신청 ${_giveaway['applicants'] ?? 0}명'
              '${_giveaway['endsAt'] == null ? '' : ' · 마감 ${_giveaway['endsAt']}'}',
              style: small),
          if (_cost > 0)
            Text('당첨 시 $_cost점 차감, 미당첨 시 $_loserFee점', style: small),
          for (final condition
              in (_giveaway['conditions'] as List?) ?? const [])
            Text('· $condition', style: small),
          if (ladder != null) ...[
            const SizedBox(height: 4),
            Text('결과: ${ladder.results.join(' · ')}'),
            if (ladder.drawn) LadderBoard(ladder, key: ObjectKey(ladder)),
          ] else if (winners.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('당첨: ${winners.join(', ')}'),
            ),
          if (ladder != null && ladder.drawn)
            const SizedBox.shrink()
          else if (_giveaway['won'] == true)
            Text('축하합니다! 당첨되었습니다.',
                style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600))
          else if (_giveaway['applied'] == true)
            Text(ladder == null ? '신청했습니다.' : '사다리 타기에 참가했습니다.', style: small),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(spacing: 8, children: [
              if (_giveaway['canCancel'] == true)
                OutlinedButton(
                    onPressed: _busy ? null : () => _send('cancel'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: theme.colorScheme.error),
                    child: Text(ladder == null ? '나눔 취소' : '사다리 취소')),
              if (_giveaway['canApply'] == true)
                FilledButton(
                    onPressed: _busy ? null : () => _send('apply'),
                    child: Text(ladder == null ? '신청하기' : '사다리 참가'))
              else if (_giveaway['canWithdraw'] == true)
                OutlinedButton(
                    onPressed: _busy ? null : () => _send('withdraw'),
                    child: const Text('신청 취소')),
            ]),
          ),
        ],
      ),
    );
  }
}
