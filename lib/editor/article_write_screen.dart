import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../board/article_models.dart';
import '../board/board_models.dart';
import '../board/post_notice.dart';
import '../board/write_wait.dart';
import '../giveaway/giveaway_form_screen.dart';
import '../photo/chosen_file.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../photo/photo_turn.dart';
import '../photo/upload_toast.dart';
import '../poll/poll_form_screen.dart';
import '../widgets/confirm.dart';
import '../widgets/error_bar.dart';
import '../widgets/faint_color.dart';
import '../widgets/form_parts.dart';
import '../widgets/note_button.dart';
import '../widgets/toast.dart';
import 'editor_pane.dart';
import 'editor_text.dart';
import 'editor_web.dart';
import 'link_note.dart';
import 'part_row.dart';
import 'skin_field.dart';
import 'write_foot.dart';

/// 글쓰기·답글·수정·끌어 올리기 화면. 제목부터 올리기까지 한 화면입니다(사용자 결정 2026-12-28): 위에 제목과
/// 스킨이 받는 칸, 가운데에 본문, 맨 아래 한 줄에 파일·비밀글·글자 수([WriteFoot]). 웹편집기 게시판이면 본문이
/// 웹과 같은 편집기([EditorPane])이고, ⋮에서 "간단히 쓰기"를 골라 글자로만 쓸 수도 있습니다. 글자로만 쓴 글을 고칠
/// 때는 간단히로 시작합니다. 끝나면 글 번호(수정은 그 글 번호)를 돌려줍니다.
class ArticleWriteScreen extends StatefulWidget {
  const ArticleWriteScreen({
    super.key,
    required this.session,
    required this.boardCode,
    required this.board,
    this.replyTo,
    this.editing,
    this.relisting,
    this.note,
    this.editorWeb = WebViewEditor.new,
    this.pickPhotos,
    this.pickFiles,
  });

  final Session session;
  final String boardCode;
  final BoardInfo board;

  /// 답글이면 원글 번호.
  final int? replyTo;

  /// 수정이면 고칠 글.
  final ArticleDetail? editing;

  /// 끌어 올리기면 지난 글(중고장터의 끝난 글). 제목·내용·첨부를 채워 새 글로 씁니다.
  final ArticleDetail? relisting;

  /// 제목 칸의 물음표로 보일 안내(끌어 올리기의 포인트 안내). 새 글과 답글은 [postCost]로 묻습니다.
  final String? note;

  /// 편집기를 여는 웹뷰(시험에서 바꿈).
  final EditorWebMaker editorWeb;

  /// 붙일 사진을 고르거나([camera]면) 찍습니다. 파일은 [pickFiles](둘 다 시험에서 바꿈).
  final Future<List<UploadFile>> Function({required bool camera})? pickPhotos;
  final Future<List<UploadFile>> Function()? pickFiles;

  @override
  State<ArticleWriteScreen> createState() => _ArticleWriteScreenState();
}

class _ArticleWriteScreenState extends State<ArticleWriteScreen> {
  /// 스킨이 받는 칸(답글에는 두지 않음)과 그 입력값. 고칠 때는 글에 보이는 값으로 채웁니다.
  late final List<Map<String, dynamic>> _fields =
      widget.replyTo == null ? widget.board.fields : const [];
  late final _extras = {
    for (final field in _fields)
      '${field['name']}': TextEditingController(
          text:
              '${_source?.extras.where((e) => e['label'] == field['label']).firstOrNull?['value'] ?? ''}'),
  };

  late final _title = TextEditingController(text: _source?.title ?? '');
  late final _content = TextEditingController(
      text: _source?.body ??
          (widget.replyTo == null ? widget.board.writeTemplate : ''));
  late bool _secret = widget.editing?.secret ?? false;

  /// 글과 함께 만들 투표의 값(없으면 null). 올린 글에는 새로 넣지 못합니다.
  Map<String, dynamic>? _poll;

  /// 글과 함께 만들 추첨의 값(없으면 null). 투표와 같습니다.
  Map<String, dynamic>? _giveaway;
  final _files = <UploadFile>[];
  final _removed = <int>{};
  bool _busy = false;
  bool _uploading = false;

  /// 고른 사진을 붙이는 중(큰 사진은 줄이느라 잠깐 걸림). 다 붙어야 올릴 수 있습니다.
  bool _adding = false;
  final _fileButton = GlobalKey();
  String? _error;

