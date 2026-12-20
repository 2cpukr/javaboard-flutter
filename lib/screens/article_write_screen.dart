import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';

/// 글쓰기·답글·수정 화면. 본문은 글자로 쓰고(편집기 게시판은 서버가 문단으로 바꿈),
/// 사진·파일을 붙일 수 있습니다. 끝나면 글 번호(수정은 그 글 번호)를 돌려줍니다.
class ArticleWriteScreen extends StatefulWidget {
  const ArticleWriteScreen({
    super.key,
    required this.session,
    required this.boardCode,
    required this.board,
    this.replyTo,
    this.editing,
  });

  final Session session;
  final String boardCode;
  final BoardInfo board;

  /// 답글이면 원글 번호.
  final int? replyTo;

  /// 수정이면 고칠 글.
  final ArticleDetail? editing;

  @override
  State<ArticleWriteScreen> createState() => _ArticleWriteScreenState();
}

class _ArticleWriteScreenState extends State<ArticleWriteScreen> {
  late final _title = TextEditingController(text: widget.editing?.title ?? '');
  late final _content = TextEditingController(text: widget.editing?.body ?? '');
  late bool _secret = widget.editing?.secret ?? false;
  final _files = <UploadFile>[];
  final _removed = <int>{};
  bool _busy = false;
  String? _error;

  ArticleDetail? get _editing => widget.editing;

  /// 편집기로 쓴 글을 앱에서 고치면 서식(굵게, 본문 속 사진 등)이 사라집니다.
  bool get _losesFormat => _editing?.html != null;

  @override
  void initState() {
    super.initState();
    _content.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  String get _heading => _editing != null
      ? '글 수정'
      : widget.replyTo != null
          ? '답글 쓰기'
          : '글쓰기';

  Future<void> _pickFiles() async {
    final picked = await FilePicker.pickFiles();
    final files = [
      for (final file in picked)
        UploadFile(file.name, await file.readAsBytes()),
    ];
    if (mounted) setState(() => _files.addAll(files));
  }

  Future<void> _takePhoto() async {
    try {
      final photo = await ImagePicker().pickImage(source: ImageSource.camera);
      if (photo == null) return;
      final bytes = await photo.readAsBytes();
      setState(() => _files.add(UploadFile(photo.name, bytes)));
    } catch (_) {
      if (mounted) setState(() => _error = '카메라를 쓸 수 없습니다. 카메라 권한을 확인해 주세요.');
    }
  }

  Future<void> _submit() async {
    if (_title.text.trim().isEmpty || _content.text.trim().isEmpty) {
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
      'content': _content.text,
      if (widget.board.secretChoice) 'secret': _secret,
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
    try {
      final dynamic res = _files.isEmpty
          ? await (editing != null
              ? api.put(path, article)
              : api.post(path, article))
          : await api.sendWithFiles(method, path, 'article', article, _files);
      final id = editing?.id ?? ((res as Map)['id'] as num).toInt();
      if (mounted) Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = widget.session.maxContentLength;
    final length = _content.text.length;
    final kept = [
      ...?_editing?.images,
      ...?_editing?.files,
    ].where((file) => !_removed.contains(file.id)).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(_heading),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_editing != null ? '저장' : '올리기'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_losesFormat)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '웹 편집기로 쓴 글입니다. 앱에서 저장하면 글자만 남고 서식과 본문 속 사진은 사라집니다.',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          TextField(
            controller: _title,
            maxLength: 200,
            decoration: const InputDecoration(labelText: '제목', counterText: ''),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            minLines: 10,
            maxLines: null,
            decoration: InputDecoration(
              labelText: '내용',
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
              counterText: max > 0 ? '$length / $max' : null,
              counterStyle: max > 0 && length > max
                  ? TextStyle(color: theme.colorScheme.error)
                  : null,
            ),
          ),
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
          Wrap(spacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickFiles,
              icon: const Icon(Icons.attach_file),
              label: const Text('사진·파일'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _takePhoto,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('사진 찍기'),
            ),
          ]),
          for (final file in kept)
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
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.upload_file),
              title:
                  Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(_size(file.bytes.length)),
              trailing: IconButton(
                tooltip: '첨부 빼기',
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _files.remove(file)),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  static String _size(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)}MB'
      : '${(bytes / 1024).ceil()}KB';
}
