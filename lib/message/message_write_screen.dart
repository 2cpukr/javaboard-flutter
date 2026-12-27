import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../board/feed_row.dart';
import '../photo/chosen_file.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../photo/photo_turn.dart';
import '../photo/upload_toast.dart';
import '../widgets/error_bar.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';
import '../widgets/toast.dart';

/// 쪽지 쓰기. 받는 사람은 닉네임을 한 명씩 확인해 넣거나 최근 주고받은 회원에서 고릅니다.
/// 닉네임 메뉴에서 오면 [toKey](회원 공개 ID), 답장이면 [to](보낸 회원)와 [replyTo](쪽지 번호)를 줍니다.
class MessageWriteScreen extends StatefulWidget {
  const MessageWriteScreen(
      {super.key,
      required this.session,
      this.to,
      this.toKey,
      this.replyTo,
      this.title,
      this.pickPhotos});

  final Session session;
  final String? to;
  final String? toKey;
  final int? replyTo;

  /// 처음 넣어 둘 제목(중고장터 글에서 쓰는 쪽지는 그 글 제목). 고칠 수 있습니다.
  final String? title;

  /// 붙일 사진을 고르거나([camera]면) 찍습니다(시험에서 바꿈).
  final Future<List<UploadFile>> Function({required bool camera})? pickPhotos;

  @override
  State<MessageWriteScreen> createState() => _MessageWriteScreenState();
}

class _MessageWriteScreenState extends State<MessageWriteScreen> {
  final _to = TextEditingController();
  late final _title = TextEditingController(text: widget.title);
  final _content = TextEditingController();
  final _toFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _contentFocus = FocusNode();
  String _notice = '';
  int _maxRecipients = 10;
  late final _names = [if (widget.to case final to?) to];
  List<String> _recent = const [];

  /// 답장일 때 넣을 수 있는 바로 앞 쪽지(서버가 만든 글).
  String _quote = '';

  /// 한 통에 붙일 수 있는 사진 수(0이면 붙일 수 없는 사이트)와 한 장의 최대 크기.
  int _photoMax = 0;
  int _photoMaxBytes = 0;
  final _photos = <UploadFile>[];
  final _photoButtons = GlobalKey();

