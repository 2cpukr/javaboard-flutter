import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../photo/auth_image.dart';
import '../photo/photo_fit.dart';
import '../photo/photo_pick.dart';
import '../widgets/submitting.dart';
import 'vote_models.dart';

/// 올리거나 고칠 vs의 두 말과 사진.
class VoteWords {
  const VoteWords(this.a, this.b, this.photos, this.gone, {this.once});

  final String a;
  final String b;

  /// 쪽('A'나 'B') → 새 사진.
  final Map<String, UploadFile> photos;

  /// 있던 사진을 뺄 쪽.
  final Set<String> gone;
  final RequestKey? once;

  Future<Object?> send(ApiClient api, String method, String path) async =>
      await api.sendWithFiles(
          method,
          path,
          'words',
          {
            'choiceA': a,
            'choiceB': b,
            'photoGoneA': gone.contains('A'),
            'photoGoneB': gone.contains('B'),
          },
          const [],
          named: {
            for (final MapEntry(key: side, value: photo) in photos.entries)
              'photo$side': photo
          },
          once: once);
}

/// vs를 올리는 두 칸. [editing]을 주면 내 vs를 그 자리에서 고칩니다. 사진은 칸 끝의 그림을 눌러 고르고(없어도 됨),
/// 고른 사진은 걸릴 모습대로 아래에 보입니다.
class VoteForm extends StatefulWidget {
  const VoteForm(
      {super.key,
      required this.session,
      required this.maxBytes,
      required this.onSend,
      this.editing,
      this.onCancel,
      this.pickPhoto});

  final Session session;

  /// 사진 한 장의 한도. 넘으면 줄여서 보냅니다.
  final int maxBytes;
  final Future<void> Function(VoteWords words) onSend;
  final VoteCandidate? editing;
  final VoidCallback? onCancel;
  final Future<UploadFile?> Function()? pickPhoto;

  @override
  State<VoteForm> createState() => _VoteFormState();
}

class _VoteFormState extends State<VoteForm> with Submitting {
  /// 한쪽에 쓸 수 있는 글자 수(서버와 같음).
  static const _length = 15;

  /// 걸린 사진은 화면 폭의 반이라 이보다 넓을 일이 없습니다.
  static const _photoWidth = 2000;

  late final _words = {
    'A': TextEditingController(text: widget.editing?.a),
    'B': TextEditingController(text: widget.editing?.b),
  };
  final _photos = <String, UploadFile>{};
  final _gone = <String>{};
  final _once = RequestKey();

  @override
  void dispose() {
    for (final field in _words.values) {
      field.dispose();
    }
    super.dispose();
  }

  VotePhoto? _kept(String side) =>
      _gone.contains(side) ? null : widget.editing?.photos[side];

  Future<void> _pick(String side) async {
    try {
      final picked = await (widget.pickPhoto ?? _fromAlbum)();
      if (picked == null) return;
      final photo = await fitPhoto(picked,
          maxBytes: widget.maxBytes > 0 ? widget.maxBytes : 5 * 1024 * 1024,
          maxWidth: _photoWidth);
      if (mounted) {
        setState(() {
          _photos[side] = photo;
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  static Future<UploadFile?> _fromAlbum() async =>
      (await pickPhotos(many: false)).firstOrNull;

  void _remove(String side) => setState(() {
        _photos.remove(side);
        if (widget.editing?.photos[side] != null) _gone.add(side);
      });

  Future<void> _send() => submit(() async {
        final a = _words['A']!.text.trim();
        final b = _words['B']!.text.trim();
        if (a.isEmpty || b.isEmpty) {
          throw ApiException(0, '두 칸을 모두 적어 주세요.');
        }
        await widget.onSend(VoteWords(a, b, {..._photos}, {..._gone},
            once: widget.editing == null ? _once : null));
        if (!mounted || widget.editing != null) return;
        for (final field in _words.values) {
          field.clear();
        }
        _photos.clear();
        FocusManager.instance.primaryFocus?.unfocus();
      });

  @override
  Widget build(BuildContext context) {
    final photos = widget.editing != null ||
        _photos.isNotEmpty ||
        _kept('A') != null ||
        _kept('B') != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: _field('A', '첫째', '예: 공랭')),
          const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8), child: Text('vs')),
          Expanded(child: _field('B', '둘째', '예: 수랭')),
        ]),
        if (photos) ...[
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _photo('A')),
            const SizedBox(width: 8),
            Expanded(child: _photo('B')),
          ]),
        ],
        if (error != null) ErrorText(error!, top: 8),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          if (widget.onCancel != null) ...[
            TextButton(
                onPressed: busy ? null : widget.onCancel,
                child: const Text('취소')),
            const SizedBox(width: 8),
          ],
          FilledButton(
              onPressed: busy ? null : _send,
              child: Text(widget.editing == null ? '올리기' : '저장')),
        ]),
      ]),
    );
  }

  Widget _field(String side, String name, String hint) => MergeSemantics(
        child: Semantics(
          label: '$name (필수)',
          child: TextField(
            controller: _words[side],
            enabled: !busy,
            maxLength: _length,
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              counterText: '',
              border: const OutlineInputBorder(),
              contentPadding: const EdgeInsets.fromLTRB(10, 12, 0, 12),
              suffixIcon: widget.editing != null
                  ? null
                  : IconButton(
                      tooltip: '$name 사진 넣기 (선택)',
                      icon: const Icon(Icons.image_outlined, size: 20),
                      onPressed: busy ? null : () => _pick(side)),
            ),
          ),
        ),
      );

  /// 한쪽의 사진. 누르면 바꾸고 ×로 뺍니다. 고칠 때 없는 쪽에는 넣는 자리를 둡니다.
  Widget _photo(String side) {
    final colors = Theme.of(context).colorScheme;
    final picked = _photos[side];
    final kept = _kept(side);
    if (picked == null && kept == null) {
      if (widget.editing == null) return const SizedBox.shrink();
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: OutlinedButton(
          onPressed: busy ? null : () => _pick(side),
          style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8))),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.image_outlined, size: 20),
            Text('$side 사진 넣기'),
          ]),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(fit: StackFit.expand, children: [
          Semantics(
            button: true,
            label: '$side 사진 바꾸기',
            excludeSemantics: true,
            onTap: busy ? null : () => _pick(side),
            child: GestureDetector(
              onTap: busy ? null : () => _pick(side),
              child: picked == null
                  ? AuthImage(kept!.url, api: widget.session.api, cover: true)
                  : Image.memory(_bytes(picked),
                      fit: BoxFit.cover,
                      cacheWidth: min(
                          _photoWidth,
                          (MediaQuery.sizeOf(context).width *
                                  MediaQuery.devicePixelRatioOf(context) /
                                  2)
                              .ceil()),
                      errorBuilder: (_, __, ___) => ColoredBox(
                          color: colors.surfaceContainerHighest,
                          child: const Icon(Icons.image_outlined))),
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              tooltip: '$side 사진 빼기',
              style: IconButton.styleFrom(foregroundColor: Colors.white),
              icon: const DecoratedBox(
                decoration: BoxDecoration(
                    color: Colors.black54, shape: BoxShape.circle),
                child: Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 16)),
              ),
              onPressed: busy ? null : () => _remove(side),
            ),
          ),
        ]),
      ),
    );
  }

  static Uint8List _bytes(UploadFile file) => switch (file.bytes) {
        final Uint8List bytes => bytes,
        final bytes => Uint8List.fromList(bytes),
      };
}