  /// 편집기의 도구와 문서(`GET .../editor`). 처음 편집기를 쓸 때 받습니다.
  Map<String, dynamic>? _editorForm;

  /// 편집기로 쓰는 중이면 편집기가 시작한 본문, null이면 간단히 쓰는 중입니다.
  EditorText? _rich;
  final _pane = GlobalKey<EditorPaneState>();
  late bool _loadingEditor =
      widget.board.editor && (_source == null || _source!.html != null);

  /// 화면을 열 때의 제목과 스킨 칸. 지금과 다르면 쓰던 글이 있는 것입니다.
  late final List<String> _opened = _typed;

  /// 간단히 쓰는 칸의 시작 글자.
  late String _plainStart = _content.text;

  /// 간단히와 편집기를 바꾸기 전에 이미 본문을 고쳤는지.
  bool _bodyChanged = false;

  ArticleDetail? get _editing => widget.editing;

  /// 칸을 채워 시작하는 글(고칠 글이나 끌어 올릴 글). 새 글이면 null.
  ArticleDetail? get _source => widget.editing ?? widget.relisting;

  List<String> get _typed => [
        _title.text,
        for (final extra in _extras.values) extra.text,
      ];

  /// 나가면 사라지는 것이 있는지(글자, 투표, 추첨, 붙인 파일, 뺀 첨부, 비밀글 고르기). 편집기 안의 글자는 물어봐야 압니다.
  bool get _changed =>
      _poll != null ||
      _giveaway != null ||
      _files.isNotEmpty ||
      _removed.isNotEmpty ||
      _bodyChanged ||
      _secret != (_editing?.secret ?? false) ||
      (_rich == null && _content.text != _plainStart) ||
      !listEquals(_typed, _opened);

  /// 편집기로 쓴 글을 간단히 고치면 서식(굵게, 본문 속 사진 등)이 사라집니다.
  bool get _losesFormat => _source?.html != null && _rich == null;

  /// 넣은 링크의 AI 요약이 언제 나오는지 알리기. 요약이 붙지 않는 게시판이면 null.
  /// 제목 칸의 물음표로 보일 말.
  late String? _note = widget.note;

  late final LinkNote? _linkNote = switch (widget.board.noSummarySites) {
    final sites? => LinkNote(
        noSummarySites: sites,
        server: widget.session.api.resolve('/'),
        start: _content.text,
        tell: () {
          if (_secret || !mounted) return false;
          toast(context, LinkNote.text);
          return true;
        }),
    null => null,
  };

  @override
  void initState() {
    super.initState();
    _linkNote;
    _content.addListener(() {
      if (_rich == null) _linkNote?.look(_content.text);
    });
    _opened;
    _plainStart;
    for (final field in [_title, _content, ..._extras.values]) {
      field.addListener(() => setState(() {}));
    }
    _formFocus.addListener(() => setState(() {}));
    if (_loadingEditor) _startWithEditor();
    if (_note == null && _editing == null) _askCost();
  }

  /// 새 글이나 답글에 무엇이 나가는지. 할 말이 없거나 묻지 못하면 물음표를 두지 않습니다.
  Future<void> _askCost() async {
    final note = await postCost(widget.session.api, widget.boardCode);
    if (note != null && mounted) setState(() => _note = note);
  }

  @override
  void dispose() {
    _linkNote?.close();
    _title.dispose();
    _content.dispose();
    _formFocus.dispose();
    for (final extra in _extras.values) {
      extra.dispose();
    }
    super.dispose();
  }

  /// 새 글이면 어느 게시판에 쓰는지, 아니면 무엇을 하는지.
  String get _heading => _editing != null
      ? '글 수정'
      : widget.replyTo != null
          ? '답글 쓰기'
          : widget.relisting != null
              ? '끌어 올리기'
              : widget.board.name.isEmpty
                  ? '글쓰기'
                  : widget.board.name;

  /// 편집기로 시작합니다. 편집기를 못 받으면 간단히 씁니다.
  Future<void> _startWithEditor() async {
    final form = await _loadEditor();
    if (form == null || !mounted) return;
    final source = _source;
    setState(() => _rich = source == null
        ? EditorText.plain(_content.text)
        : EditorText(doc: '${form['doc']}', text: source.body));
  }

