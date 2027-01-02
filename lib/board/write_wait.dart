import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/toast.dart';
import 'board_models.dart';

/// 글쓰기를 열기 전에: 아직 쓸 수 없으면 까닭과 언제부터인지 알리고 false.
/// 묻지 못하면(연결 끊김 등) 막지 않습니다. 쓸 수 있는지는 올릴 때 서버가 다시 봅니다.
Future<bool> mayWrite(
    BuildContext context, ApiClient api, String boardCode) async {
  final wait = await postWait(api, boardCode);
  if (!context.mounted) return false;
  if (wait == null) return true;
  tellWait(context, wait);
  return false;
}

/// 이 게시판에 아직 글을 쓸 수 없으면 까닭과 언제부터인지, 쓸 수 있거나 묻지 못했으면 null.
Future<WriteWait?> postWait(ApiClient api, String boardCode) async {
  try {
    return WriteWait.from(await api.get('/api/v1/boards/$boardCode/post-wait'));
  } catch (_) {
    return null;
  }
}

/// 새 글이나 답글에 무엇이 나가는지("토큰 1,000개를 씁니다. …", 서버 javaboard 0.9.02부터). 할 말이 없거나
/// 묻지 못했으면 null.
Future<String?> postCost(ApiClient api, String boardCode) async {
  try {
    final answer = await api.get('/api/v1/boards/$boardCode/post-cost');
    return answer is Map ? answer['note'] as String? : null;
  } catch (_) {
    return null;
  }
}

/// 까닭과 언제부터인지를 줄을 나눠 잠깐 알립니다.
void tellWait(BuildContext context, WriteWait wait) => toastOn(
    ScaffoldMessenger.of(context),
    TextSpan(children: [
      TextSpan(text: '${wait.reason}\n'),
      TextSpan(
          text: wait.thenNow,
          style: const TextStyle(fontWeight: FontWeight.w600)),
    ]));

/// 아직 쓸 수 없을 때 쓰는 칸 대신 보이는 까닭과 시각. 마지막 1분은 초를 세고, 시간이 되면 [onOver].
class WriteWaitBox extends StatefulWidget {
  const WriteWaitBox(this.wait,
      {super.key, required this.onOver, this.inline = false});

  final WriteWait wait;
  final VoidCallback onOver;

  /// 화면 아래에 뜨는 칸이 아니라 내용 사이의 한 줄로.
  final bool inline;

  @override
  State<WriteWaitBox> createState() => _WriteWaitBoxState();
}

class _WriteWaitBoxState extends State<WriteWaitBox> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  @override
  void didUpdateWidget(WriteWaitBox old) {
    super.didUpdateWidget(old);
    if (old.wait != widget.wait) _tick();
  }

  /// 1분 넘게 남았으면 1분 남을 때까지 쉬고, 그 뒤로는 1초마다.
  void _tick() {
    _timer?.cancel();
    final left = widget.wait.left;
    final next = left > WriteWait.counted
        ? left - WriteWait.counted
        : left < const Duration(seconds: 1)
            ? left
            : const Duration(seconds: 1);
    _timer = Timer(next, () {
      if (widget.wait.over) return widget.onOver();
      setState(() {});
      _tick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Material(
      elevation: widget.inline ? 0 : 8,
      color: widget.inline ? Colors.transparent : theme.colorScheme.surface,
      child: SafeArea(
        top: !widget.inline,
        bottom: !widget.inline,
        child: Padding(
          padding: EdgeInsets.symmetric(
              horizontal: widget.inline ? 0 : 16, vertical: 12),
          child: Row(children: [
            Icon(Icons.schedule, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: '${widget.wait.reason}\n'),
                  TextSpan(
                      text: widget.wait.thenNow,
                      style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface)),
                ]),
                style: theme.textTheme.bodyMedium?.copyWith(color: color),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
