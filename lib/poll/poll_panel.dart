import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/confirm.dart';
import '../widgets/panel_box.dart';
import '../widgets/toast.dart';

/// 글의 투표: 항목을 골라 투표하고, 공개되는 결과(표 수·비율)를 봅니다.
/// 항목마다 테두리 있는 한 줄이고, 결과는 같은 줄이 비율만큼 색으로 찹니다(웹과 같음, 사용자 결정 2026-12-29).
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

  Future<void> _delete() =>
      _manage('투표를 삭제할까요? 되돌릴 수 없고, 올린 글에는 투표를 다시 넣을 수 없습니다.', '삭제', () async {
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
    final manage = [
      if (_poll['canEdit'] == true && widget.onEdit != null)
        _manageButton(theme, _poll['editLocked'] == true ? '마감 일시 변경' : '투표 수정',
            widget.onEdit),
      if (_poll['canClose'] == true) _manageButton(theme, '지금 마감', _close),
      if (_poll['canDelete'] == true) _manageButton(theme, '투표 삭제', _delete),
    ];
    final voters = _poll['voters'] ?? 0;
    final facts = [
      '${_poll['stateLine'] ?? _poll['stateLabel'] ?? ''}',
      if (max > 1) '최대 $max개 선택',
    ];
    return PanelBox(
      framed: false,
      title: '${_poll['title'] ?? '투표'}',
      // 참여 인원은 숫자만 보입니다(사용자 결정 2026-12-29).
      state: [...facts, '$voters'].join('   '),
      spokenState: [...facts, '$voters명 참여'].join(', '),
      note: '${_poll['about'] ?? ''}',
      children: [
        const SizedBox(height: 4),
        RadioGroup<int>(
          groupValue: max <= 1 ? _picked.firstOrNull : null,
          onChanged: (id) => setState(() => _picked
            ..clear()
            ..addAll([if (id != null) id])),
          child: Column(children: [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: canVote
                    ? _choice(theme, option, max)
                    : _result(theme, option, shown),
              ),
          ]),
        ),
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
        if (manage.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(children: manage),
          ),
      ],
    );
  }

  /// 글쓴이의 버튼은 테두리 없는 흐린 글자.
  Widget _manageButton(ThemeData theme, String label, VoidCallback? run) =>
      TextButton(
        style: TextButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            minimumSize: const Size(0, kMinInteractiveDimension)),
        onPressed: _busy ? null : run,
        child: Text(label),
      );

  /// 항목 한 줄의 테두리와 바탕.
  Widget _row({required Color line, Color? fill, required Widget child}) =>
      Material(
        color: fill ?? Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: line)),
        child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46), child: child),
      );

  /// 투표하기 전의 한 줄. 하나만 고르는 투표는 동그란 단추, 여러 개는 네모 칸(웹과 같음).
  Widget _choice(ThemeData theme, Map<String, dynamic> option, int max) {
    final colors = theme.colorScheme;
    final id = (option['id'] as num).toInt();
    final label =
        Text('${option['label'] ?? ''}', style: theme.textTheme.bodyMedium);
    final on = _picked.contains(id);
    const padding = EdgeInsets.only(left: 4, right: 12);
    return _row(
      line: on ? colors.primary : colors.outlineVariant,
      fill: on ? colors.primary.withValues(alpha: 0.07) : null,
      child: max <= 1
          ? RadioListTile<int>(
              dense: true,
              contentPadding: padding,
              horizontalTitleGap: 0,
              title: label,
              value: id,
            )
          : CheckboxListTile(
              dense: true,
              contentPadding: padding,
              horizontalTitleGap: 0,
              controlAffinity: ListTileControlAffinity.leading,
              title: label,
              value: on,
              onChanged: (on) => setState(() {
                if (on != true) {
                  _picked.remove(id);
                } else {
                  // 한도까지만.
                  if (_picked.length < max) _picked.add(id);
                }
              }),
            ),
    );
  }

  /// 투표한 뒤(또는 투표할 수 없을 때)의 한 줄: 결과가 공개되면 비율만큼 왼쪽부터 찹니다.
  Widget _result(ThemeData theme, Map<String, dynamic> option, bool shown) {
    final colors = theme.colorScheme;
    final mine = option['mine'] == true;
    final percent = (option['percent'] as num?)?.toInt() ?? 0;
    return _row(
      line:
          mine ? colors.primary.withValues(alpha: 0.5) : colors.outlineVariant,
      child: Stack(children: [
        if (shown && percent > 0)
          Positioned.fill(
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: percent.clamp(0, 100) / 100,
              child: ColoredBox(
                  color: mine
                      ? colors.primary.withValues(alpha: 0.28)
                      : colors.onSurface.withValues(alpha: 0.12)),
            ),
          ),
        Container(
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: '${option['label'] ?? ''}'),
                if (mine)
                  TextSpan(
                      text: '   나의 선택',
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          // 채운 색 위에서도 읽히게 조금 짙게.
                          color: Color.lerp(
                              colors.primary, colors.onSurface, 0.2))),
              ])),
            ),
            if (shown && option['votes'] != null) ...[
              const SizedBox(width: 10),
              Text('${option['votes']}표',
                  style: TextStyle(color: colors.onSurfaceVariant)),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 52),
                child: Text('$percent%',
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
