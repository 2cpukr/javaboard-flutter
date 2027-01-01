import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../board/feed_row.dart';
import '../widgets/confirm.dart';
import '../widgets/paged_list.dart';
import '../widgets/shown_values.dart';
import '../widgets/toast.dart';

/// 로그인 기록: 지금 로그인한 기기(하나씩 또는 이 기기만 남기고 모두 로그아웃), 그 아래에 최근 90일의 로그인과
/// 내 계정으로 실패한 시도(새것부터).
class SignInHistoryScreen extends StatefulWidget {
  const SignInHistoryScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SignInHistoryScreen> createState() => _SignInHistoryScreenState();
}

class _SignInHistoryScreenState extends State<SignInHistoryScreen> {
  static const _path = '/api/v1/me/sign-ins';
  static const _devicesPath = '/api/v1/me/devices';

  List<Map<String, dynamic>> _devices = const [];
  int? _total;

  Future<PageData<Map<String, dynamic>>> _load(int page) async {
    if (page == 1) await _loadDevices();
    final json = await widget.api.get('$_path?page=$page') as Map;
    if (mounted) setState(() => _total = (json['total'] as num?)?.toInt());
    return pageOf(json);
  }

  Future<void> _loadDevices() async {
    try {
      final json = await widget.api.get(_devicesPath) as List;
      if (mounted) setState(() => _devices = json.cast<Map<String, dynamic>>());
    } on ApiException {
      // 기기 목록이 없는 서버: 기록만 보입니다.
    }
  }

  Future<void> _end(Map<String, dynamic> device) async {
    final ai = device['kind'] == 'AI';
    final sure = await confirm(
        context, '${device['name']}${ai ? '의 연결을 끊을까요?' : '에서 로그아웃할까요?'}',
        action: '로그아웃');
    if (!sure) return;
    await _tell(
        () => widget.api.delete('$_devicesPath/${device['key']}'), '로그아웃했습니다.');
  }

  Future<void> _endOthers() async {
    final sure = await confirm(context,
        '지금 쓰는 이 기기만 남기고 다른 컴퓨터, 휴대폰, 앱의 로그인을 모두 끊을까요? 연결한 AI 앱도 끊깁니다.',
        action: '모두 로그아웃');
    if (!sure) return;
    await _tell(
        () => widget.api.post('$_path/end-others'), '다른 기기를 모두 로그아웃했습니다.');
  }

  /// [end]를 하고 결과를 알린 뒤 기기 목록을 다시 받습니다(이미 끊긴 기기였어도 사라지게).
  Future<void> _tell(Future<Object?> Function() end, String done) async {
    try {
      await end();
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    try {
      await _loadDevices();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('로그인 기록')),
        body: PagedList<Map<String, dynamic>>(
          emptyText: '기록이 없습니다.',
          header: _header(context),
          load: _load,
          itemBuilder: _row,
        ),
      );

  Widget _header(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_devices.isNotEmpty) ...[
            _title(context, '로그인한 기기', '${_devices.length}대'),
            for (final device in _devices) _device(context, device),
          ],
          if (_devices.length != 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: OutlinedButton(
                  onPressed: _endOthers, child: const Text('다른 기기 모두 로그아웃')),
            ),
          const Divider(height: 1),
          _title(context, '로그인 기록', _total == null ? '90일' : '90일 $_total건'),
        ],
      );

  static Widget _title(BuildContext context, String name, String count) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Text.rich(TextSpan(children: [
          TextSpan(
              text: '$name  ',
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
          TextSpan(text: count, style: ArticleTile.metaStyle(context)),
        ])),
      );

  Widget _device(BuildContext context, Map<String, dynamic> device) {
    final meta = ArticleTile.metaStyle(context);
    final current = device['current'] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(children: [
        Icon(
            switch (device['kind']) {
              'AI' => Icons.auto_awesome_outlined,
              'PHONE' => Icons.smartphone_outlined,
              _ => Icons.desktop_windows_outlined,
            },
            size: 20,
            color: meta?.color),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '${device['name']}'),
                if (current)
                  TextSpan(
                      text: '  지금 이 기기',
                      style: meta?.copyWith(
                          color: Theme.of(context).colorScheme.primary)),
              ])),
              Text(
                  _spaced([
                    device['methodName'],
                    device['ipAddress'],
                    current ? '지금 사용 중' : device['used']
                  ]),
                  style: meta),
            ],
          ),
        ),
        if (!current)
          OutlinedButton(
              onPressed: () => _end(device),
              child: Text('로그아웃', semanticsLabel: '${device['name']} 로그아웃')),
      ]),
    );
  }

  static Widget _row(BuildContext context, Map<String, dynamic> entry) {
    final success = entry['success'] == true;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final time = noSeconds(entry['time']);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(TextSpan(children: [
            // 90일 안의 기록이라 연도는 뺍니다.
            TextSpan(text: '${time.replaceFirst(RegExp(r'^\d{4}-'), '')}   '),
            TextSpan(
                text: '${entry['result'] ?? ''}',
                style: TextStyle(
                    color: success
                        ? Color(dark ? 0xFFA7F3D0 : 0xFF047857)
                        : Theme.of(context).colorScheme.error)),
          ])),
          Text(_spaced([entry['method'], entry['ipAddress'], entry['browser']]),
              style: ArticleTile.metaStyle(context)),
        ],
      ),
    );
  }

  static String _spaced(List<Object?> values) =>
      values.where((each) => '${each ?? ''}'.isNotEmpty).join('  ');
}
