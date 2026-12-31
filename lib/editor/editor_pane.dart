import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../photo/photo_turn.dart';
import '../photo/upload_toast.dart';
import '../widgets/toast.dart';
import 'editor_text.dart';
import 'editor_web.dart';

/// 글쓰기 화면의 본문 자리에 여는 웹과 같은 편집기(서버의 `/app/editor`를 웹뷰로). 사진은 앱이 고르고 올려서
/// 넘겨주므로 로그인 토큰은 편집기 화면에 들어가지 않습니다. 쓴 것은 글쓰기 화면이 [EditorPaneState.value]로 묻습니다.
class EditorPane extends StatefulWidget {
  const EditorPane({
    super.key,
    required this.api,
    required this.form,
    required this.doc,
    required this.onChanged,
    required this.onPlain,
    this.onLinks,
    this.web = WebViewEditor.new,
    this.pick,
  });

  final ApiClient api;

  /// `GET /api/v1/boards/{code}/editor`: features, colors, uploadUrl, imageMaxBytes.
  final Map<String, dynamic> form;

  /// 시작할 문서(편집기 JSON).
  final String doc;

  /// 열렸거나, 사진을 올리기 시작했거나 끝냈거나, 글자 수가 바뀌었을 때.
  final VoidCallback onChanged;

  /// 편집기를 열지 못했을 때 "간단히 쓰기"를 누르면.
  final VoidCallback onPlain;

  /// 본문이 바뀔 때 한 줄에 홀로 있는 주소들. 옛 서버의 편집기는 알려 주지 않습니다.
  final ValueChanged<List<String>>? onLinks;

  final EditorWebMaker web;

  /// 사진을 고릅니다(시험에서 바꿈). [camera]면 찍습니다.
  final Future<List<UploadFile>> Function({required bool camera})? pick;

  /// 이만큼 기다려도 편집기가 열리지 않으면 알립니다.
  static const openWithin = Duration(seconds: 20);

  /// 편집기가 이만큼 답하지 않으면 쓴 것을 받지 못한 것입니다.
  static const answerWithin = Duration(seconds: 10);

  static Uri pageOf(ApiClient api) => Uri.parse(api.resolve('/app/editor'));

  @override
  State<EditorPane> createState() => EditorPaneState();
}

class EditorPaneState extends State<EditorPane> {
  late final EditorWeb _web = widget.web(
      EditorPane.pageOf(widget.api),
      EditorWebEvents(
          onMessage: _hear,
          onFailed: _fail,
          onTell: (text) async {
            if (mounted) toast(context, text);
          },
          onAsk: _ask));
  Timer? _waiting;

  /// 편집기가 열려 쓸 수 있는지.
  bool get opened => _opened;
  bool _opened = false;
  bool _failed = false;

  /// 본문 사진을 올리는 중인지. 다 올라가야 글을 보낼 수 있습니다.
  bool get uploading => _uploading;
  bool _uploading = false;

  /// 지금 본문의 글자 수. 알려 주지 않는 옛 서버면 null.
  int? get length => _length;
  int? _length;
  Completer<EditorText>? _answer;

  /// 사진 번호마다: 같은 사진의 방향별 번호(0은 처음 사진)와 이 번호의 방향.
  final _turns = <int, (Map<int, int>, int)>{};

  /// 편집기가 연 문서. 이것과 같으면 고친 것이 없습니다.
  String get start => _start;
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

  void _wait() => _waiting = Timer(EditorPane.openWithin, _fail);

  void _fail() {
    if (mounted && !_opened) setState(() => _failed = true);
  }

  void _retry() {
    setState(() => _failed = false);
    _waiting?.cancel();
    _wait();
    _web.reload();
  }

  /// 값을 바꾸고 글쓰기 화면에도 알립니다.
  void _tell(VoidCallback change) {
    setState(change);
    widget.onChanged();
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
        _tell(() {
          _opened = true;
          _start = message['doc'] as String? ?? widget.doc;
          _failed = false;
        });
      case 'length':
        _tell(() => _length = (message['length'] as num?)?.toInt());
        if (message['links'] case final List links) {
          widget.onLinks?.call(links.cast<String>());
        }
      case 'pickImages':
        addPhotos();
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
        answer?.complete(
            EditorText(doc: '${message['doc']}', text: '${message['text']}'));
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

  /// 사진을 고르거나([camera]면) 찍어 커서 자리에 넣습니다.
  Future<void> addPhotos({bool camera = false}) async {
    if (!_opened || _uploading) return;
    final List<UploadFile> photos;
    try {
      photos = await (widget.pick ?? pickPhotos)(camera: camera);
    } catch (e) {
      if (mounted) toast(context, '$e');
      return;
    }
    if (photos.isEmpty || !mounted) return;
    final max = (widget.form['imageMaxBytes'] as num).toInt();
    _tell(() => _uploading = true);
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
      if (mounted) _tell(() => _uploading = false);
    }
  }

  /// 본문 사진을 오른쪽으로 90도씩 [quarters]번 돌려 새로 올리고 그 자리에 넣습니다.
  /// 늘 처음 사진에서 돌리고, 한 번 올린 방향은 다시 올리지 않습니다.
  Future<void> _turnPhoto(int id, int quarters) async {
    if (_uploading) return;
    _tell(() => _uploading = true);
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
      if (mounted) _tell(() => _uploading = false);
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

  /// 지금까지 쓴 본문을 편집기에 묻습니다. 답이 없으면 까닭을 던집니다.
  Future<EditorText> value() {
    final answer = _answer ??= Completer<EditorText>();
    _web.call('send');
    return answer.future.timeout(EditorPane.answerWithin, onTimeout: () {
      if (_answer == answer) _answer = null;
      throw ApiException(0, '본문을 받지 못했습니다. 다시 눌러 주세요.');
    });
  }

  Widget _failure(BuildContext context) => ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('편집기를 열지 못했습니다.'),
            const SizedBox(height: 12),
            FilledButton(onPressed: _retry, child: const Text('다시 열기')),
            TextButton(onPressed: widget.onPlain, child: const Text('간단히 쓰기')),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(child: _web.view),
        if (_failed)
          Positioned.fill(child: _failure(context))
        else if (!_opened)
          const Center(child: CircularProgressIndicator()),
      ]);
}
