import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import 'article_models.dart';

/// 댓글에 넣는 사진 한 장이나 동영상 링크 하나(둘 다는 안 됨). 둘 다 없을 수 있습니다.
class CommentMedia {
  const CommentMedia(
      {this.photo,
      this.videoUrl,
      this.removePhoto = false,
      this.removeVideo = false});

  static const none = CommentMedia();

  final UploadFile? photo;
  final String? videoUrl;

  /// 고치는 댓글에 있던 사진을 지웁니다(새 [photo]가 있으면 그것으로 바뀜).
  final bool removePhoto;

  /// 고치는 댓글에 있던 동영상 링크를 지웁니다.
  final bool removeVideo;
}

/// 글 보기 화면 아래의 댓글 쓰기 칸. 답글·수정 중이면 위에 누구에게 쓰는지 보여 줍니다.
/// 쓰는 동안에는 글자가 화면 폭을 다 쓰고 아이콘은 그 아래 줄로 갑니다.
class CommentBox extends StatefulWidget {
  const CommentBox({
    super.key,
    required this.focusNode,
    required this.onSend,
    required this.onCancel,
    this.onTyped,
    this.replyTo,
    this.editing,
    this.editingPhoto,
    this.secretChoice = false,
    this.secretReplies = false,
    this.secretReaders,
    this.maxLength = 0,
    this.photos = false,
    this.videos = false,
    this.pickPhoto,
  });

  final FocusNode focusNode;

  /// 댓글을 보냅니다(내용, 비밀 여부, 사진이나 동영상 링크). 실패하면 예외를 던집니다.
  final Future<void> Function(String content, bool secret, CommentMedia media)
      onSend;
  final VoidCallback onCancel;

  /// 쓰던 것이 생기거나 없어지면 알립니다(버리기 전에 묻게).
  final ValueChanged<bool>? onTyped;
  final Comment? replyTo;
  final Comment? editing;

  /// 고치는 댓글에 지금 있는 사진의 작은 그림. 사진이 없는 댓글이면 null.
  final Widget? editingPhoto;

  /// 비밀 댓글을 고를 수 있는 게시판.
  final bool secretChoice;

  /// 비밀 댓글에 다는 답글은 비밀글로 시작합니다(답글을 받는 사람도 보는 게시판).
  final bool secretReplies;

  /// 비밀글로 켰을 때 빈 칸에 보일, 볼 사람(예: "나와 글쓴이, 관리자만 봅니다").
  final String? secretReaders;

  /// 댓글 최대 글자 수(0이면 세지 않음).
  final int maxLength;

  /// 댓글에 사진을 넣는 아이콘을 보일지(게시판 설정).
  final bool photos;

  /// 댓글에 동영상 링크를 넣는 아이콘을 보일지(게시판 설정).
  final bool videos;

  /// 사진을 고릅니다(시험에서 바꿈). 없으면 앨범에서 고릅니다.
  final Future<UploadFile?> Function()? pickPhoto;

  @override
  State<CommentBox> createState() => _CommentBoxState();
}

class _CommentBoxState extends State<CommentBox> {
  /// 댓글 사진은 이보다 크면 줄여 보냅니다(웹과 같음).
  static const _photoBytes = 1024 * 1024;
  static const _photoWidth = 2000;

  late final _text = TextEditingController(text: widget.editing?.content ?? '');
  late bool _secret = widget.editing?.secret ?? false;
  final _video = TextEditingController();
  UploadFile? _photo;

