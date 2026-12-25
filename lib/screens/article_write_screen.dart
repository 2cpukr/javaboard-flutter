import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../photo_fit.dart';
import '../photo_pick.dart';
import '../photo_turn.dart';
import '../widgets/editor_web.dart';
import '../widgets/error_bar.dart';
import '../widgets/form_parts.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';
import '../widgets/rich_body.dart';
import '../widgets/upload_toast.dart';
import 'editor_screen.dart';

/// 글쓰기·답글·수정 화면. 웹편집기 게시판이면 웹과 같은 편집기로 시작하고(제목, 서식, 본문 속 사진)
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
              '${widget.editing?.extras.where((e) => e['label'] == field['label']).firstOrNull?['value'] ?? ''}'),
  };

  late final _title = TextEditingController(text: widget.editing?.title ?? '');
  late final _content = TextEditingController(
      text: widget.editing?.body ??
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
  bool get _losesFormat => _editing?.html != null && _rich == null;

  @override
  void initState() {
    super.initState();
    _opened = _typed;
    for (final field in [_title, _content, ..._extras.values]) {
      field.addListener(() => setState(() {}));
    }
    if (widget.board.editor && (_editing == null || _editing!.html != null)) {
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
          : '글쓰기';

  /// 편집기로 시작합니다: 새 글은 바로 편집기를 열고, 편집기로 쓴 글을 고칠 때는 그 글을 먼저
  /// 보입니다. 편집기를 못 받으면 간단히 씁니다.
  Future<void> _startWithEditor() async {
    final form = await _loadEditor();
    if (form == null || !mounted) return;
    final editing = _editing;
    final start = editing == null
        ? EditorText.plain(_content.text)
        : EditorText(
            doc: '${form['doc']}', text: editing.body, html: editing.html!);
    setState(() {
      _rich = start;
      _opened[1] = start.doc;
    });
    if (editing == null) await _openEditor();
  }

  Future<Map<String, dynamic>?> _loadEditor() async {
    if (_editorForm != null) return _editorForm;
    setState(() => _loadingEditor = true);
    final article = _editing == null ? '' : '?article=${_editing!.id}';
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

  Future<void> _openEditor() async {
    final text = await Navigator.of(context).push<EditorText>(MaterialPageRoute(
        builder: (_) => EditorScreen(
            api: widget.session.api,
            form: _editorForm!,
            doc: _rich!.doc,
            heading: _heading,
            title: _title,
            web: widget.editorWeb)));
    if (text != null && mounted) setState(() => _rich = text);
  }

  static Future<List<UploadFile>> _pick() async => [
        for (final file in await FilePicker.pickFiles())
          UploadFile(file.name, await file.readAsBytes()),
      ];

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

  /// 스킨이 받는 칸 하나: 고르는 칸, 날짜, 숫자, 글자.
  Widget _fieldInput(Map<String, dynamic> field) {
    final controller = _extras['${field['name']}']!;
    final name = '${field['label']}';
    final label = field['required'] == true ? RequiredLabel(name) : Text(name);
    final choices = ((field['choices'] as List?) ?? const []).cast<String>();
    if (choices.isNotEmpty) {
      return DropdownButtonFormField<String>(
        initialValue:
            choices.contains(controller.text) ? controller.text : null,
        decoration: InputDecoration(label: label),
        items: [
          if (field['required'] != true)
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
        decoration: InputDecoration(
            label: label,
            hintText: '날짜를 고르세요',
            suffixIcon: const Icon(Icons.calendar_today)),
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
      decoration: InputDecoration(
          label: label, counterText: '', hintText: field['example'] as String?),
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
                      ? '저장'
                      : '올리기'),
            ),
          ),
        ],
      ),
      body: Column(children: [
        // 올리기 버튼 바로 아래에 두어 자판이 올라와 있어도 보입니다.
        if (_error != null) ErrorBar(_error!),
        Expanded(child: _form(context)),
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

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final max = widget.session.maxContentLength;
    final length = (_rich?.text ?? _content.text).length;
    final count = max > 0 ? '$length / $max' : null;
    final countStyle = max > 0 && length > max
        ? TextStyle(color: theme.colorScheme.error)
        : null;
    final kept = [
      ...?_editing?.images,
      ...?_editing?.files,
    ].where((file) => !_removed.contains(file.id)).toList();
    return ListView(padding: const EdgeInsets.all(16), children: [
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
      TitleField(_title),
      const SizedBox(height: 12),
      if (widget.board.editor)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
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
      if (_loadingEditor)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_rich != null)
        _RichContent(
            text: _rich!,
            api: widget.session.api,
            count: count,
            countStyle: countStyle,
            onOpen: _busy ? null : _openEditor)
      else
        TextField(
          controller: _content,
          minLines: 10,
          maxLines: null,
          decoration: InputDecoration(
            label: const RequiredLabel('내용'),
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
            counterText: count,
            counterStyle: countStyle,
          ),
        ),
      for (final field in _fields) ...[
        const SizedBox(height: 12),
        _fieldInput(field),
      ],
      if (widget.board.secretChoice)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: const Icon(Icons.lock_outline),
          title: const Text('비밀글'),
          subtitle: const Text('나와 게시판 관리자만 볼 수 있습니다.'),
          value: _secret,
          onChanged: _busy ? null : (v) => setState(() => _secret = v),
        ),
      const SizedBox(height: 8),
      Wrap(key: _fileButton, spacing: 8, children: [
        for (final (icon, label, add) in [
          (Icons.image_outlined, '사진', _addPhotos),
          (
            Icons.photo_camera_outlined,
            '사진 찍기',
            () => _addPhotos(camera: true)
          ),
          (Icons.attach_file, '파일', _pickFiles),
        ])
          OutlinedButton.icon(
            onPressed: _busy || _adding ? null : add,
            icon: Icon(icon),
            label: Text(label),
          ),
      ]),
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
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: _FilePicture(file),
          title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(_size(file.bytes.length)),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (canTurnPhoto(file.bytes))
              IconButton(
                tooltip: '오른쪽으로 90도 돌리기',
                icon: const Icon(Icons.rotate_right),
                onPressed: _busy ? null : () => _turn(file),
              ),
            IconButton(
              tooltip: '첨부 빼기',
              icon: const Icon(Icons.close),
              onPressed: () => setState(() => _files.remove(file)),
            ),
          ]),
        ),
      const RequiredNote(),
      if (_busy || _adding)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        ),
    ]);
  }

  static String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)}MB'
      : '${(bytes / 1024).ceil()}KB';
}

