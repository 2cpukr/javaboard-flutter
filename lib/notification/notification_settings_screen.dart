import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/note_button.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import 'push_alerts.dart';
import 'push_switch.dart';

/// 알림 하나의 종류(글과 댓글, 쪽지 등)와 알려 줄지.
class _Kind {
  _Kind(Map<String, dynamic> json)
      : id = json['id'] as String,
        label = json['label'] as String,
        description = (json['description'] as String?) ?? '',
        choosable = json['choosable'] == true,
        on = json['on'] == true;

  final String id;
  final String label;
  final String description;

  /// 회원이 끌 수 있는지(AI 앱 알림은 끌 수 없음).
  final bool choosable;
  bool on;
}

/// 마이페이지에서 알림 설정으로 가는 줄. 서버가 푸시를 보내지 않으면 보이지 않습니다.
class NotificationSettingsTile extends StatelessWidget {
  const NotificationSettingsTile(
      {super.key, required this.api, required this.push});

  final ApiClient api;
  final PushAlerts push;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: push,
        builder: (context, _) => push.available
            ? ListTile(
                contentPadding: EdgeInsets.zero,
                minTileHeight: 48,
                leading: const Icon(Icons.notifications_outlined),
                title: const Text('알림 설정'),
                subtitle: push.enabled && !push.allowed
                    ? const Text('폰 설정에서 꺼져 있습니다.')
                    : null,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        NotificationSettingsScreen(api: api, push: push))),
              )
            : const SizedBox.shrink(),
      );
}

/// 알림 설정: 이 회원의 폰으로 푸시를 보낼지와, 어떤 종류만 알려 줄지. 웹의 알림 설정과 같은 값이고, 끈 종류도 알림
/// 목록에는 남습니다.
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen(
      {super.key, required this.api, required this.push});

  final ApiClient api;
  final PushAlerts push;

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  static const _path = '/api/v1/me/push/groups';

  List<_Kind>? _kinds;
  Object? _error;

  /// 보내고 있는 종류. 답이 올 때까지 다시 누르지 못합니다.
  final _sending = <String>{};
  late final AppLifecycleListener _back;

  @override
  void initState() {
    super.initState();
    _back = AppLifecycleListener(onResume: _load);
    _load();
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final json = await widget.api.get(_path) as List;
      // 그사이 누른 것이 있으면 옛 값일 수 있어 버립니다.
      if (!mounted || _sending.isNotEmpty) return;
      setState(() => _kinds = [
            for (final kind in json) _Kind(kind as Map<String, dynamic>)
          ]);
    } catch (e) {
      if (!mounted) return;
      if (e is ApiException && e.notFound) {
        // 종류를 고를 수 없는 서버: 푸시 스위치만 보입니다.
        setState(() => _kinds = const []);
      } else if (_kinds == null) {
        setState(() => _error = e);
      }
    }
  }

  Future<void> _turn(_Kind kind, bool on) async {
    setState(() => _sending.add(kind.id));
    try {
      await widget.api.put('$_path/${kind.id}', {'enabled': on});
      kind.on = on;
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _sending.remove(kind.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final kinds = _kinds;
    return Scaffold(
      appBar: AppBar(title: const Text('알림 설정')),
      body: kinds == null
          ? LoadingBody(error: _error, onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                PushSwitch(push: widget.push),
                if (kinds.isNotEmpty) ...[
                  const Divider(height: 16),
                  Row(children: [
                    const Text('알려 줄 종류'),
                    NoteButton(
                        about: '알려 줄 종류',
                        note: '알림은 늘 알림 목록에 쌓이고, 켠 종류만 푸시와 웹의 로그인 창으로 '
                            '알려 줍니다.\n\n'
                            '${[
                          for (final kind in kinds)
                            '${kind.label}: ${kind.description}'
                        ].join('\n')}'),
                  ]),
                ],
                for (final kind in kinds)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    title: Text(
                        kind.choosable ? kind.label : '${kind.label} (끌 수 없음)'),
                    value: kind.on,
                    onChanged: !kind.choosable || _sending.contains(kind.id)
                        ? null
                        : (on) => _turn(kind, on),
                  ),
              ],
            ),
    );
  }
}
