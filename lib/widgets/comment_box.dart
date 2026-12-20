import 'package:flutter/material.dart';

import '../api/models.dart';

/// 글 보기 화면 아래의 댓글 쓰기 칸. 답글·수정 중이면 위에 누구에게 쓰는지 보여 줍니다.
class CommentBox extends StatefulWidget {
  const CommentBox({
    super.key,
    required this.onSend,
    required this.onCancel,
    this.replyTo,
    this.editing,
    this.secretChoice = false,
    this.maxLength = 0,
  });

  /// 댓글을 보냅니다(내용, 비밀 여부). 실패하면 예외를 던집니다.
  final Future<void> Function(String content, bool secret) onSend;
  final VoidCallback onCancel;
  final Comment? replyTo;
  final Comment? editing;

  /// 비밀 댓글을 고를 수 있는 게시판.
  final bool secretChoice;

  /// 댓글 최대 글자 수(0이면 세지 않음).
  final int maxLength;

  @override
  State<CommentBox> createState() => _CommentBoxState();
}

class _CommentBoxState extends State<CommentBox> {
  late final _text = TextEditingController(text: widget.editing?.content ?? '');
  late bool _secret = widget.editing?.secret ?? false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSend(content, _secret);
      // 보내고 나면 이 칸은 새 key로 다시 만들어지거나 비워집니다.
      if (mounted) _text.clear();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final length = _text.text.length;
    final over = widget.maxLength > 0 && length > widget.maxLength;
    final target = widget.editing != null
        ? '댓글 수정'
        : widget.replyTo != null
            ? '${widget.replyTo!.author.name}님에게 답글'
            : null;
    return Material(
      elevation: 8,
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
              left: 12,
              right: 4,
              top: 4,
              bottom: 4 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (target != null)
                Row(children: [
                  Expanded(
                    child: Text(target,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium
                            ?.copyWith(color: theme.colorScheme.primary)),
                  ),
                  IconButton(
                    tooltip: '취소',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: widget.onCancel,
                  ),
                ]),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(_error!,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: theme.colorScheme.error)),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: '댓글을 입력하세요',
                        border: InputBorder.none,
                        // 한도의 90%부터 글자 수를 보여 줍니다(웹과 같음).
                        counterText: widget.maxLength > 0 &&
                                length >= widget.maxLength * 0.9
                            ? '$length / ${widget.maxLength}'
                            : null,
                        counterStyle: over
                            ? TextStyle(color: theme.colorScheme.error)
                            : null,
                      ),
                    ),
                  ),
                  if (widget.secretChoice)
                    IconButton(
                      tooltip: _secret ? '비밀 댓글 끄기' : '비밀 댓글로 쓰기',
                      isSelected: _secret,
                      icon: const Icon(Icons.lock_open_outlined),
                      selectedIcon: const Icon(Icons.lock),
                      onPressed: () => setState(() => _secret = !_secret),
                    ),
                  IconButton(
                    tooltip: widget.editing != null ? '댓글 저장' : '댓글 올리기',
                    icon: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send),
                    onPressed: _busy || over || _text.text.trim().isEmpty
                        ? null
                        : _send,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
