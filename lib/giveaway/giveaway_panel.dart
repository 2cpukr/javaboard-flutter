import 'dart:math';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/confirm.dart';
import '../widgets/faint_color.dart';
import '../widgets/panel_box.dart';
import '../widgets/toast.dart';
import 'giveaway_stamp.dart';
import 'first_come_places.dart';
import 'giveaway_table.dart';
import 'ladder_board.dart';
import 'winner_table.dart';

/// 글의 추첨: 조건과 마감을 보고 신청·신청 취소를 하고, 추첨 뒤 당첨자를 봅니다. 선착순은 신청한 순서대로
/// 번호 자리에 닉네임이 바로 보입니다. 사다리면
/// 시작 자리를 골라 신청하고, 당첨자 대신 사다리와 결과를 봅니다.
/// 신청한 회원에게는 "신청 완료!" 도장이 보입니다. 취소한 추첨은 내용이 그대로 남고 그 위에 "취소" 도장이 찍힙니다(웹과 같음).
/// 글쓴이는 결과가 나오기 전에 추첨을 취소할 수 있습니다.
class GiveawayPanel extends StatefulWidget {
  const GiveawayPanel(
      {super.key,
      required this.api,
      required this.articlePath,
      required this.giveaway,
      this.besideIcon = false,
      this.onEdit,
      this.onReload});

  final ApiClient api;
  final String articlePath;
  final Map<String, dynamic> giveaway;

  /// 회원의 아이콘 옆에 닉네임도 보이는 게시판인지([BoardItem.namesBesideIcons]).
  final bool besideIcon;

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

  /// 글을 다시 불러오면(당겨서 새로고침) 새 신청 수·상태를 보입니다.
  @override
  void didUpdateWidget(GiveawayPanel old) {
    super.didUpdateWidget(old);
    if (!identical(old.giveaway, widget.giveaway)) _show(widget.giveaway);
  }

  Future<void> _send(String action) async {
    final choosing = action == 'apply' && _ladder != null;
    final lane = choosing ? '?lane=$_lane' : '';
    // 선착순은 닉네임이 바로 보인다는 것, 차감 포인트가 있으면 언제 얼마나 빠지는지(서버가 정한 말).
    final question = _giveaway['confirmation'] as String?;
    if (action == 'apply' &&
        question != null &&
        !await confirm(context, question, action: '신청')) {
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
    final winners = ((_giveaway['winnerList'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final checks = ((_giveaway['checks'] as List?) ?? const [])
        .cast<Map<String, dynamic>>();
    final places = _giveaway['places'] as List?;
    final ladder = _ladder;
    final canceled = _giveaway['state'] == 'CANCELED';
    final waiting = ladder != null &&
        const ['OPEN', 'UPCOMING'].contains(_giveaway['state']);
    final box = PanelBox(
      icon: Icons.card_giftcard,
      title:
          '추첨 ${_giveaway['methodLabel'] ?? ''} ${_giveaway['winners'] ?? 0}명',
      state: '${_giveaway['stateLabel'] ?? ''}',
      note: waiting ? '빈 번호를 골라 신청하세요. 가로줄은 신청이 끝나면 나옵니다.' : '',
      children: [
        Stack(clipBehavior: Clip.none, children: [
          SizedBox(
            width: double.infinity,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              GiveawayTable([
                if (_giveaway['endsAt'] != null)
                  {'label': '마감', 'need': _giveaway['endsAt']},
                {'label': '신청', 'need': '${_giveaway['applicants'] ?? 0}명'},
                if (_giveaway['costText'] != null)
                  {'label': '포인트', 'need': _giveaway['costText']},
              ]),
              if (checks.isNotEmpty) GiveawayTable(checks, title: '신청 조건'),
            ]),
          ),
          if (_giveaway['applied'] == true &&
              !const ['CANCELED', 'DRAWN'].contains(_giveaway['state']))
            const Positioned(
                right: 2, bottom: 16, child: GiveawayStamp.applied(size: 22)),
        ]),
        if (places != null)
          FirstComePlaces(
              count: (_giveaway['winners'] as num?)?.toInt() ?? 0,
              places: places.cast<Map<String, dynamic>>(),
              api: widget.api,
              namesOnly: widget.besideIcon),
        if (ladder != null) ...[
          LadderBoard(ladder,
              key: ladder.drawn ? ObjectKey(ladder) : null,
              api: widget.api,
              besideIcon: widget.besideIcon,
              covered: !canceled,
              chosen: _lane,
              onChoose: _giveaway['canApply'] == true && !_busy
                  ? (lane) => setState(() => _lane = lane)
                  : null),
        ] else if (places == null && winners.isNotEmpty)
          WinnerTable(winners, api: widget.api, besideIcon: widget.besideIcon),
        if (ladder != null || canceled)
          const SizedBox.shrink()
        else if (_giveaway['won'] == true)
          Text('당첨되었습니다! 받을 방법은 글쓴이와 쪽지로 이야기하세요.',
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: faintTextColor(context))),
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
    final shown = !canceled ? box : _canceled(box, ladder);
    // 표, 자리, 버튼의 오른쪽 끝을 맞춤. 휴대폰은 글의 폭만큼, 넓은 화면은 정해진 폭까지(웹과 같음).
    return LayoutBuilder(
        builder: (_, room) => room.maxWidth < 600
            ? shown
            : Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                    width: max(352, (ladder?.results.length ?? 0) * 116),
                    child: shown)));
  }

  /// 취소 도장: 사다리는 비어 있는 가운데에, 나머지는 오른쪽 아래에 찍습니다.
  Widget _canceled(Widget box, Ladder? ladder) => Stack(children: [
        Opacity(opacity: 0.55, child: box),
        if (ladder != null)
          Positioned(
              left: 0,
              right: 0,
              bottom: 12 + LadderBoard.coverBottom,
              height: LadderBoard.coverHeight,
              child: const Center(child: GiveawayStamp.canceled(size: 34)))
        else
          const Positioned(
              right: 0, bottom: 11, child: GiveawayStamp.canceled(size: 20)),
      ]);
}
