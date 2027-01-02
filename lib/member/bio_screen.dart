import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/confirm.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import 'icon_editor.dart';
import 'member_models.dart';
import 'stored_text.dart';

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
  final _content = StoredText();
  MyBio? _bio;
  bool _open = false;
  bool _loading = true;
  bool _saving = false;
  Object? _error;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onShow: _renew);
    _load();
  }

  @override
  void dispose() {
    _life.dispose();
    _content.dispose();
    super.dispose();
  }

  /// 서버의 지금 값을 보입니다. [saved](방금 저장한 답)가 아니면 고치던 글과 공개 여부는 그대로 둡니다.
  void _show(Object? json, {bool saved = false}) => setState(() {
        final now = MyBio.from(json! as Map<String, dynamic>);
        if (saved || _bio == null || _open == _bio!.open) _open = now.open;
        _content.renew(now.content, saved: saved);
        _bio = now;
      });

  /// 앱으로 돌아오면 PC에서 그사이 바꾼 것을 보입니다. 못 받으면 저장하기 전에 다시 받습니다.
  Future<void> _renew() async {
    final before = _bio;
    if (before == null || _saving) return;
    try {
      final json = await widget.api.get(BioScreen._path);
      // 그사이 저장했으면 늦게 온 옛 값이라 버립니다.
      if (mounted && !_saving && identical(before, _bio)) _show(json);
    } catch (_) {}
  }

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
    final api = widget.api;
    try {
      // 글과 공개 여부가 함께 저장되므로, 고치지 않은 쪽은 서버의 지금 값으로 보냅니다.
      final now =
          MyBio.from(await api.get(BioScreen._path) as Map<String, dynamic>);
      final content = _content.latest(now.content);
      if (now.rich && content.trim() != now.content.trim()) {
        if (!mounted) return;
        if (!await confirm(
            context, '웹편집기로 꾸민 글입니다. 앱에서 고쳐 저장하면 굵게·색·링크 같은 꾸밈이 없어집니다. 저장할까요?',
            action: '저장')) {
          return;
        }
      }
      final saved = await api.put(BioScreen._path, {
        'content': content,
        'open': _open == _bio!.open ? now.open : _open,
      });
      if (!mounted) return;
      _show(saved, saved: true);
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
                    subtitle: const Text('공개하면 닉네임의 프로필 보기에 나옵니다.'),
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
