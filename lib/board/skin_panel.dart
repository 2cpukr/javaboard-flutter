import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/paged_list.dart';
import '../widgets/toast.dart';

/// 게시판 스킨이 글에 두는 상태와 버튼: 질문답변의 걸린 포인트·채택, 중고장터 거래 상태, 구인 마감.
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

  /// 끝난 거래의 "다시 올리기"를 눌렀을 때(판매자).
  final Future<Object?> Function()? onRelist;

  /// 다시 올린 글을 열 때.
  final void Function(int articleId)? onOpen;

  static const marketLabels = {
    'SELLING': '판매중',
    'HOLD': '보류',
    'SOLD': '완료',
    'UNSOLD': '미판매',
  };

  /// 이 글의 질문을 쓴 회원이 아직 채택하지 않았는지(댓글에 채택 버튼을 둠).
  static bool canChoose(Map<String, dynamic> skin) {
    final question = skin['question'] as Map?;
    return question != null &&
        question['asker'] == true &&
        question['chosenId'] == null;
  }

  static int? chosenId(Map<String, dynamic> skin) =>
      ((skin['question'] as Map?)?['chosenId'] as num?)?.toInt();

  /// 거래를 마감하기 전에 묻는 말(웹과 같음).
  static String _closing(int? refund) =>
      '거래를 마감할까요? 글이 비밀글이 되어 글쓴이와 댓글을 단 회원만 볼 수 있고, 되돌릴 수 없습니다.'
      '${(refund ?? 0) > 0 ? ' 글쓰기 포인트 중 $refund점을 돌려받습니다.' : ''}';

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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final question = skin['question'] as Map?;
    final trade = skin['trade'] as Map?;
    final job = skin['job'] as Map?;
    final children = <Widget>[];
    if (question != null) {
      final reward = (question['reward'] as num?)?.toInt() ?? 0;
      final chosen = question['chosenId'] != null;
      children.add(Row(children: [
        Icon(chosen ? Icons.check_circle : Icons.help_outline,
            color: chosen ? theme.colorScheme.primary : theme.hintColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(chosen
              ? '답변을 채택한 질문입니다.'
              : question['asker'] == true
                  ? '마음에 드는 답변의 "채택"을 눌러 주세요.'
                  : '아직 답변을 채택하지 않았습니다.'),
        ),
        if (reward > 0) _Badge('$reward점', strong: true),
      ]));
    }
    if (trade != null) {
      final status = '${trade['status']}';
      final closed = status == 'SOLD' || status == 'UNSOLD';
      final owner = trade['seller'] == true || manage;
      children.add(Row(children: [
        const Icon(Icons.storefront_outlined),
        const SizedBox(width: 8),
        const Expanded(child: Text('거래 상태')),
        _Badge(marketLabels[status] ?? status, strong: !closed),
      ]));
      if (owner && !closed) {
        children.add(Wrap(spacing: 8, children: [
          for (final next in marketLabels.keys.where((s) => s != status))
            OutlinedButton(
              onPressed: () async {
                final label = marketLabels[next]!;
                final last = next == 'SOLD' || next == 'UNSOLD';
                if (last &&
                    !await confirm(
                        context, _closing((trade['refund'] as num?)?.toInt()),
                        action: label)) {
                  return;
                }
                if (!context.mounted) return;
                await _run(
                    context,
                    () =>
                        api.put('$articlePath/market-status', {'status': next}),
                    '거래 상태를 "$label"(으)로 바꿨습니다.');
              },
              child: Text(marketLabels[next]!),
            ),
        ]));
      }
    }
    if (trade != null) {
      final relist = (trade['relist'] as Map?) ?? const {};
      final again = (relist['postId'] as num?)?.toInt();
      if (relist['now'] == true && onRelist != null) {
        children.add(OutlinedButton(
          onPressed: () async {
            await onRelist!();
            onChanged();
          },
          child: const Text('다시 올리기'),
        ));
      } else if (again != null && onOpen != null) {
        children.add(TextButton(
          onPressed: () => onOpen!(again),
          child: const Text('다시 올린 글 보기'),
        ));
      } else if (relist['from'] != null) {
        children.add(Text('${relist['from']}부터 다시 올릴 수 있습니다.',
            style: theme.textTheme.bodySmall));
      }
      final completed = (trade['completed'] as num?)?.toInt();
      if (completed != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Text('이 판매자가 완료한 거래 $completed건',
              style: theme.textTheme.bodySmall),
        ));
      }
    }
    if (job != null) {
      final closed = job['closed'] == true;
      final expired = job['expired'] == true;
      final owner = job['poster'] == true || manage;
      children.add(Row(children: [
        const Icon(Icons.work_outline),
        const SizedBox(width: 8),
        Expanded(
            child: Text(
                job['deadline'] == null ? '마감일 없음' : '마감일 ${job['deadline']}')),
        _Badge(
            closed
                ? '마감'
                : expired
                    ? '기간 만료'
                    : '모집 중',
            strong: !closed && !expired),
      ]));
      if (owner && !closed && !expired) {
        children.add(Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () async {
              if (!await confirm(context, '공고를 마감할까요? 마감하면 되돌릴 수 없습니다.',
                  action: '마감')) {
                return;
              }
              if (!context.mounted) return;
              await _run(
                  context, () => api.post('$articlePath/close'), '공고를 마감했습니다.');
            },
            child: const Text('마감'),
          ),
        ));
      }
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: children),
      ),
    );
  }
}

/// 상태를 보이는 작은 딱지(진행 중이면 [strong]).
class _Badge extends StatelessWidget {
  const _Badge(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(left: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color:
            strong ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          maxLines: 1,
          softWrap: false,
          style: Theme.of(context).textTheme.labelLarge),
    );
  }
}
