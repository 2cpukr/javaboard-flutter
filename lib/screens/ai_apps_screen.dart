import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../widgets/article_body.dart' show openLink;
import '../widgets/no_seconds.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import '../widgets/toast.dart';

/// AI(웹 내 정보의 "AI" 상자와 같음): 내 AI를 연결하는 세 단계와 연결한 AI 끊기, 내 글을 AI에게 보이지 않기.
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

  /// AI 앱에서 연결 주소를 넣는 화면(웹 마이페이지의 링크와 같음).
  static const _addScreens = [
    ('Claude 커넥터', 'https://claude.ai/customize/connectors'),
    ('ChatGPT 플러그인', 'https://chatgpt.com/plugins'),
  ];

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
    if (_error != null) setState(() => _error = null);
    try {
      final card =
          await widget.api.get(AiAppsScreen.path) as Map<String, dynamic>;
      if (mounted) setState(() => _card = card);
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
        appBar: AppBar(title: const Text('AI')),
        body: _card == null
            ? LoadingBody(error: _error, onRetry: _load)
            : _content(context, _card!),
      );

  Widget _content(BuildContext context, Map<String, dynamic> card) {
    final theme = Theme.of(context);
    final faint = theme.textTheme.bodyMedium
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final name = theme.textTheme.titleMedium;
    final url = '${card['memberUrl'] ?? ''}';
    // 앱 이름(JavaboardConfig.appName)이 앱의 제목입니다.
    final title = context.findAncestorWidgetOfExactType<MaterialApp>()?.title;
    final site = title == null || title.isEmpty ? '이 사이트' : title;
    final writing = card['writing'] == true;
    final apps = ((card['connected'] as List?) ?? const []).cast<Map>();
    return ListView(padding: const EdgeInsets.all(16), children: [
      if (card['apps'] == true) ...[
        Text('내 AI에게 이 사이트 글 찾아 달라고 하기', style: name),
        const SizedBox(height: 8),
        Text(
            'Claude나 ChatGPT에게 “$site에서 요즘 올라온 글 정리해 줘”처럼 말하면 됩니다. '
            '처음 한 번만 연결하세요.',
            style: faint),
        const SizedBox(height: 16),
        _step(1, '이 주소를 복사합니다.', [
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
            OutlinedButton(
                onPressed: () => _copy(url), child: const Text('복사')),
          ]),
        ]),
        _step(2, '아래 화면을 열고, 추가를 눌러 붙여 넣습니다.', [
          Wrap(spacing: 8, children: [
            for (final (label, address) in AiAppsScreen._addScreens)
              OutlinedButton(
                  onPressed: () => openLink(widget.api, address),
                  child: Text(label)),
          ]),
        ]),
        _step(3, '이 사이트가 열리면 로그인하고 허락합니다.', const []),
        Text(
            writing
                ? 'AI가 글을 읽기만 할지, 내 이름으로 쓰기도 할지는 허락할 때 고릅니다.'
                : 'AI는 내가 볼 수 있는 글을 읽기만 합니다.',
            style: faint),
        if (apps.isNotEmpty) const SizedBox(height: 8),
        for (final app in apps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${app['name']}'),
            subtitle: Text([
              '${noSeconds(app['lastUsedAt'])} 사용',
              if (writing) app['write'] == true ? '읽기와 쓰기' : '읽기만',
            ].join(' · ')),
            trailing: OutlinedButton(
                onPressed: () => _disconnect(app), child: const Text('연결 끊기')),
          ),
        const Divider(height: 40),
      ],
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text('내 글을 AI에게 보이지 않기', style: name),
        subtitle: Text('이 사이트에 연결한 AI가 내 글과 댓글을 읽지 못합니다. 사람에게는 그대로 보입니다.',
            style: faint),
        value: card['hidden'] == true,
        onChanged: _hide,
      ),
    ]);
  }

  Widget _step(int number, String text, List<Widget> under) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 20,
              child: Text('$number',
                  style: const TextStyle(fontWeight: FontWeight.w600))),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text),
              if (under.isNotEmpty) const SizedBox(height: 8),
              ...under,
            ]),
          ),
        ]),
      );
}
