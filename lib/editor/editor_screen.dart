import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../board/board_models.dart';
import '../board/post_notice.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../photo/photo_turn.dart';
import '../photo/upload_toast.dart';
import '../widgets/confirm.dart';
import '../widgets/form_parts.dart';
import '../widgets/toast.dart';
import 'editor_web.dart';

/// 편집기로 쓴 본문: 서버에 보낼 문서, 그 글자, 앱에서 미리 보일 HTML.
class EditorText {
  const EditorText({required this.doc, required this.text, required this.html});

  /// 일반 글자를 줄마다 한 문단인 문서로 바꿉니다.
  factory EditorText.plain(String text) {
    final lines = text.trim().isEmpty ? const [''] : text.split('\n');
    const escape = HtmlEscape(HtmlEscapeMode.element);
    return EditorText(
      doc: jsonEncode({
        'type': 'doc',
        'content': [
          for (final line in lines)
            {
              'type': 'paragraph',
              if (line.isNotEmpty)
                'content': [
                  {'type': 'text', 'text': line}
                ],
            },
        ],
      }),
      text: text,
      html: [for (final line in lines) '<p>${escape.convert(line)}</p>'].join(),
    );
  }

  final String doc;
  final String text;
  final String html;

  /// 서식 없는 문단뿐인지(글자만 남겨도 잃는 것이 없음).
  bool get plain {
    bool simple(Object? node) =>
        node is Map &&
        const {'doc', 'paragraph', 'text', 'hardBreak'}
            .contains(node['type']) &&
        ((node['marks'] as List?) ?? const []).isEmpty &&
        (node['attrs'] as Map?)?['textAlign'] == null &&
        ((node['content'] as List?) ?? const []).every(simple);
    return simple(jsonDecode(doc));
  }

  /// 간단히 쓰기로 바꿀 때 남는 글자(사진·동영상 자리는 뺌, 사진 설명은 남김).
  String get lettersOnly => text
      .split('\n')
      .where((line) => line != '[이미지]' && line != '[동영상]')
      .map((line) => line.startsWith('[이미지] ') ? line.substring(6) : line)
      .join('\n')
      .trim();
}

