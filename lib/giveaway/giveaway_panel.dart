import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/confirm.dart';
import '../widgets/panel_box.dart';
import '../widgets/toast.dart';
import 'canceled_stamp.dart';
import 'giveaway_conditions.dart';
import 'ladder_board.dart';

/// 글의 추첨: 조건과 기간을 보고 신청·신청 취소를 하고, 추첨 뒤 당첨자를 봅니다. 사다리면
/// 시작 자리를 골라 신청하고, 당첨자 대신 사다리와 결과를 봅니다.
/// 취소한 추첨은 상자가 그대로 남고 그 위에 "취소" 도장이 찍힙니다(웹과 같음).
/// 글쓴이는 결과가 나오기 전에 추첨을 취소할 수 있습니다.
class GiveawayPanel extends StatefulWidget {
  const GiveawayPanel(
      {super.key,
      required this.api,
      required this.articlePath,
      required this.giveaway,
      this.onEdit,
      this.onReload});

  final ApiClient api;
  final String articlePath;
  final Map<String, dynamic> giveaway;

  /// 고칠 수 있을 때(`canEdit`) "수정"을 누르면 부릅니다.
  final VoidCallback? onEdit;

  /// 글을 다시 받아야 할 때 부릅니다(고른 자리를 그사이 다른 회원이 차지한 때 등).
  final VoidCallback? onReload;

  @override
  State<GiveawayPanel> createState() => _GiveawayPanelState();
}

class _GiveawayPanelState extends State<GiveawayPanel> {
  late Map<String, dynamic> _giveaway = widget.giveaway;
  late Ladder? _ladder = _ladderOf(_giveaway);
  bool _busy = false;

  /// 사다리에서 고른 시작 자리(왼쪽부터 0).
  int? _lane;

  static Ladder? _ladderOf(Map<String, dynamic> giveaway) =>
      giveaway['ladder'] is Map<String, dynamic>
          ? Ladder.from(giveaway['ladder'] as Map<String, dynamic>)
          : null;

  void _show(Map<String, dynamic> giveaway) {
    _giveaway = giveaway;
    _ladder = _ladderOf(giveaway);
    if (_ladder?.seatOf(_lane) != null || giveaway['canApply'] != true) {
      _lane = null;
    }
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
    final choosing = action == 'apply' && _ladder != null;
    final lane = choosing ? '?lane=$_lane' : '';
    if (action == 'apply' &&
        _cost > 0 &&
        !await confirm(context,
            '추첨에 신청할까요? 당첨되면 $_cost점${_loserFee > 0 ? ', 안 되면 $_loserFee점' : ''}이 빠집니다.',
            action: '신청')) {
      return;
    }
    if (!mounted) return;
    if (action == 'cancel' &&
        !await confirm(context, '취소할까요? 되돌릴 수 없고, 올린 글에는 다시 넣을 수 없습니다.',
            action: '추첨 취소', keep: '닫기')) {
      return;
    }
    setState(() => _busy = true);
    try {
      final json =
          await widget.api.post('${widget.articlePath}/giveaway/$action$lane')
              as Map<String, dynamic>;
      if (!mounted) return;
      toast(context, '${json['message'] ?? ''}');
      final state = json['state'] as Map<String, dynamic>?;
      state == null ? widget.onReload?.call() : setState(() => _show(state));
    } catch (e) {
      if (!mounted) return;
      toast(context, '$e');
      if (choosing && e is ApiException) widget.onReload?.call();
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
    final checks = ((_giveaway['checks'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final ladder = _ladder;
    final canceled = _giveaway['state'] == 'CANCELED';
    final waiting = ladder != null &&
        const ['OPEN', 'UPCOMING'].contains(_giveaway['state']);
    final box = PanelBox(
      icon: Icons.card_giftcard,
      title: '추첨: ${_giveaway['methodLabel'] ?? ''}',
      state: '${_giveaway['stateLabel'] ?? ''}',
      note: waiting ? '빈 번호를 골라 신청하세요. 가로줄은 신청이 끝나면 나옵니다.' : '',
      children: [
        const SizedBox(height: 4),
        Text(
            '${_giveaway['winners'] ?? 0}명   신청 ${_giveaway['applicants'] ?? 0}명'
            '${_giveaway['endsAt'] == null ? '' : '   마감 ${_giveaway['endsAt']}'}',
            style: small),
        if (_cost > 0)
          Text('당첨 시 $_cost점 차감${_loserFee > 0 ? ', 미당첨 시 $_loserFee점' : ''}',
              style: small),
        if (checks.isNotEmpty) GiveawayConditions(checks),
        if (ladder != null) ...[
          LadderBoard(ladder,
              key: ladder.drawn ? ObjectKey(ladder) : null,
              covered: !canceled,
              chosen: _lane,
              onChoose: _giveaway['canApply'] == true && !_busy
                  ? (lane) => setState(() => _lane = lane)
                  : null),
        ] else if (winners.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('당첨: ${winners.join(', ')}'),
          ),
        if (ladder != null || canceled)
          const SizedBox.shrink()
        else if (_giveaway['won'] == true)
          Text('축하합니다! 당첨되었습니다.',
              style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600))
        else if (_giveaway['applied'] == true)
          Text('추첨에 신청했습니다.', style: small),
        if (ladder != null && !canceled) const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: Wrap(spacing: 8, children: [
            if (_giveaway['canEdit'] == true && widget.onEdit != null)
              OutlinedButton(
                  onPressed: _busy ? null : widget.onEdit,
                  child: const Text('추첨 수정')),
            if (_giveaway['canCancel'] == true)
              OutlinedButton(
                  onPressed: _busy ? null : () => _send('cancel'),
                  child: const Text('추첨 취소')),
            if (_giveaway['canApply'] == true)
              FilledButton(
                  onPressed: _busy || (ladder != null && _lane == null)
                      ? null
                      : () => _send('apply'),
                  child: Text(ladder == null
                      ? '신청'
                      : _lane == null
                          ? '자리를 고르세요'
                          : '${_lane! + 1}번으로 신청'))
            else if (_giveaway['short'] == true)
              const FilledButton(onPressed: null, child: Text('조건이 모자랍니다'))
            else if (_giveaway['canWithdraw'] == true)
              OutlinedButton(
                  onPressed: _busy ? null : () => _send('withdraw'),
                  child: const Text('신청 취소')),
          ]),
        ),
      ],
    );
    if (!canceled) return box;
    // 사다리는 비어 있는 가운데에, 나머지는 오른쪽 아래에 찍습니다.
    return LayoutBuilder(
      builder: (_, room) => Stack(children: [
        Opacity(opacity: 0.55, child: box),
        if (ladder != null)
          Positioned(
              left: 13,
              width: LadderBoard.widthIn(
                  room.maxWidth - 26, ladder.results.length),
              bottom: 12 + LadderBoard.coverBottom,
              height: LadderBoard.coverHeight,
              child: const Center(child: CanceledStamp(size: 34)))
        else
          const Positioned(
              right: 12, bottom: 11, child: CanceledStamp(size: 20)),
      ]),
    );
  }
}