/// 편집기로 쓴 본문의 미리보기. 누르면 편집기를 엽니다.
class _RichContent extends StatelessWidget {
  const _RichContent(
      {required this.text,
      required this.api,
      required this.count,
      required this.countStyle,
      required this.onOpen});

  final EditorText text;
  final ApiClient api;
  final String? count;
  final TextStyle? countStyle;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final empty = text.text.trim().isEmpty;
    return Semantics(
      button: true,
      label: '편집기로 본문 쓰기',
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(4),
        child: InputDecorator(
          isEmpty: empty,
          decoration: InputDecoration(
            label: const RequiredLabel('내용'),
            alignLabelWithHint: true,
            border: const OutlineInputBorder(),
            counterText: count,
            counterStyle: countStyle,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!empty) IgnorePointer(child: RichBody(text.html, api: api)),
                const SizedBox(height: 12),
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

/// 고른 파일의 작은 그림(사진이 아니면 아이콘).
class _FilePicture extends StatelessWidget {
  const _FilePicture(this.file);

  final UploadFile file;

  static const _icon = Icon(Icons.upload_file);

  @override
  Widget build(BuildContext context) {
    if (!canTurnPhoto(file.bytes)) return _icon;
    final bytes = file.bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.memory(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        width: 44,
        height: 44,
        cacheWidth: 176,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => _icon,
      ),
    );
  }
}
