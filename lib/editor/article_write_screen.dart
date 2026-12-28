import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../board/article_models.dart';
import '../board/board_models.dart';
import '../board/feed_row.dart';
import '../board/post_notice.dart';
import '../board/rich_body.dart';
import '../photo/chosen_file.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../photo/photo_turn.dart';
import '../photo/upload_toast.dart';
import '../widgets/confirm.dart';
import '../widgets/error_bar.dart';
import '../widgets/faint_color.dart';
import '../widgets/form_parts.dart';
import '../widgets/note_button.dart';
import '../widgets/required_mark.dart';
import '../widgets/shown_values.dart';
import '../widgets/toast.dart';
import 'editor_screen.dart';
import 'editor_web.dart';
import 'form_box.dart';

/// 글쓰기·답글·수정·다시 올리기 화면. 웹편집기 게시판이면 웹과 같은 편집기로 시작하고(제목, 서식, 본문 속 사진)
/// "간단히"를 골라 글자로만 쓸 수도 있습니다. 글자로만 쓴 글을 고칠 때는 간단히로 시작합니다.
/// 사진과 파일을 붙일 수 있습니다. 끝나면 글 번호(수정은 그 글 번호)를 돌려줍니다.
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

  /// 다시 올리기면 지난 글(중고장터의 끝난 글). 제목·내용·첨부를 채워 새 글로 씁니다.
  final ArticleDetail? relisting;

  /// 제목 칸의 물음표로 보일 안내(다시 올리기의 포인트 안내).
  final String? note;

  /// 편집기 화면을 여는 웹뷰(시험에서 바꿈).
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

  /// 편집기로 쓴 본문. null이면 간단히 쓰는 중입니다.
  EditorText? _rich;
  bool _loadingEditor = false;

  /// 화면을 열 때의 글자들. 지금과 다르면 쓰던 글이 있는 것입니다.
  late List<String> _opened;

  ArticleDetail? get _editing => widget.editing;

  /// 칸을 채워 시작하는 글(고칠 글이나 다시 올릴 글). 새 글이면 null.
  ArticleDetail? get _source => widget.editing ?? widget.relisting;

  List<String> get _typed => [
        _title.text,
        _rich?.doc ?? _content.text,
        for (final extra in _extras.values) extra.text,
      ];

  /// 나가면 사라지는 것이 있는지(글자, 붙인 파일, 뺀 첨부, 비밀글 고르기).
  bool get _changed =>
      _files.isNotEmpty ||
      _removed.isNotEmpty ||
      _secret != (_editing?.secret ?? false) ||
      !listEquals(_typed, _opened);

  /// 편집기로 쓴 글을 간단히 고치면 서식(굵게, 본문 속 사진 등)이 사라집니다.
  bool get _losesFormat => _source?.html != null && _rich == null;

  @override
  void initState() {
    super.initState();
    _opened = _typed;
    for (final field in [_title, _content, ..._extras.values]) {
      field.addListener(() => setState(() {}));
    }
    if (widget.board.editor && (_source == null || _source!.html != null)) {
      _startWithEditor();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    for (final extra in _extras.values) {
      extra.dispose();
    }
    super.dispose();
  }

  String get _heading => _editing != null
      ? '글 수정'
      : widget.replyTo != null
          ? '답글 쓰기'
          : widget.relisting != null
              ? '다시 올리기'
              : '글쓰기';

  /// 편집기로 시작합니다: 새 글은 바로 편집기를 열고, 편집기로 쓴 글을 고칠 때는 그 글을 먼저
  /// 보입니다. 편집기를 못 받으면 간단히 씁니다.
  Future<void> _startWithEditor() async {
    final form = await _loadEditor();
    if (form == null || !mounted) return;
    final source = _source;
    final start = source == null
        ? EditorText.plain(_content.text)
        : EditorText(
            doc: '${form['doc']}', text: source.body, html: source.html!);
    setState(() {
      _rich = start;
      _opened[1] = start.doc;
    });
    if (source != null) return;
    var untouched = false;
    await _openEditor(onUntouched: () => untouched = true);
    // 아무것도 쓰지 않고 나왔으면 빈 글쓰기 화면을 더 보이지 않고 온 곳으로 돌아갑니다.
    if (untouched && mounted && !_changed) Navigator.of(context).pop();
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

  /// 간단히와 편집기를 바꿉니다. 편집기에서 간단히로 가면 서식과 본문 속 사진이 사라지므로 먼저 묻습니다.
  Future<void> _switch(bool rich) async {
    if (rich == (_rich != null)) return;
    if (rich) {
      if (await _loadEditor() == null || !mounted) return;
      setState(() => _rich = EditorText.plain(_content.text));
      await _openEditor();
      return;
    }
    final old = _rich!;
    if (!old.plain &&
        !await confirm(context, '글자만 남고 서식과 본문 속 사진은 사라집니다. 바꿀까요?',
            action: '글자만 남기기')) {
      return;
    }
    if (!mounted) return;
    _content.text = old.lettersOnly;
    setState(() => _rich = null);
  }

  Future<void> _openEditor({VoidCallback? onUntouched}) async {
    final text = await Navigator.of(context).push<EditorText>(MaterialPageRoute(
        builder: (_) => EditorScreen(
            api: widget.session.api,
            form: _editorForm!,
            doc: _rich!.doc,
            heading: _heading,
            title: _title,
            notice: widget.board.notice,
            onUntouched: onUntouched,
            web: widget.editorWeb)));
    if (text != null && mounted) setState(() => _rich = text);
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

  Future<void> _pickFiles() async {
    final files = await (widget.pickFiles ?? _pick)();
    if (mounted) setState(() => _files.addAll(files));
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
        setState(() => _files.add(ready));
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

  /// 스킨이 받는 칸 하나: 고르는 칸, 날짜, 숫자, 글자. 이름은 테두리 있는 칸 안에, 단위(P)는 칸 뒤에,
  /// 설명은 물음표에 둡니다.
  Widget _fieldInput(Map<String, dynamic> field) {
    final name = '${field['label']}';
    final unit = field['unit'] as String?;
    final note = field['note'] as String?;
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 8, note == null ? 12 : 4, 8),
      child: Row(children: [
        Expanded(flex: 2, child: _fieldBox(field, name)),
        if (unit != null)
          Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(unit, style: ArticleTile.metaStyle(context))),
        if (note != null) ...[
          const Spacer(),
          NoteButton(about: name, note: note),
        ],
      ]),
    );
  }

  Widget _fieldBox(Map<String, dynamic> field, String name) {
    final controller = _extras['${field['name']}']!;
    final required = field['required'] == true;
    InputDecoration box({String? hint, Widget? end}) => InputDecoration(
          isDense: true,
          label: required ? RequiredLabel(name) : Text(name),
          hintText: hint,
          counterText: '',
          suffixIcon: end,
          border: const OutlineInputBorder(),
        );
    final choices = ((field['choices'] as List?) ?? const []).cast<String>();
    if (choices.isNotEmpty) {
      return DropdownButtonFormField<String>(
        initialValue:
            choices.contains(controller.text) ? controller.text : null,
        decoration: box(),
        items: [
          if (!required)
            const DropdownMenuItem(value: '', child: Text('선택 안 함')),
          for (final choice in choices)
            DropdownMenuItem(value: choice, child: Text(choice)),
        ],
        onChanged: (v) => controller.text = v ?? '',
      );
    }
    if (field['kind'] == 'DATE') {
      return TextField(
        controller: controller,
        readOnly: true,
        decoration:
            box(hint: '날짜를 고르세요', end: const Icon(Icons.calendar_today)),
        onTap: () async {
          final now = DateTime.now();
          final picked = await showDatePicker(
            context: context,
            initialDate: DateTime.tryParse(controller.text) ?? now,
            firstDate: DateTime(now.year - 1),
            lastDate: DateTime(now.year + 5),
          );
          if (picked != null) {
            controller.text = picked.toIso8601String().substring(0, 10);
          }
        },
      );
    }
    final number = field['kind'] == 'NUMBER';
    return TextField(
      controller: controller,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      maxLength: number ? null : (field['maxLength'] as num?)?.toInt(),
      decoration: box(hint: field['example'] as String?),
    );
  }

  /// 쓰던 글이 있는데 뒤로 가면 먼저 묻습니다.
  Future<void> _leave() async {
    final leave = await confirm(
        context, _editing != null ? '고치던 내용을 버릴까요?' : '쓰던 글을 버릴까요?',
        action: '버리기', keep: '계속 쓰기');
    if (leave && mounted) Navigator.of(context).pop();
  }

  final _once = RequestKey();

  Future<void> _submit() async {
    final rich = _rich;
    final content = rich?.text ?? _content.text;
    if (_title.text.trim().isEmpty || content.trim().isEmpty) {
      setState(() => _error = '제목과 내용을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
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

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(_heading),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _busy || _adding ? null : _submit,
              child: Text(_uploading
                  ? '올리는 중…'
                  : _editing != null
                      ? '수정'
                      : '글쓰기'),
            ),
          ),
        ],
      ),
      body: Column(children: [
        // 보내는 버튼 바로 아래에 두어 자판이 올라와 있어도 보입니다.
        if (_error != null) ErrorBar(_error!),
        Expanded(
          child: CustomScrollView(slivers: [
            if (widget.board.notice case final notice?)
              SliverToBoxAdapter(child: PostNoticeBand(notice)),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList.list(children: _form(context)),
            ),
          ]),
        ),
      ]),
    );
    return PopScope(
      canPop: _busy || !_changed,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: scaffold,
    );
  }

  /// 제목 칸의 오른쪽 끝: 다시 올리기 설명과 비밀글.
  Widget? _titleEnd(BuildContext context) {
    final note = widget.note;
    if (note == null && !widget.board.secretChoice) return null;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (note != null) NoteButton(about: '다시 올리기', note: note),
      if (widget.board.secretChoice)
        MergeSemantics(
          child: InkWell(
            onTap: _busy ? null : () => setState(() => _secret = !_secret),
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Checkbox(
                    value: _secret,
                    visualDensity: const VisualDensity(horizontal: -2),
                    onChanged:
                        _busy ? null : (v) => setState(() => _secret = v!)),
                Text('비밀글', style: ArticleTile.metaStyle(context)),
              ]),
            ),
          ),
        ),
    ]);
  }

  /// 본문 위의 한 줄: 사진, 사진 찍기, 파일(붙인 수), 오른쪽에 간단히·편집기.
  Widget _tools(BuildContext context, int attached) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(children: [
          Row(key: _fileButton, mainAxisSize: MainAxisSize.min, children: [
            for (final (icon, label, add) in [
              (Icons.image_outlined, '사진', _addPhotos),
              (
                Icons.photo_camera_outlined,
                '사진 찍기',
                () => _addPhotos(camera: true)
              ),
              (Icons.attach_file, '파일', _pickFiles),
            ])
              IconButton(
                tooltip: label,
                icon: Icon(icon),
                onPressed: _busy || _adding ? null : add,
              ),
          ]),
          if (attached > 0)
            Text('$attached',
                semanticsLabel: '첨부 $attached개',
                style: ArticleTile.metaStyle(context)),
          const Spacer(),
          if (widget.board.editor)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('간단히')),
                  ButtonSegment(value: true, label: Text('편집기')),
                ],
                selected: {_rich != null},
                showSelectedIcon: false,
                onSelectionChanged: _busy || _loadingEditor
                    ? null
                    : (picked) => _switch(picked.first),
              ),
            ),
        ]),
      );

  List<Widget> _form(BuildContext context) {
    final theme = Theme.of(context);
    final max = widget.session.maxContentLength;
    final length = (_rich?.text ?? _content.text).length;
    final faint =
        theme.textTheme.bodyLarge?.copyWith(color: faintTextColor(context));
    final kept = [
      ...?_source?.images,
      ...?_source?.files,
    ].where((file) => !_removed.contains(file.id)).toList();
    return [
      if (_losesFormat && !_loadingEditor)
        Container(
          margin: const EdgeInsets.only(bottom: 12),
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
      FormBox(children: [
        for (final field in _fields.where((f) => f['name'] == 'category'))
          _fieldInput(field),
        TitleField(_title, trailing: _titleEnd(context)),
        for (final field in _fields.where((f) => f['name'] != 'category'))
          _fieldInput(field),
        _tools(context, kept.length + _files.length),
        if (_loadingEditor)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 48),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_rich != null)
          _RichContent(
              text: _rich!,
              api: widget.session.api,
              onOpen: _busy ? null : _openEditor)
        else
          TextField(
            controller: _content,
            minLines: 10,
            maxLines: null,
            decoration: InputDecoration(
              hint: Semantics(
                  label: '내용 (필수)',
                  excludeSemantics: true,
                  child: Text('내용', style: faint)),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            ),
          ),
      ]),
      if (max > 0)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('${commas(length)} / ${commas(max)}',
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                  color: length > max
                      ? theme.colorScheme.error
                      : faintTextColor(context))),
        ),
      for (final file in kept)
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.insert_drive_file_outlined),
          title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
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
      if (_busy || _adding)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
    ];
  }
}

/// 편집기로 쓴 본문의 미리보기. 누르면 편집기를 엽니다.
class _RichContent extends StatelessWidget {
  const _RichContent(
      {required this.text, required this.api, required this.onOpen});

  final EditorText text;
  final ApiClient api;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final empty = text.text.trim().isEmpty;
    return Semantics(
      button: true,
      label: '편집기로 본문 쓰기',
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!empty) IgnorePointer(child: RichBody(text.html, api: api)),
                TextButton.icon(
                    onPressed: onOpen,
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(empty ? '편집기로 쓰기' : '본문 고치기')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
