import 'package:flutter/material.dart';

import '../api/request_key.dart';
import '../auth/session.dart';
import '../widgets/member_blocks.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';

/// 포인트 선물하기(웹의 /my/points/gift와 같음): 받는 회원 닉네임, 선물할 포인트, 메시지(선택).
/// 입력하는 동안 "받는 회원 +N점, 내 포인트 −M점(수수료·쪽지 포함)"을 보이고 모자라면 빨간 글씨.
/// 메시지를 쓰면 내 이름의 쪽지로 함께 보냅니다(쪽지 비용이 더 듦).
class PointGiftScreen extends StatefulWidget {
  const PointGiftScreen({super.key, required this.session, this.to});

  final Session session;

  /// 이름 메뉴에서 왔으면 받는 회원 닉네임.
  final String? to;

  @override
  State<PointGiftScreen> createState() => _PointGiftScreenState();
}

class _PointGiftScreenState extends State<PointGiftScreen> {
  static const _maxMessage = 100;

  late final _nickname = TextEditingController(text: widget.to ?? '');
  final _points = TextEditingController();
  final _message = TextEditingController();
  Map<String, dynamic>? _info;
  Object? _loadError;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loadError != null) setState(() => _loadError = null);
    try {
      final json = await widget.session.api.get('/api/v1/me/points/gift');
      if (mounted) setState(() => _info = json as Map<String, dynamic>);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    _nickname.dispose();
    _points.dispose();
    _message.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _rules =>
      ((_info?['rules'] as Map?) ?? const {}).cast<String, dynamic>();

  int _rule(String name) => (_rules[name] as num?)?.toInt() ?? 0;

  int get _balance => (_info?['balance'] as num?)?.toInt() ?? 0;

  final _once = RequestKey();

  Future<void> _give() async {
    final nickname = _nickname.text.trim();
    final points = int.tryParse(_points.text.trim());
    if (nickname.isEmpty || points == null) {
      setState(() => _error = '받는 회원 닉네임과 선물할 포인트를 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = _message.text.trim();
      final result =
          await widget.session.api.postOnce(_once, '/api/v1/me/points/gift', {
        'nickname': nickname,
        'points': points,
        if (message.isNotEmpty) 'message': message,
      }) as Map<String, dynamic>;
      if (!mounted) return;
      toast(context,
          '${result['nickname'] ?? nickname}님에게 ${commas((result['points'] as num?) ?? points)}점을 선물했습니다.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 입력한 포인트로 받는 회원에게 갈 것과 내 포인트에서 빠질 것(수수료는 서버처럼 버림).
  Widget? _total(ThemeData theme) {
    final points = int.tryParse(_points.text.trim()) ?? 0;
    if (points < 1) return null;
    final fee = points * _rule('feePercent') ~/ 100;
    final messageCost = _message.text.trim().isEmpty ? 0 : _rule('messageCost');
    final paid = points + fee + messageCost;
    final parts = [
      if (fee > 0) '수수료 ${commas(fee)}점',
      if (messageCost > 0) '쪽지 ${commas(messageCost)}점',
    ];
    final short = paid - _balance;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        '받는 회원 +${commas(points)}점, 내 포인트 −${commas(paid)}점'
        '${parts.isEmpty ? '' : ' (${parts.join(', ')} 포함)'}'
        '${short > 0 ? ' · ${commas(short)}점 모자랍니다' : ''}',
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: short > 0 ? theme.colorScheme.error : null),
      ),
    );
  }

  Widget _cell(ThemeData theme, String label, String value) => Expanded(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelSmall),
              Text(value,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;
    final limitCount = _rule('limitCount');
    final left = (info?['giftsLeft'] as num?)?.toInt() ?? -1;
    final messageCost = _rule('messageCost');
    final total = _total(theme);
    return Scaffold(
      appBar: AppBar(
        title: const Text('포인트 선물하기'),
        actions: [
          if (info != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                  onPressed: _busy ? null : _give, child: const Text('선물하기')),
            ),
        ],
      ),
      body: _loadError != null
          ? Center(child: OpenFailure(_loadError!, onRetry: _load))
          : info == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text('내 포인트를 다른 회원에게 선물합니다. '
                        '받는 회원에게 바로 들어가고 되돌릴 수 없습니다.'),
                    const SizedBox(height: 12),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(children: [
                        Row(children: [
                          _cell(theme, '내 포인트', '${commas(_balance)}점'),
                          _cell(theme, '한 번에',
                              '${commas(_rule('min'))}~${commas(_rule('max'))}점'),
                        ]),
                        Row(children: [
                          _cell(
                              theme, '수수료(내가 더 냄)', '${_rule('feePercent')}%'),
                          _cell(
                              theme,
                              '보낼 수 있는 횟수',
                              limitCount > 0
                                  ? '${_rule('limitDays')}일에 $limitCount번'
                                      '${left >= 0 ? ' (남은 $left번)' : ''}'
                                  : '제한 없음'),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _nickname,
                      decoration: const InputDecoration(
                        label: RequiredLabel('받는 회원 닉네임'),
                        helperText: '선물받을 회원의 닉네임을 정확히 입력하세요.',
                      ),
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _points,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          label: RequiredLabel('선물할 포인트')),
                      onChanged: (_) => setState(() {}),
                      textInputAction: TextInputAction.next,
                    ),
                    if (total != null) total,
                    const SizedBox(height: 12),
                    TextField(
                      controller: _message,
                      maxLength: _maxMessage,
                      decoration: InputDecoration(
                        labelText: '메시지',
                        helperText:
                            '쓰면 선물과 함께 내 이름으로 쪽지를 보냅니다($_maxMessage자까지).'
                            '${messageCost > 0 ? ' 쪽지 비용 ${commas(messageCost)}점이 더 듭니다.' : ''}',
                        helperMaxLines: 3,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const RequiredNote(),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_error!,
                            style: TextStyle(color: theme.colorScheme.error)),
                      ),
                  ],
                ),
    );
  }
}
