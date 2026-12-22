import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../widgets/paged_list.dart';

/// AI 앱 연결(웹 마이페이지의 "AI 앱(MCP)" 상자와 같음): 내 글을 AI 앱에 보이지 않기, 연결 주소, 연결된 앱 끊기.
class AiAppsScreen extends StatefulWidget {
  const AiAppsScreen({super.key, required this.api});

  static const path = '/api/v1/me/ai';

  final ApiClient api;

  /// 사이트가 AI 앱 연결을 쓰는지(닫아 두면 404).
  static Future<bool> available(ApiClient api) async {
    try {
      await api.get(path);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  State<AiAppsScreen> createState() => _AiAppsScreenState();
}

class _AiAppsScreenState extends State<AiAppsScreen> {
  Map<String, dynamic>? _card;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final card =
          await widget.api.get(AiAppsScreen.path) as Map<String, dynamic>;
      if (mounted) {
        setState(() {
          _card = card;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _hide(bool hide) async {
    setState(() => _card = {..._card!, 'hidden': hide});
    try {
      await widget.api.put(AiAppsScreen.path, {'hide': hide});
    } catch (e) {
      if (!mounted) return;
      setState(() => _card = {..._card!, 'hidden': !hide});
      toast(context, '$e');
    }
  }

  Future<void> _copy(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) toast(context, '주소를 복사했습니다.');
  }

  Future<void> _disconnect(Map app) async {
    if (!await confirm(context, '${app['name']} 연결을 끊을까요?', action: '끊기')) {
      return;
    }
    try {
      await widget.api.delete('${AiAppsScreen.path}/apps/${app['id']}');
      await _load();
      if (mounted) toast(context, 'AI 앱 연결을 끊었습니다.');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('AI 앱 연결')),
        body: _card == null
            ? Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : Text('$_error'))
            : _content(context, _card!),
      );

  Widget _content(BuildContext context, Map<String, dynamic> card) {
    final theme = Theme.of(context);
    final url = '${card['memberUrl'] ?? ''}';
    final apps = ((card['connected'] as List?) ?? const []).cast<Map>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('내 글·댓글을 AI 앱에 보이지 않기'),
        subtitle: const Text(
            'AI 앱의 목록·검색에서 내 글이 빠지고 내 댓글은 내용 없이 보입니다. 사이트와 앱 화면에는 그대로 보입니다.'),
        value: card['hidden'] == true,
        onChanged: _hide,
      ),
      if (card['apps'] == true) ...[
        const Divider(height: 40),
        Text('AI 앱 연결하기', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
            'Claude, ChatGPT 같은 AI 앱의 커넥터(MCP 서버) 추가 화면에 아래 주소를 넣으세요. '
            '연결한 앱은 내가 읽을 수 있는 글만 읽습니다(읽기만).',
            style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8)),
              child: SelectableText(url),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: () => _copy(url), child: const Text('복사')),
        ]),
        const Divider(height: 40),
        Text('연결된 AI 앱', style: theme.textTheme.titleMedium),
        if (apps.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('연결한 AI 앱이 없습니다.'),
          ),
        for (final app in apps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${app['name']}'),
            subtitle:
                Text('연결 ${app['connectedAt']}\n최근 사용 ${app['lastUsedAt']}'),
            trailing: TextButton(
                style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.error),
                onPressed: () => _disconnect(app),
                child: const Text('연결 끊기')),
          ),
      ],
    ]);
  }
}
