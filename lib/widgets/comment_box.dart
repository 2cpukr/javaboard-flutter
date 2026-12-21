import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// 새 댓글에 넣는 사진 한 장이나 동영상 링크 하나(둘 다는 안 됨). 둘 다 없을 수 있습니다.
class CommentMedia {
  const CommentMedia({this.photo, this.videoUrl});

  static const none = CommentMedia();

  final UploadFile? photo;
  final String? videoUrl;
}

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
    this.photos = false,
    this.videos = false,
    this.pickPhoto,
  });

  /// 댓글을 보냅니다(내용, 비밀 여부, 사진이나 동영상 링크). 실패하면 예외를 던집니다.
  final Future<void> Function(String content, bool secret, CommentMedia media)
      onSend;
  final VoidCallback onCancel;
  final Comment? replyTo;
  final Comment? editing;

  /// 비밀 댓글을 고를 수 있는 게시판.
  final bool secretChoice;

  /// 댓글 최대 글자 수(0이면 세지 않음).
  final int maxLength;

  /// 새 댓글에 사진을 넣는 아이콘을 보일지(게시판 설정).
  final bool photos;

  /// 새 댓글에 동영상 링크를 넣는 아이콘을 보일지(게시판 설정).
  final bool videos;

  /// 사진을 고릅니다(시험에서 바꿈). 없으면 사진첩에서 고릅니다.
  final Future<UploadFile?> Function()? pickPhoto;

  @override
  State<CommentBox> createState() => _CommentBoxState();
}

class _CommentBoxState extends State<CommentBox> {
  late final _text = TextEditingController(text: widget.editing?.content ?? '');
  late bool _secret = widget.editing?.secret ?? false;
  final _video = TextEditingController();
  UploadFile? _photo;
  bool _videoOpen = false;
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
    _video.dispose();
    super.dispose();
  }

  /// 사진·동영상은 새 댓글과 답글에만(수정할 때는 바꾸지 않음).
  bool get _media => widget.editing == null;

  Future<void> _choosePhoto() async {
    try {
      final photo = await (widget.pickPhoto ?? _galleryPhoto)();
      if (photo != null && mounted) setState(() => _photo = photo);
    } catch (_) {
      if (mounted) setState(() => _error = '사진을 고를 수 없습니다. 사진 권한을 확인해 주세요.');
    }
  }

  static Future<UploadFile?> _galleryPhoto() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    return picked == null
        ? null
        : UploadFile(picked.name, await picked.readAsBytes());
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final video = _video.text.trim();
      await widget.onSend(
          content,
          _secret,
          _media
              ? CommentMedia(
                  photo: _photo,
                  videoUrl: _videoOpen && video.isNotEmpty ? video : null)
              : CommentMedia.none);
      // 보내고 나면 이 칸은 새 key로 다시 만들어지거나 비워집니다.
      if (mounted) {
        _text.clear();
        _video.clear();
        setState(() {
          _photo = null;
          _videoOpen = false;
        });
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
              if (_photo != null) _photoChip(theme),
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
                  if (_media && widget.photos)
                    IconButton(
                      tooltip: '사진 넣기',
                      isSelected: _photo != null,
                      icon: const Icon(Icons.image_outlined),
                      selectedIcon: const Icon(Icons.image),
                      // 사진과 동영상 링크는 하나만.
                      onPressed: _videoOpen ? null : _choosePhoto,
                    ),
                  if (_media && widget.videos)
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

  /// 고른 사진: 작은 그림과 빼기 버튼.
  Widget _photoChip(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: InputChip(
        avatar: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.memory(
            Uint8List.fromList(_photo!.bytes),
            width: 32,
            height: 32,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 20),
          ),
        ),
        label: const Text('사진 1장'),
        deleteButtonTooltipMessage: '사진 빼기',
        onDeleted: () => setState(() => _photo = null),
      ),
    );
  }
}
