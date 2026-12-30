import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/faint_color.dart';
import '../widgets/note_button.dart';
import '../widgets/confirm.dart';
import '../widgets/toast.dart';
import 'seller_counts.dart';
import 'trade_states.dart';

/// 게시판 스킨이 글에 두는 상태와 버튼: 중고장터 거래 상태, 구인 마감. 질문답변의 건 포인트와 채택은 글 보기가 제목과 댓글에 보입니다.
/// 바꾸면 [onChanged]로 글을 다시 불러옵니다.
class SkinPanel extends StatelessWidget {
  const SkinPanel({
    super.key,
    required this.api,
    required this.articlePath,
    required this.skin,
    required this.manage,
    required this.onChanged,
    this.onRelist,
    this.onOpen,
  });

  final ApiClient api;
  final String articlePath;

  /// 글 보기 응답의 skin(question, trade, job).
  final Map<String, dynamic> skin;

  /// 게시판 관리 권한이 있는지.
  final bool manage;
  final VoidCallback onChanged;

  /// "다시 올리기"를 눌렀을 때(판매자). 지금 되는지는 서버가 정합니다.
  final Future<Object?> Function()? onRelist;

  /// 다시 올린 글을 열 때.
  final void Function(int articleId)? onOpen;

  /// 고를 수 있는 거래 상태.
  static const marketLabels = {
    'SELLING': '판매중',
    'HOLD': '보류',
    'SOLD': '완료',
    'UNSOLD': '미판매',
  };

  /// 판매 중에 다시 올려서 닫힌 글의 상태. 고르는 것이 아닙니다.
  static const relisted = 'RELISTED';

  /// 이 글의 질문을 쓴 회원이 아직 채택하지 않았는지(댓글에 채택 버튼을 둠).
  static bool canChoose(Map<String, dynamic> skin) {
    final question = skin['question'] as Map?;
    return question != null &&
        question['asker'] == true &&
        question['chosenId'] == null;
  }

  /// 질문에 건 포인트. 없으면 0.
  static int reward(Map<String, dynamic> skin) =>
      ((skin['question'] as Map?)?['reward'] as num?)?.toInt() ?? 0;

  /// 채택 포인트를 주는 기간이 지나 이제 아무도 받지 못하는 포인트. 없으면 0.
  static int overReward(Map<String, dynamic> skin) =>
      ((skin['question'] as Map?)?['overReward'] as num?)?.toInt() ?? 0;

  /// 채택 포인트 뒤의 말: "2027-12-28까지", "기간 지남".
  static String? rewardNote(Map<String, dynamic> skin) =>
      (skin['question'] as Map?)?['note'] as String?;

  /// 묻는 말 [question] 뒤에 서버가 알리라고 한 말([note])을 붙입니다.
  static String asked(String question, Object? note) =>
      note == null ? question : '$question $note';

  static int? chosenId(Map<String, dynamic> skin) =>
      ((skin['question'] as Map?)?['chosenId'] as num?)?.toInt();

  /// 거래를 마감하기 전에 묻는 말(웹과 같음).
  static const _closing = '거래를 마감할까요? 글이 비밀글이 되어 글쓴이와 댓글을 단 회원만 볼 수 있습니다.';

  /// "모집중"의 색(웹과 같음).
  static const _hiring = Color(0xFF047857);

  Future<void> _run(BuildContext context, Future<Object?> Function() call,
      String done) async {
    try {
      await call();
      if (context.mounted) toast(context, done);
      onChanged();
    } catch (e) {
      if (context.mounted) toast(context, '$e');
    }
  }

  Future<void> _change(BuildContext context, String next) async {
    final label = marketLabels[next]!;
    final last = next == 'SOLD' || next == 'UNSOLD';
    if (last && !await confirm(context, _closing, action: label)) return;
    if (!context.mounted) return;
    await _run(
        context,
        () => api.put('$articlePath/market-status', {'status': next}),
        '거래 상태를 "$label"(으)로 바꿨습니다.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trade = skin['trade'] as Map?;
    final job = skin['job'] as Map?;
    final children = <Widget>[];
    if (trade != null) {
      final status = '${trade['status']}';
      final closed =
          status == 'SOLD' || status == 'UNSOLD' || status == relisted;
      final owner = trade['seller'] == true || manage;
      // 파는 사람과 사는 사람에게 맞는 규칙은 서버가 고릅니다(javaboard 0.7.57부터).
      final rules = ((trade['rules'] as List?) ?? const []).cast<String>();
      final label =
          status == relisted ? '다시 올림' : marketLabels[status] ?? status;
      children.add(SizedBox(
          width: double.infinity,
          child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: owner && !closed
                        ? TradeStates(
                            labels: marketLabels,
                            current: status,
                            onPick: (next) => _change(context, next))
                        : Text(label,
                            semanticsLabel: '거래 상태 $label',
                            style: theme.textTheme.bodyMedium?.copyWith(
                                color: closed
                                    ? theme.colorScheme.onSurfaceVariant
                                    : theme.colorScheme.primary,
                                fontWeight: FontWeight.w600)),
                  ),
                  if (rules.isNotEmpty)
                    NoteButton.points(rules, about: '장터 규칙')
                  else
                    const SizedBox(height: 40),
                ]),
                // 판매자 그룹의 글은 숫자 대신 "판매자"(서버 javaboard 0.7.61부터).
                if (trade['dealer'] == true)
                  Text('판매자',
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: faintTextColor(context)))
                else if (trade['counted'] == true)
                  SellerCounts(api: api, articlePath: articlePath),
              ])));
      final relist = (trade['relist'] as Map?) ?? const {};
      final again = (relist['postId'] as num?)?.toInt();
      final actions = [
        if (owner && trade['reopens'] == true)
          OutlinedButton(
            onPressed: () => _change(context, 'SELLING'),
            child: const Text('판매중으로 되돌리기'),
          ),
        if (relist['now'] == true && onRelist != null)
          OutlinedButton(
            onPressed: () async {
              await onRelist!();
              onChanged();
            },
            child: const Text('다시 올리기'),
          )
        else if (again != null && onOpen != null)
          TextButton(
            onPressed: () => onOpen!(again),
            child: const Text('다시 올린 글 보기'),
          )
        else if (relist['from'] != null)
          Text('${relist['from']}부터 다시 올릴 수 있습니다.',
              style: theme.textTheme.bodySmall),
      ];
      if (actions.isNotEmpty) {
        children.add(Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions));
      }
    }
    if (job != null) {
      final closed = job['closed'] == true;
      final expired = job['expired'] == true;
      final owner = job['poster'] == true || manage;
      final open = !closed && !expired;
      final muted = theme.colorScheme.onSurfaceVariant;
      children.add(ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Row(children: [
          Expanded(
            // 큰 글자에서 자리가 모자라면 상태를 다음 줄로.
            child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('마감일', style: TextStyle(color: muted)),
                  Text('${job['deadline'] ?? '없음'}'),
                  Text(
                      closed
                          ? '마감됨'
                          : expired
                              ? '기간 만료'
                              : '모집중',
                      style: TextStyle(color: open ? _hiring : muted)),
                ]),
          ),
          if (owner && open)
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: () async {
                if (!await confirm(context, '공고를 마감할까요? 마감하면 되돌릴 수 없습니다.',
                    action: '마감')) {
                  return;
                }
                if (!context.mounted) return;
                await _run(context, () => api.post('$articlePath/close'),
                    '공고를 마감했습니다.');
              },
              child: const Text('마감'),
            ),
        ]),
      ));
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: SizedBox(
          width: double.infinity,
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: children),
        ),
      ),
    );
  }
}
