import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../widgets/icon_editor.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';

/// 자기소개(공개 여부)와 닉네임 아이콘. 관리자가 끈 기능은 칸을 숨깁니다.
class BioScreen extends StatefulWidget {
  const BioScreen({super.key, required this.api, required this.nickname});

  static const _path = '/api/v1/me/bio';

  final ApiClient api;
  final String nickname;

  /// 사이트가 자기소개나 아이콘을 쓰는지(둘 다 꺼 두면 404).
  static Future<bool> available(ApiClient api) async {
    Future<bool> on(String path) async {
      try {
        await api.get(path);
        return true;
      } on ApiException catch (e) {
        // 잠깐 못 받은 것은 꺼진 것이 아닙니다.
        return !e.notFound;
      }
    }

    return (await Future.wait([on(_path), on(IconEditor.path)])).contains(true);
  }

  @override
  State<BioScreen> createState() => _BioScreenState();
}

class _BioScreenState extends State<BioScreen> {
  final _content = TextEditingController();
  MyBio? _bio;
  bool _open = false;
  bool _loading = true;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  void _show(Object? json) => setState(() {
        final bio = _bio = MyBio.from(json! as Map<String, dynamic>);
        _content.text = bio.content;
        _open = bio.open;
      });

  Future<void> _load() async {
    if (_error != null) {
      setState(() {
        _error = null;
        _loading = true;
      });
    }
    try {
      final json = await widget.api.get(BioScreen._path);
      if (mounted) _show(json);
    } on ApiException catch (e) {
      if (mounted && !e.notFound) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = await widget.api
          .put(BioScreen._path, {'content': _content.text, 'open': _open});
      if (!mounted) return;
      _show(saved);
      toast(context, '자기소개를 저장했습니다.');
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('자기소개·아이콘')),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(padding: const EdgeInsets.all(16), children: [
                if (_error != null) OpenFailure(_error!, onRetry: _load),
                if (_bio case final bio?) ...[
                  TextField(
                    controller: _content,
                    maxLength: bio.maxLength,
                    minLines: 3,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      hintText: '나를 소개하는 글을 적어 주세요. 주소는 링크로 보입니다.',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('다른 회원에게 공개'),
                    subtitle: const Text('공개하면 내 글 아래와 닉네임 프로필 보기에 나옵니다.'),
                    value: _open,
                    onChanged: (v) => setState(() => _open = v),
                  ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('자기소개 저장'),
                  ),
                  const SizedBox(height: 32),
                ],
                IconEditor(api: widget.api, nickname: widget.nickname),
              ]),
      );
}