/// 웹과 같은 편집기를 화면 가득 엽니다(서버의 `/app/editor`를 웹뷰로). 제목은 편집기 위에서 함께 씁니다.
/// 사진은 앱이 고르고 올려서 넘겨주므로 로그인 토큰은 편집기 화면에 들어가지 않습니다. "완료"를 누르면
/// [EditorText]를 돌려줍니다.
class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    required this.api,
    required this.form,
    required this.doc,
    required this.heading,
    required this.title,
    this.notice,
    this.web = WebViewEditor.new,
    this.pick,
    this.onUntouched,
  });

  final ApiClient api;

  /// `GET /api/v1/boards/{code}/editor`: features, colors, uploadUrl, imageMaxBytes.
  final Map<String, dynamic> form;

  /// 시작할 문서(편집기 JSON).
  final String doc;

  /// 화면 이름(글쓰기, 글 수정 …).
  final String heading;

  /// 글쓰기 화면의 제목 칸과 같은 글자.
  final TextEditingController title;

  /// 제목 위에 보일 게시판 안내문.
  final PostNotice? notice;

  final EditorWebMaker web;

  /// 사진을 고릅니다(시험에서 바꿈). [camera]면 찍습니다.
  final Future<List<UploadFile>> Function({required bool camera})? pick;

  /// 이만큼 기다려도 편집기가 열리지 않으면 알립니다.
  static const openWithin = Duration(seconds: 20);

  static Uri pageOf(ApiClient api) => Uri.parse(api.resolve('/app/editor'));

  /// 열린 편집기에서 아무것도 고치지 않고 나갈 때(열지 못했거나 고친 것을 버리면 부르지 않음).
  final VoidCallback? onUntouched;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorWeb _web = widget.web(
      EditorScreen.pageOf(widget.api),
      EditorWebEvents(
          onMessage: _hear,
          onFailed: _fail,
          onTell: (text) async {
            if (mounted) toast(context, text);
          },
          onAsk: _ask));
  Timer? _waiting;
  bool _opened = false;
  bool _failed = false;
  bool _uploading = false;
  Completer<EditorText>? _answer;

  /// 사진 번호마다: 같은 사진의 방향별 번호(0은 처음 사진)와 이 번호의 방향.
  final _turns = <int, (Map<int, int>, int)>{};

  /// 편집기가 연 문서. 이것과 같으면 고친 것이 없습니다.
  late String _start = widget.doc;

  String get _uploadUrl => '${widget.form['uploadUrl'] ?? ''}';

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void dispose() {
    _waiting?.cancel();
    super.dispose();
  }

  void _wait() => _waiting = Timer(EditorScreen.openWithin, _fail);

  void _fail() {
    if (mounted && !_opened) setState(() => _failed = true);
  }

  void _retry() {
    setState(() => _failed = false);
    _waiting?.cancel();
    _wait();
    _web.reload();
  }

  void _hear(Map<String, dynamic> message) {
    if (!mounted) return;
    switch (message['type']) {
      case 'ready':
        _web.call('open', [
          {
            'features': widget.form['features'],
            'colors': widget.form['colors'],
            'uploadUrl': _uploadUrl,
            'turnsImages': true,
            'readsVideos': true,
            'doc': widget.doc,
          }
        ]);
      case 'opened':
        _waiting?.cancel();
        setState(() {
          _opened = true;
          _start = message['doc'] as String? ?? widget.doc;
          _failed = false;
        });
      case 'pickImages':
        _addPhotos();
      case 'turnImage':
        if (message case {'id': final num id, 'quarters': final num quarters}) {
          _turnPhoto(id.toInt(), quarters.toInt());
        }
      case 'readVideo':
        _readVideo('${message['address']}');
      case 'needImage':
        if (message['id'] case final num id) _showPhoto(id.toInt());
      case 'value':
        final answer = _answer;
        _answer = null;
        answer?.complete(EditorText(
            doc: '${message['doc']}',
            text: '${message['text']}',
            html: '${message['html']}'));
    }
  }

  /// 편집기에 보일 사진(작은 사본)을 받아 data: 주소로 만듭니다.
  Future<String> _photo(int id) async {
    final bytes = await widget.api.getBytes('$_uploadUrl/$id?size=small');
    return 'data:${_mime(bytes)};base64,${base64Encode(bytes)}';
  }

  static String _mime(Uint8List bytes) => switch (bytes) {
        [0x89, 0x50, ...] => 'image/png',
        [0x47, 0x49, ...] => 'image/gif',
        [0x52, 0x49, ...] => 'image/webp',
        _ => 'image/jpeg',
      };

  Future<void> _showPhoto(int id) async {
    try {
      final photo = await _photo(id);
      if (mounted) await _web.call('showImage', [id, photo]);
    } catch (_) {
      // 지워졌거나 받지 못한 사진은 빈 자리로 둡니다.
    }
  }

  /// 틱톡 앱에서 공유한 짧은 주소에는 영상 번호가 없어 서버에 물어 넣습니다.
  Future<void> _readVideo(String address) async {
    try {
      final video = await widget.api.get(
              '/api/v1/editor/video?url=${Uri.encodeQueryComponent(address)}')
          as Map<String, dynamic>;
      if (mounted) await _web.call('insertVideo', ['${video['id']}']);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _addPhotos() async {
    if (_uploading) return;
    final camera = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('사진 고르기'),
              onTap: () => Navigator.of(context).pop(false)),
          ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('사진 찍기'),
              onTap: () => Navigator.of(context).pop(true)),
        ]),
      ),
    );
    if (camera == null || !mounted) return;
    final List<UploadFile> photos;
    try {
      photos = await (widget.pick ?? pickPhotos)(camera: camera);
    } catch (e) {
      if (mounted) toast(context, '$e');
      return;
    }
    if (photos.isEmpty || !mounted) return;
    final max = (widget.form['imageMaxBytes'] as num).toInt();
    setState(() => _uploading = true);
    final progress = UploadToast.show(context);
    try {
      for (final picked in photos) {
        final photo = await fitPhoto(picked, maxBytes: max);
        if (photo.bytes.length > max) {
          throw ApiException(413,
              '${photo.name}: 사진은 ${(max / 1024 / 1024).toStringAsFixed(1)}MB까지 넣을 수 있습니다.');
        }
        final saved = await widget.api.upload(
            _uploadUrl, 'file', photo.bytes, photo.name,
            onProgress: progress.update) as Map<String, dynamic>;
        final id = (saved['id'] as num).toInt();
        final shown = await _photo(id);
        if (!mounted) return;
        await _web.call('insertImage', [id, photo.name, shown]);
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      progress.close();
      if (mounted) setState(() => _uploading = false);
    }
  }

  /// 본문 사진을 오른쪽으로 90도씩 [quarters]번 돌려 새로 올리고 그 자리에 넣습니다.
  /// 늘 처음 사진에서 돌리고, 한 번 올린 방향은 다시 올리지 않습니다.
  Future<void> _turnPhoto(int id, int quarters) async {
    if (_uploading) return;
    setState(() => _uploading = true);
    UploadToast? progress;
    try {
      final (ids, at) = _turns[id] ?? (<int, int>{0: id}, 0);
      final wanted = (at + quarters) % 4;
      var turnedId = ids[wanted];
      if (turnedId == null) {
        final photo = await widget.api.getBytes('$_uploadUrl/${ids[0]}');
        if (!canTurnPhoto(photo)) {
          throw ApiException(415, 'JPEG와 PNG 사진만 돌릴 수 있습니다.');
        }
        final turned = await turnPhoto(photo, wanted);
        if (turned == null) throw ApiException(415, '사진을 돌리지 못했습니다.');
        if (!mounted) return;
        progress = UploadToast.show(context);
        final saved = await widget.api.upload(_uploadUrl, 'file', turned,
            _mime(turned) == 'image/png' ? 'photo.png' : 'photo.jpg',
            onProgress: progress.update) as Map<String, dynamic>;
        turnedId = (saved['id'] as num).toInt();
        ids[wanted] = turnedId;
      }
      _turns[id] = (ids, at);
      _turns[turnedId] = (ids, wanted);
      final shown = await _photo(turnedId);
      if (mounted) await _web.call('replaceImage', [id, turnedId, shown]);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      progress?.close();
      if (mounted) setState(() => _uploading = false);
    }
  }

  /// 링크와 동영상 주소를 묻습니다(편집기 화면의 물음 그대로).
  Future<String?> _ask(String question, String start) async {
    if (!mounted) return null;
    final input = TextEditingController(text: start);
    final answer = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        content: TextField(
            controller: input,
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration:
                InputDecoration(helperText: question, helperMaxLines: 3)),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(input.text),
              child: const Text('확인')),
        ],
      ),
    );
    return answer;
  }

  Future<EditorText> _value() {
    final answer = _answer ??= Completer<EditorText>();
    _web.call('send');
    return answer.future;
  }

  Future<void> _done() async {
    final text = await _value();
    if (mounted) Navigator.of(context).pop(text.doc == _start ? null : text);
  }

  /// 뒤로 가면 쓰던 것을 지킵니다: 바뀐 것이 있으면 버릴지 묻습니다.
  Future<void> _leave() async {
    if (_opened) {
      final now = await _value();
      if (!mounted) return;
      if (now.doc == _start) {
        widget.onUntouched?.call();
      } else if (!await confirm(context, '이 화면에서 고친 내용을 버릴까요?',
          action: '버리기', keep: '계속 쓰기')) {
        return;
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  Widget _failure(BuildContext context) => ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('편집기를 열지 못했습니다.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _retry, child: const Text('다시 열기')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: Scaffold(
          appBar: AppBar(title: Text(widget.heading), actions: [
            IconButton(
              tooltip: '사진 넣기',
              icon: const Icon(Icons.image_outlined),
              onPressed: _opened && !_uploading ? _addPhotos : null,
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                  onPressed: _opened && !_uploading ? _done : null,
                  child: Text(_uploading ? '올리는 중…' : '완료')),
            ),
          ]),
          body: SafeArea(
            top: false,
            child: Column(children: [
              // 편집기는 자기 안에서만 내려가 띠가 늘 떠 있으니, 자판이 올라와도 쓸 자리가 남게 짧게 둡니다.
              if (widget.notice case final notice?)
                PostNoticeBand(notice, lines: 3),
              TitleField(widget.title),
              Divider(
                  height: 1,
                  color: Theme.of(context).colorScheme.outlineVariant),
              Expanded(
                child: Stack(children: [
                  Positioned.fill(child: _web.view),
                  if (_failed)
                    Positioned.fill(child: _failure(context))
                  else if (!_opened)
                    const Center(child: CircularProgressIndicator()),
                ]),
              ),
            ]),
          ),
        ),
      );
}