  /// 고치는 댓글에 있던 사진이나 동영상 링크(하나만 있음)를 지웠는지. 저장해야 정말 지워집니다.
  bool _removed = false;
  bool _videoOpen = false;
  bool _busy = false;
  String? _error;
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    for (final field in [_text, _video, widget.focusNode]) {
      field.addListener(_changed);
    }
  }

  /// 비밀 댓글의 답글이라 저절로 켠 비밀글. 답글을 그만두거나 보내면 도로 끕니다.
  bool _secretForReply = false;

  @override
  void didUpdateWidget(CommentBox old) {
    super.didUpdateWidget(old);
    if (widget.replyTo?.id == old.replyTo?.id) return;
    if (_secretForReply) _secret = _secretForReply = false;
    if (widget.secretChoice &&
        widget.secretReplies &&
        !_secret &&
        (widget.replyTo?.secret ?? false)) {
      _secret = _secretForReply = true;
    }
  }

  /// 쓰던 것(글, 사진, 동영상 링크)이 바뀌었습니다.
  void _changed() {
    setState(() {});
    final typed = _photo != null ||
        _removed ||
        _video.text.trim().isNotEmpty ||
        _text.text.trim() != (widget.editing?.content ?? '').trim();
    if (typed != _typed) widget.onTyped?.call(_typed = typed);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_changed);
    _text.dispose();
    _video.dispose();
    super.dispose();
  }

  bool get _new => widget.editing == null;

  /// 고치는 댓글에 있던 사진이 아직 그대로 있는지.
  bool get _keptPhoto => widget.editingPhoto != null && !_removed;

  /// 고치는 댓글에 있던 동영상 링크가 아직 그대로 있는지.
  bool get _keptVideo => widget.editing?.video != null && !_removed;

  /// 고칠 때는 아무것도 없을 때만(지운 뒤에도) 넣습니다. 바꾸려면 지우고 다시 넣습니다(웹과 같음).
  bool get _canAdd => _new || !_keptPhoto && !_keptVideo && _photo == null;

  Future<void> _choosePhoto() async {
    try {
      final photo = await (widget.pickPhoto ?? _fromAlbum)();
      if (photo == null || !mounted) return;
      _photo = photo;
      _error = null;
      _changed();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  static Future<UploadFile?> _fromAlbum() async =>
      (await pickPhotos(many: false)).firstOrNull;

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final video = _video.text.trim();
      final photo = switch (_photo) {
        null => null,
        final picked =>
          await fitPhoto(picked, maxBytes: _photoBytes, maxWidth: _photoWidth),
      };
      await widget.onSend(
          content,
          _secret,
          CommentMedia(
              photo: photo,
              videoUrl: _videoOpen && video.isNotEmpty ? video : null,
              removePhoto: _removed && widget.editing?.video == null,
              removeVideo: _removed && widget.editing?.video != null));
      // 다음 댓글을 쓰게 비웁니다. 고치던 칸은 저장하면 새 칸으로 바뀝니다.
      if (mounted && _new) {
        _photo = null;
        _videoOpen = false;
        _text.clear();
        _video.clear();
      }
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
    final icons = [
      if (widget.photos && _canAdd)
        IconButton(
          tooltip: '사진 넣기',
          isSelected: _photo != null,
          icon: const Icon(Icons.image_outlined),
          selectedIcon: const Icon(Icons.image),
          // 사진과 동영상 링크는 하나만.
          onPressed: _videoOpen ? null : _choosePhoto,
        ),
      if (widget.videos && _canAdd)
        IconButton(
          tooltip: _videoOpen ? '동영상 링크 빼기' : '동영상 링크 넣기',
          isSelected: _videoOpen,
          icon: const Icon(Icons.videocam_outlined),
          selectedIcon: const Icon(Icons.videocam),
          onPressed: _photo != null
              ? null
              : () => setState(() {
                    _videoOpen = !_videoOpen;
                    if (!_videoOpen) _video.clear();
                  }),
        ),
      if (widget.secretChoice)
        IconButton(
          tooltip: _secret ? '비밀글 끄기' : '비밀글로 쓰기',
          isSelected: _secret,
          icon: const Icon(Icons.lock_open_outlined),
          selectedIcon: const Icon(Icons.lock),
          onPressed: () => setState(() {
            _secret = !_secret;
            _secretForReply = false;
          }),
        ),
    ];
    final send = IconButton(
      tooltip: widget.editing != null ? '수정' : '댓글',
      icon: _busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.send),
      onPressed: _busy || over || _text.text.trim().isEmpty ? null : _send,
    );
    final wide = icons.isNotEmpty &&
        (widget.focusNode.hasFocus || _text.text.isNotEmpty);
    final target = widget.editing != null
        ? '댓글 수정'
        : widget.replyTo != null
            ? '${widget.replyTo!.author.name}님에게 댓글'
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
              if (_photo != null)
                _chip(
                  '사진 1장',
                  Image.memory(
                    Uint8List.fromList(_photo!.bytes),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Icon(Icons.image, size: 20),
                  ),
                  remove: '사진 빼기',
                  onRemove: () => _photo = null,
                )
              else if (_keptPhoto)
                _chip(
                  '사진 1장',
                  widget.editingPhoto!,
                  remove: '사진 삭제',
                  onRemove: () => _removed = true,
                )
              else if (_keptVideo)
                _chip(
                  '동영상 링크',
                  const Icon(Icons.play_arrow, size: 20),
                  remove: '동영상 링크 삭제',
                  onRemove: () => _removed = true,
                ),
              if (_videoOpen)
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 4, bottom: 4),
                  child: TextField(
                    controller: _video,
                    keyboardType: TextInputType.url,
                    autofocus: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: '동영상 링크 (유튜브·쇼츠·틱톡·릴스)',
                      hintText: 'https://',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      focusNode: widget.focusNode,
                      minLines: 1,
                      maxLines: 5,
                      decoration: InputDecoration(
                        hintText: _secret && widget.secretReaders != null
                            ? widget.secretReaders
                            : '댓글을 입력하세요',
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
                  if (!wide) ...[...icons, send],
                ],
              ),
              if (wide) Row(children: [...icons, const Spacer(), send]),
            ],
          ),
        ),
      ),
    );
  }

  /// 고른 사진이나 고치는 댓글에 있던 사진·동영상 링크: 작은 그림과 이름, ✕.
  Widget _chip(String name, Widget image,
      {required String remove, required VoidCallback onRemove}) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: InputChip(
        avatar: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox.square(dimension: 32, child: image),
        ),
        label: Text(name),
        deleteButtonTooltipMessage: remove,
        onDeleted: () {
          onRemove();
          _changed();
        },
      ),
    );
  }
}