  /// 고른 사진을 읽고 줄이는 중.
  bool _adding = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in [_title, _content]) {
      field.addListener(() => setState(() {}));
    }
    _toFocus.addListener(_toFocusChanged);
    _prepare();
  }

  @override
  void dispose() {
    _to.dispose();
    _title.dispose();
    _content.dispose();
    _toFocus.dispose();
    _titleFocus.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  /// 적던 닉네임은 다른 칸으로 가면 바로 확인합니다(웹과 같음). 없는 닉네임을 내용까지 다 쓴 뒤에야
  /// 알지 않게 합니다.
  void _toFocusChanged() {
    setState(() {});
    if (!_toFocus.hasFocus) _addTyped();
  }

  /// 받는 사람·답장 제목·안내 문구를 서버에서 받습니다. 실패해도 그대로 쓸 수 있습니다.
  Future<void> _prepare() async {
    final query = {
      if (widget.to != null) 'to': widget.to!,
      if (widget.toKey != null) 'toKey': widget.toKey!,
      if (widget.replyTo != null) 'reply': '${widget.replyTo}',
    };
    try {
      final json = await widget.session.api.get(
          Uri(path: '/api/v1/messages/compose', queryParameters: query)
              .toString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        for (final name
            in ((json['recipients'] as List?) ?? const []).cast<String>()) {
          if (!_names.contains(name)) _names.add(name);
        }
        _recent = ((json['recent'] as List?) ?? const []).cast();
        _quote = (json['quote'] as String?) ?? '';
        _start = widget.title ?? (json['title'] as String?) ?? '';
        // 느린 서버의 답이 그새 쓴 제목을 지우지 않게 합니다.
        if (_title.text.isEmpty) _title.text = _start;
        _notice = (json['notice'] as String?) ?? '';
        _maxRecipients = (json['maxRecipients'] as num?)?.toInt() ?? 10;
        _photoMax = (json['photoMax'] as num?)?.toInt() ?? 0;
        _photoMaxBytes = (json['photoMaxBytes'] as num?)?.toInt() ?? 0;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      // 지금 보낼 수 없으면(가입 뒤 기다림, 하루 한도) 다 쓴 뒤가 아니라 여기서 알립니다.
      setState(() => e.statusCode == 429 && !_typed
          ? _refusal = e.message
          : _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// 지금은 쪽지를 보낼 수 없는 까닭. 있으면 쓰는 칸 대신 보입니다.
  String? _refusal;

  final _once = RequestKey();

  bool get _quoted => _quote.isNotEmpty && _content.text.contains(_quote);

  /// 받은 쪽지의 내용을 내 글 아래에 넣습니다. 커서는 내 글 끝에 둡니다(웹과 같음).
  void _putQuote() {
    final at = _content.text.length;
    _content.value = TextEditingValue(
        text: '${_content.text}$_quote',
        selection: TextSelection.collapsed(offset: at));
  }

  /// 열 때의 제목. 이것과 다르거나 내용이 있으면 쓰던 쪽지가 있는 것입니다.
  late String _start = widget.title ?? '';

  bool get _typed =>
      _photos.isNotEmpty ||
      _content.text.trim().isNotEmpty ||
      _title.text.trim() != _start.trim();

  Future<void> _leave() async {
    if (await confirm(context, '쓰던 쪽지를 버릴까요?', action: '버리기', keep: '계속 쓰기') &&
        mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 받는 사람에 넣습니다. 이미 있거나 자리가 없으면 이유를 보이고 false.
  bool _add(String name) {
    final refused = _names.contains(name)
        ? '$name님은 이미 추가했습니다.'
        : _names.length >= _maxRecipients
            ? '받는 사람은 한 번에 $_maxRecipients명까지 지정할 수 있습니다.'
            : null;
    setState(() {
      _error = refused;
      if (refused == null) _names.add(name);
    });
    return refused == null;
  }

  /// 최근 주고받은 회원에서 고릅니다. 그 이름을 적던 중이었으면 적던 글자는 지웁니다.
  void _pickRecent(String name) {
    final typed = _to.text.trim().toLowerCase();
    if (_add(name) && name.toLowerCase().contains(typed)) _to.clear();
  }

  /// 적은 닉네임이 쪽지를 받을 수 있는지 서버에 묻고 넣습니다. 빈 칸이면 그대로 둡니다.
  Future<bool> _addTyped() async {
    final typed = _to.text.trim();
    if (typed.isEmpty) return true;
    try {
      final answer = await widget.session.api.get(
          '/api/v1/messages/recipients/check?nickname=${Uri.encodeQueryComponent(typed)}');
      if (!mounted) return false;
      // 그새 이미 들어갔거나(칸을 나가자마자 보내기, 최근 회원에서 고르기) 고쳐 적었으면 이 답은 버립니다.
      final now = _to.text.trim();
      if (now != typed) return now.isEmpty;
      if (answer['available'] != true) {
        setState(() => _error = '$typed: 쪽지를 받을 수 없는 회원입니다.');
        return false;
      }
      if (!_add((answer['nickname'] as String?) ?? typed)) return false;
      _to.clear();
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return false;
    }
  }

  /// 자판의 "다음": 적은 닉네임을 넣고 제목으로 갑니다. 넣지 못하면 고칠 수 있게 그 칸에 남습니다.
  /// 확인하는 동안 다른 칸으로 옮겨 갔으면 그 칸에 둡니다.
  Future<void> _next() async {
    if (await _addTyped() && mounted && _toFocus.hasFocus) {
      _titleFocus.requestFocus();
    }
  }

  /// 사진을 붙입니다. 너무 큰 사진은 줄이고, 자리보다 많이 고르면 앞의 것만 붙입니다.
  Future<void> _addPhotos({bool camera = false}) async {
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      for (final photo
          in await (widget.pickPhotos ?? pickPhotos)(camera: camera)) {
        if (_photos.length >= _photoMax) {
          _error = '사진은 $_photoMax장까지 붙일 수 있습니다.';
          break;
        }
        final ready = await fitPhoto(photo,
            maxBytes:
                _photoMaxBytes < _photoBytes ? _photoMaxBytes : _photoBytes);
        if (!mounted) return;
        setState(() => _photos.add(ready));
      }
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  /// 글에 넣는 사진과 같은 크기로 줄입니다(폰의 데이터와 하루 업로드 한도를 아낌).
  static const _photoBytes = 5 * 1024 * 1024;

  Future<void> _turn(UploadFile photo) async {
    final turned = await turnPhoto(photo.bytes, 1);
    if (!mounted) return;
    final at = _photos.indexOf(photo);
    if (turned == null) {
      toast(context, '사진을 돌리지 못했습니다.');
    } else if (at >= 0) {
      setState(() => _photos[at] = UploadFile(photo.name, turned));
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _addTyped() || !mounted) return;
      final empty = [
        if (_names.isEmpty) '받는 사람',
        if (_title.text.trim().isEmpty) '제목',
        if (_content.text.trim().isEmpty) '내용',
      ];
      if (empty.isNotEmpty) {
        setState(() => _error = '${empty.join(', ')}을 입력해 주세요.');
        return;
      }
      const path = '/api/v1/messages';
      final message = {
        'recipients': _names,
        'title': _title.text.trim(),
        'content': _content.text,
      };
      if (_photos.isEmpty) {
        await widget.session.api.postOnce(_once, path, message);
      } else {
        final progress = UploadToast.show(context, near: _photoButtons);
        try {
          await widget.session.api.sendWithFiles(
              'POST', path, 'message', message, _photos,
              onProgress: progress.update, once: _once);
        } finally {
          progress.close();
        }
      }
      if (mounted) {
        toast(context, '쪽지 ${_names.length}통을 보냈습니다.');
        Navigator.of(context).pop(true);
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
    final answer = widget.replyTo != null && _names.isNotEmpty;
    return PopScope(
      canPop: _busy || !_typed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.replyTo != null ? '답장' : '쪽지 쓰기'),
        ),
        body: _refusal != null
            ? Center(
                child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_refusal!, textAlign: TextAlign.center)))
            : Column(children: [
                // 맨 위에 두어 자판이 올라와 있어도 보입니다.
                if (_error != null) ErrorBar(_error!),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (answer)
                        Text.rich(TextSpan(children: [
                          TextSpan(
                              text: '받는 사람  ',
                              style: theme.textTheme.bodySmall),
                          TextSpan(
                              text: _names.join(', '),
                              style: theme.textTheme.bodyLarge),
                        ]))
                      else
                        ..._recipients(theme),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _title,
                        focusNode: _titleFocus,
                        decoration:
                            const InputDecoration(label: RequiredLabel('제목')),
                        textInputAction: TextInputAction.next,
                        // 사이에 있는 "이전 내용 가져오기"로 가지 않고 바로 내용으로.
                        onEditingComplete: _contentFocus.requestFocus,
                      ),
                      if (_quote.isNotEmpty)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: _quoted ? null : _putQuote,
                            child: const Text('이전 내용 가져오기'),
                          ),
                        )
                      else
                        const SizedBox(height: 12),
                      _contentBox(theme),
                      const SizedBox(height: 8),
                      _buttons(),
                      for (final photo in _photos)
                        ChosenFile(
                          photo,
                          onTurn: _busy ? null : () => _turn(photo),
                          onRemove: _busy
                              ? null
                              : () => setState(() => _photos.remove(photo)),
                        ),
                      if (_notice.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(_notice,
                              style: ArticleTile.metaStyle(context)),
                        ),
                    ],
                  ),
                ),
              ]),
      ),
    );
  }

  /// 내용 칸. 글자 수는 칸 안 오른쪽 아래에 있습니다(웹과 같음).
  Widget _contentBox(ThemeData theme) {
    final max = widget.session.maxMessageLength;
    final length = _content.text.length;
    return Stack(children: [
      TextField(
        controller: _content,
        focusNode: _contentFocus,
        minLines: 8,
        maxLines: null,
        decoration: const InputDecoration(
          label: RequiredLabel('내용'),
          alignLabelWithHint: true,
          border: OutlineInputBorder(),
          contentPadding: EdgeInsets.fromLTRB(12, 16, 12, 32),
        ),
      ),
      if (max > 0)
        Positioned(
          right: 12,
          bottom: 8,
          child: IgnorePointer(
            child: Text('$length / $max',
                style: length > max
                    ? ArticleTile.metaStyle(context)
                        ?.copyWith(color: theme.colorScheme.error)
                    : ArticleTile.metaStyle(context)),
          ),
        ),
    ]);
  }

  /// 내용 아래의 한 줄: 사진(그림만), 취소, 보내기. 고른 사진은 그 아래, 안내 글은 맨 아래입니다(웹과 같음).
  /// 폰의 글자를 아주 크게 해서 한 줄에 안 들어갈 때만 두 줄이 됩니다.
  Widget _buttons() {
    final full = _busy || _adding || _photos.length >= _photoMax;
    return Wrap(
      alignment: _photoMax > 0 ? WrapAlignment.spaceBetween : WrapAlignment.end,
      children: [
        if (_photoMax > 0)
          Row(key: _photoButtons, mainAxisSize: MainAxisSize.min, children: [
            IconButton.outlined(
              tooltip: '사진',
              onPressed: full ? null : _addPhotos,
              icon: const Icon(Icons.image_outlined),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: '사진 찍기',
              onPressed: full ? null : () => _addPhotos(camera: true),
              icon: const Icon(Icons.photo_camera_outlined),
            ),
          ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          OutlinedButton(
              onPressed: _busy ? null : () => Navigator.of(context).maybePop(),
              child: const Text('취소')),
          const SizedBox(width: 8),
          FilledButton(
              onPressed: _busy || _adding ? null : _send,
              child: const Text('보내기')),
        ]),
      ],
    );
  }

  /// 새 쪽지의 받는 사람: 고른 회원이 칸 안에 이름표로 들어가고 그 뒤에 닉네임을 적습니다(웹과 같음).
  /// 회원의 이름을 눌러 왔으면 누구에게 쓸지 정해진 것이라 최근 주고받은 회원은 보이지 않습니다.
  List<Widget> _recipients(ThemeData theme) {
    final recent = [
      if (widget.toKey == null)
        for (final name in _recent)
          if (!_names.contains(name)) name
    ];
    return [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _toFocus.requestFocus,
        child: InputDecorator(
          isFocused: _toFocus.hasFocus,
          isEmpty: _names.isEmpty && _to.text.isEmpty,
          // 이름표와 칸은 누르기 쉽게 이미 높이가 48이라 위아래를 더 띄우지 않습니다.
          decoration: const InputDecoration(
              contentPadding: EdgeInsets.zero,
              label: ExcludeSemantics(child: RequiredLabel('받는 사람'))),
          child: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final name in _names)
                InputChip(
                  label: Text(name),
                  deleteButtonTooltipMessage: '$name 빼기',
                  onDeleted: () => setState(() => _names.remove(name)),
                ),
              IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 80),
                  child: Semantics(
                    label: '받는 사람 닉네임 (필수)',
                    hint: '한 번에 $_maxRecipients명까지, 서로 보이지 않습니다.',
                    child: TextField(
                      controller: _to,
                      focusNode: _toFocus,
                      decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 12)),
                      textInputAction: TextInputAction.next,
                      // 고쳐 적기 시작하면 앞의 오류를 치웁니다.
                      onChanged: (_) => setState(() => _error = null),
                      onEditingComplete: _to.clearComposing,
                      onSubmitted: (_) => _next(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (recent.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('최근 주고받은 회원', style: theme.textTheme.bodySmall),
        Wrap(spacing: 8, children: [
          for (final name in recent)
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: Text(name),
              onPressed: () => _pickRecent(name),
            ),
        ]),
      ],
    ];
  }
}