  Future<Map<String, dynamic>?> _loadEditor() async {
    if (_editorForm != null) return _editorForm;
    setState(() => _loadingEditor = true);
    final article = _source == null ? '' : '?article=${_source!.id}';
    try {
      final form = await widget.session.api
              .get('/api/v1/boards/${widget.boardCode}/editor$article')
          as Map<String, dynamic>;
      if (form['enabled'] == true) _editorForm = form;
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loadingEditor = false);
    }
    return _editorForm;
  }

  Future<void> _writeRich() async {
    if (await _loadEditor() == null || !mounted) return;
    setState(() {
      _bodyChanged = _bodyChanged || _content.text != _plainStart;
      _rich = EditorText.plain(_content.text);
    });
  }

  /// 간단히로 바꿉니다. 서식과 본문 속 사진이 사라지면 먼저 묻습니다.
  Future<void> _writePlain() async {
    final EditorText now;
    try {
      now = await _richNow();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return;
    }
    if (!mounted ||
        !now.plain &&
            !await confirm(context, '글자만 남고 서식과 본문 속 사진은 사라집니다. 바꿀까요?',
                action: '글자만 남기기') ||
        !mounted) {
      return;
    }
    setState(() {
      _bodyChanged = _bodyChanged || !now.plain || _richChanged(now);
      _content.text = _plainStart = now.lettersOnly;
      _rich = null;
    });
  }

  /// 편집기에 지금 있는 본문. 아직 열리지 않았으면 시작한 본문 그대로입니다.
  Future<EditorText> _richNow() async {
    final pane = _pane.currentState;
    return pane != null && pane.opened ? pane.value() : _rich!;
  }

  bool _richChanged(EditorText now) {
    final pane = _pane.currentState;
    return pane != null && pane.opened && now.doc != pane.start;
  }

  Future<void> _fillPoll() async {
    final poll = await PollFormScreen.fill(context, _poll);
    if (mounted && poll != null) setState(() => _poll = poll);
  }

  Future<void> _fillGiveaway() async {
    try {
      final giveaway = await GiveawayFormScreen.fill(
          context, widget.session.api, '/api/v1/boards/${widget.boardCode}',
          draft: _giveaway);
      if (mounted && giveaway != null) setState(() => _giveaway = giveaway);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// 지금 글에 넣을 수 있는 것(그림, 이름, 하는 일). 올린 글에는 새로 넣지 못하고, 종류마다 하나입니다.
  List<(IconData, String, VoidCallback)> get _parts => [
        if (_editing == null) ...[
          if (widget.board.polls && _poll == null)
            (Icons.poll_outlined, '투표', _fillPoll),
          if (widget.board.giveaways && _giveaway == null)
            (Icons.card_giftcard, '추첨', _fillGiveaway),
        ],
      ];

  /// 넣을 것이 여럿이면 아이콘을 늘어놓지 않고(좁은 폰에서 넘침) 이름과 함께 골라 넣습니다.
  Future<void> _choosePart() async {
    final add = await showModalBottomSheet<VoidCallback>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (icon, name, add) in _parts)
            ListTile(
                leading: Icon(icon),
                title: Text(name),
                onTap: () => Navigator.of(context).pop(add)),
        ]),
      ),
    );
    if (mounted) add?.call();
  }

  static Future<List<UploadFile>> _pick() async {
    try {
      return [
        for (final file in await FilePicker.pickFiles())
          UploadFile(file.name, await file.readAsBytes()),
      ];
    } finally {
      // 폰이 앱의 임시 폴더에 만든 사본. 읽었으니 지웁니다.
      unawaited(FilePicker.clearTemporaryFiles().catchError((_) {}));
    }
  }

  /// 붙어 있는 첨부(고칠 글이나 끌어 올릴 글의 것 가운데 빼지 않은 것).
  List<Attachment> get _kept => [
        ...?_source?.images,
        ...?_source?.files,
      ].where((file) => !_removed.contains(file.id)).toList();

  /// 게시판이 받는 수까지만 붙이고, 넘치면 알립니다.
  void _attach(List<UploadFile> files) {
    final max = widget.board.maxFiles;
    final room =
        max == null ? files.length : max - _kept.length - _files.length;
    setState(() => _files.addAll(files.take(room < 0 ? 0 : room)));
    if (files.length > room) toast(context, '파일은 $max개까지 붙일 수 있습니다.');
  }

  Future<void> _pickFiles() async {
    final files = await (widget.pickFiles ?? _pick)();
    if (mounted) _attach(files);
  }

  /// 사진을 붙입니다. 너무 큰 사진은 줄입니다(처음 그대로 붙이려면 "파일").
  Future<void> _addPhotos({bool camera = false}) async {
    setState(() {
      _adding = true;
      _error = null;
    });
    try {
      final photos = await (widget.pickPhotos ?? pickPhotos)(camera: camera);
      for (final photo in photos) {
        final ready = await fitPhoto(photo);
        if (!mounted) return;
        _attach([ready]);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  /// 고른 사진을 90도 돌려 그 자리에 둡니다.
  Future<void> _turn(UploadFile file) async {
    final turned = await turnPhoto(file.bytes, 1);
    if (!mounted) return;
    final at = _files.indexOf(file);
    if (turned == null) {
      toast(context, '사진을 돌리지 못했습니다.');
    } else if (at >= 0) {
      setState(() => _files[at] = UploadFile(file.name, turned));
    }
  }

  bool _leaving = false;

  /// 뒤로 가면: 쓰던 글이 있을 때만 버릴지 묻습니다.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      if (await _written() &&
          (!mounted ||
              !await confirm(
                  context, _editing != null ? '고치던 내용을 버릴까요?' : '쓰던 글을 버릴까요?',
                  action: '버리기', keep: '계속 쓰기'))) {
        return;
      }
      if (mounted) Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  Future<bool> _written() async {
    if (_changed) return true;
    if (_rich == null) return false;
    try {
      return _richChanged(await _richNow());
    } catch (_) {
      // 편집기가 답하지 않으면 쓴 것이 있다고 봅니다.
      return true;
    }
  }

  final _once = RequestKey();

  /// 올리지 못하고 멈춘 까닭을 보입니다.
  void _stop(String error) => setState(() {
        _busy = false;
        _error = error;
      });

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final EditorText? rich;
    try {
      rich = _rich == null ? null : await _richNow();
    } catch (e) {
      if (mounted) _stop('$e');
      return;
    }
    if (!mounted) return;
    final content = rich?.text ?? _content.text;
    if (_title.text.trim().isEmpty || content.trim().isEmpty) {
      _stop('제목과 내용을 입력해 주세요.');
      return;
    }
    final api = widget.session.api;
    final article = <String, dynamic>{
      'title': _title.text.trim(),
      'content': content,
      if (rich != null) 'contentDoc': rich.doc,
      if (widget.board.secretChoice) 'secret': _secret,
      if (_fields.isNotEmpty)
        'extras': {
          for (final entry in _extras.entries)
            // 고칠 때는 비운 칸도 보내야 지워집니다.
            if (_editing != null || entry.value.text.trim().isNotEmpty)
              entry.key: entry.value.text.trim(),
        },
      if (_poll case final poll?) 'poll': poll,
      if (_giveaway case final giveaway?) 'giveaway': giveaway,
      if (_removed.isNotEmpty) 'removeFiles': _removed.toList(),
    };
    final base = '/api/v1/boards/${widget.boardCode}/articles';
    final editing = _editing;
    final path = editing != null
        ? '$base/${editing.id}'
        : widget.replyTo != null
            ? '$base/${widget.replyTo}/replies'
            : widget.relisting != null
                ? '$base/${widget.relisting!.id}/relist'
                : base;
    final method = editing != null ? 'PUT' : 'POST';
    final toast =
        _files.isEmpty ? null : UploadToast.show(context, near: _fileButton);
    if (toast != null) setState(() => _uploading = true);
    try {
      final dynamic res = _files.isEmpty
          ? await (editing != null
              ? api.put(path, article)
              : api.postOnce(_once, path, article))
          : await api.sendWithFiles(method, path, 'article', article, _files,
              onProgress: toast!.update, once: editing == null ? _once : null);
      final id = editing?.id ?? ((res as Map)['id'] as num).toInt();
      if (editing != null) {
        widget.session.edited
            .article(id, article['title'] as String, secret: _secret);
      } else {
        widget.session.edited.posted();
      }
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      toast?.close();
      if (mounted) {
        setState(() {
          _busy = false;
          _uploading = false;
        });
      }
    }
  }

  /// 제목과 스킨 칸 안의 커서. 자판이 올라와 있는데 여기에 없으면 본문을 쓰는 중입니다.
  final _formFocus = FocusNode(canRequestFocus: false, skipTraversal: true);

  /// 편집기 자리의 최소 높이. 남는 자리가 좁으면 위의 칸들이 그 안에서 내려갑니다.
  static const _editorRoom = 160.0;

  @override
  Widget build(BuildContext context) {
    final rich = _rich != null || _loadingEditor;
    final pane = _pane.currentState;
    final sending = _uploading || (rich && (pane?.uploading ?? false));
    final typing = rich &&
        MediaQuery.viewInsetsOf(context).bottom > 0 &&
        !_formFocus.hasFocus;
    final canTouch = !_busy && !_adding;
    final files = widget.board.maxFiles != 0;
    return PopScope(
      canPop: _busy || (_rich == null && !_changed),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_heading),
          actions: [
            if (widget.board.editor)
              PopupMenuButton<bool>(
                tooltip: '글쓰기 메뉴',
                enabled: canTouch && !_loadingEditor && !sending,
                onSelected: (toRich) => toRich ? _writeRich() : _writePlain(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: _rich == null,
                      child: Text(_rich == null ? '편집기로 쓰기' : '간단히 쓰기')),
                ],
              ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: canTouch &&
                        !sending &&
                        !_loadingEditor &&
                        (_rich == null || (pane?.opened ?? false))
                    ? _submit
                    : null,
                child: Text(sending
                    ? '올리는 중…'
                    : _editing != null
                        ? '수정'
                        : widget.relisting != null
                            ? '끌어 올리기'
                            : '글쓰기'),
              ),
            ),
          ],
        ),
        body: Column(children: [
          // 보내는 버튼 바로 아래에 두어 자판이 올라와 있어도 보입니다.
          if (_error != null) ErrorBar(_error!),
          Expanded(
              child: rich ? _richBody(context, typing) : _plainBody(context)),
          WriteFoot(
            toolsKey: _fileButton,
            tools: [
              if (!rich && files)
                (Icons.image_outlined, '사진', canTouch ? _addPhotos : null),
              // 편집기에서는 찍은 사진이 본문에 들어갑니다(고르는 버튼은 편집기의 도구 줄에 있음).
              if (rich
                  ? (_editorForm?['features'] as List? ?? const [])
                      .contains('image')
                  : files)
                (
                  Icons.photo_camera_outlined,
                  '사진 찍기',
                  !canTouch || sending
                      ? null
                      : rich
                          ? () => _pane.currentState?.addPhotos(camera: true)
                          : () => _addPhotos(camera: true)
                ),
              if (files)
                (Icons.attach_file, '파일', canTouch ? _pickFiles : null),
              if (_parts case [final only])
                (only.$1, only.$2, canTouch ? only.$3 : null)
              else if (_parts.isNotEmpty)
                (
                  Icons.add_circle_outline,
                  _parts.map((part) => part.$2).join('·'),
                  canTouch ? _choosePart : null
                ),
            ],
            attached: _kept.length + _files.length,
            maxFiles: widget.board.maxFiles,
            secret: widget.board.secretChoice ? _secret : null,
            secretReaders: !widget.board.secretPostsShared
                ? null
                : _editing != null
                    ? _editing!.secretReaders
                    : '나와 관리자만 봅니다',
            onSecret: _busy ? null : (v) => setState(() => _secret = v),
            length: rich ? pane?.length : _content.text.length,
            maxLength: widget.session.maxContentLength,
          ),
        ]),
      ),
    );
  }

  PartRow _giveawayRow(Map<String, dynamic> giveaway) {
    final ladder = GiveawayFormScreen.isLadder(giveaway);
    final winners = giveaway['winners'] as int;
    return PartRow(
        icon: Icons.card_giftcard,
        name: '추첨',
        title: ladder
            ? '추첨: 사다리(${ladderWords('${giveaway['ladderResults']}', winners)})'
            : '추첨: ${giveaway['method'] == 'RANDOM' ? '랜덤' : '선착순'}',
        about: '$winners명',
        onChange: _busy ? null : _fillGiveaway,
        onRemove: _busy ? null : () => setState(() => _giveaway = null));
  }

  /// 편집기는 자기 안에서만 내려가므로 남는 높이를 모두 줍니다. 본문을 쓰는 동안([typing])에는 제목만 남기고 나머지
  /// 칸과 붙인 파일은 접습니다.
  Widget _richBody(BuildContext context, bool typing) => LayoutBuilder(
        builder: (context, box) => Column(children: [
          ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: (box.maxHeight - _editorRoom)
                    .clamp(box.maxHeight * 0.3, box.maxHeight)),
            child: SingleChildScrollView(
              child: Focus(
                focusNode: _formFocus,
                child: Column(children: [
                  if (widget.board.notice case final notice? when !typing)
                    PostNoticeBand(notice, api: widget.session.api, lines: 3),
                  ..._fieldsAbove(context, hidden: typing),
                ]),
              ),
            ),
          ),
          Expanded(
            child: _rich == null
                ? const Center(child: CircularProgressIndicator())
                : AbsorbPointer(
                    absorbing: _busy,
                    child: EditorPane(
                      key: _pane,
                      api: widget.session.api,
                      form: _editorForm!,
                      doc: _rich!.doc,
                      web: widget.editorWeb,
                      pick: widget.pickPhotos,
                      onChanged: () => setState(() {}),
                      onPlain: _writePlain,
                      onLinks: (links) => _linkNote?.look(links.join('\n')),
                    ),
                  ),
          ),
          if (!typing && (_kept.isNotEmpty || _files.isNotEmpty))
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: box.maxHeight * 0.25),
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: _attachments(context),
              ),
            ),
          if (_busy || _adding) const LinearProgressIndicator(),
        ]),
      );

  Widget _plainBody(BuildContext context) {
    final theme = Theme.of(context);
    return CustomScrollView(slivers: [
      if (widget.board.notice case final notice?)
        SliverToBoxAdapter(
            child: PostNoticeBand(notice, api: widget.session.api)),
      SliverList.list(children: [
        if (_losesFormat)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              '편집기로 쓴 글입니다. 간단히 저장하면 글자만 남고 서식과 본문 속 사진은 사라집니다.',
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
          ),
        ..._fieldsAbove(context),
        TextField(
          controller: _content,
          minLines: 10,
          maxLines: null,
          decoration: InputDecoration(
            hint: Semantics(
                label: '내용 (필수)',
                excludeSemantics: true,
                child: Text('내용',
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: faintTextColor(context)))),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: _attachments(context)),
        ),
        if (_busy || _adding)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
      ]),
    ]);
  }

  /// 본문 위의 칸: 분류, 제목, 넣은 투표, 스킨이 받는 칸. 칸 사이는 선으로만 나눕니다. [hidden]이면 제목만 보입니다.
  List<Widget> _fieldsAbove(BuildContext context, {bool hidden = false}) {
    final line =
        Divider(height: 1, color: Theme.of(context).colorScheme.outlineVariant);
    Widget input(Map<String, dynamic> field) => Offstage(
          offstage: hidden,
          child: Column(children: [
            SkinFieldInput(field, _extras['${field['name']}']!),
            line,
          ]),
        );
    return [
      for (final field in _fields.where((f) => f['name'] == 'category'))
        input(field),
      TitleField(_title,
          trailing: switch (_note) {
            final note? => NoteButton(
                about: widget.relisting != null ? '끌어 올리기' : '글쓰기', note: note),
            null => null,
          }),
      line,
      for (final part in [
        if (_poll case final poll?)
          PartRow(
              icon: Icons.poll_outlined,
              name: '투표',
              title: '${poll['title']}',
              about: '항목 ${(poll['options'] as List).length}개',
              onChange: _busy ? null : _fillPoll,
              onRemove: _busy ? null : () => setState(() => _poll = null)),
        if (_giveaway case final giveaway?) _giveawayRow(giveaway),
      ])
        Offstage(
          offstage: hidden,
          child: Column(children: [part, line]),
        ),
      for (final field in _fields.where((f) => f['name'] != 'category'))
        input(field),
    ];
  }

  List<Widget> _attachments(BuildContext context) => [
        for (final file in _kept)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.insert_drive_file_outlined),
            title:
                Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(file.size),
            trailing: IconButton(
              tooltip: '첨부 빼기',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _removed.add(file.id)),
            ),
          ),
        for (final file in _files)
          ChosenFile(
            file,
            onTurn: _busy ? null : () => _turn(file),
            onRemove: () => setState(() => _files.remove(file)),
          ),
      ];
}
