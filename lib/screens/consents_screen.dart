import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/consent_tiles.dart';

/// 내 정보 > 선택 동의: 관리자가 켠 선택 동의(마케팅 수신 등)를 바꾸고,
/// 마케팅은 받을 방법도 고릅니다(PUT /api/v1/me/consents). 웹에서 그사이 철회한 동의가 되살아나지 않게,
/// 열 때와 앱으로 돌아올 때 지금 값을 다시 받고 이 화면에서 바꾼 항목만 저장합니다.
class ConsentsScreen extends StatefulWidget {
  const ConsentsScreen(
      {super.key, required this.session, required this.consents});

  final Session session;
  final List<MyConsent> consents;

  @override
  State<ConsentsScreen> createState() => _ConsentsScreenState();
}

class _ConsentsScreenState extends State<ConsentsScreen> {
  late List<MyConsent> _consents = widget.consents;
  late Set<String> _agreed = _agreedOf(_consents);
  late Set<String> _chosen = _chosenOf(_consents);
  bool _saving = false;
  String? _error;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onShow: _renew);
    _renew();
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  /// 서버의 지금 동의를 받아 보입니다. 이 화면에서 바꾸던 항목은 그대로 둡니다.
  Future<void> _renew() async {
    final before = _consents;
    final List<MyConsent> now;
    try {
      now = MyConsent.listFrom(await widget.session.api
          .get('/api/v1/me/profile') as Map<String, dynamic>);
    } catch (_) {
      // 보이던 값 그대로. 저장할 때 바꾼 항목만 보내므로 옛 값이 저장되지는 않습니다.
      return;
    }
    if (!mounted || _saving || !identical(before, _consents)) return;
    setState(() {
      _agreed = _mine(_agreed, _agreedOf(before), _agreedOf(now));
      _chosen = _agreed.contains('marketing')
          ? _mine(_chosen, _chosenOf(before), _chosenOf(now))
          : {};
      _consents = now;
    });
  }

  /// [before]로 연 화면에서 [here]로 바꾼 항목은 바꾼 대로, 나머지는 [now] 그대로.
  static Set<String> _mine(
          Set<String> here, Set<String> before, Set<String> now) =>
      now.difference(before.difference(here)).union(here.difference(before));

  static Set<String> _agreedOf(List<MyConsent> consents) => {
        for (final c in consents)
          if (c.agreed) c.id
      };

  static Set<String> _chosenOf(List<MyConsent> consents) => {
        for (final c in consents)
          for (final ch in c.channels)
            if (ch.chosen) ch.id
      };

  List<MarketingChannel> get _channels => [
        for (final c in _consents)
          if (c.marketing) ...c.channels
      ];

  void _agree(MyConsent consent, bool on) => setState(() {
        if (on) {
          _agreed.add(consent.id);
          if (consent.marketing && _chosen.isEmpty) {
            _chosen = {for (final c in consent.channels) c.id};
          }
        } else {
          _agreed.remove(consent.id);
          if (consent.marketing) _chosen = {};
        }
      });

  Future<void> _save() async {
    if (_agreed.contains('marketing') &&
        _channels.isNotEmpty &&
        _chosen.isEmpty) {
      setState(() => _error = '마케팅 정보를 받을 방법을 하나 이상 고르세요.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final res = await widget.session.api.put('/api/v1/me/consents', {
        'agreed': _agreed.toList(),
        'channels': _chosen.toList(),
        // 화면을 열 때의 값. 서버는 여기에서 바뀐 항목만 저장합니다.
        'agreedBefore': _agreedOf(_consents).toList(),
        'channelsBefore': _chosenOf(_consents).toList(),
      }) as Map<String, dynamic>;
      final saved = MyConsent.listFrom(res);
      if (!mounted) return;
      setState(() {
        _consents = saved;
        _agreed = _agreedOf(saved);
        _chosen = _chosenOf(saved);
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('선택 동의를 저장했습니다.')));
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final api = widget.session.api;
    return Scaffold(
      appBar: AppBar(title: const Text('선택 동의')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('동의하지 않아도 사이트를 쓸 수 있습니다. 언제든 바꿀 수 있습니다.',
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          for (final consent in _consents) ...[
            ConsentCheck(
              title: consent.title,
              required: false,
              value: _agreed.contains(consent.id),
              onChanged: (v) => _agree(consent, v),
              onView: () => openPolicy(api, '/policies/${consent.id}'),
            ),
            if (consent.agreed && consent.agreedAt != null)
              Padding(
                padding: const EdgeInsets.only(left: 48),
                child: Text('${consent.agreedAt}에 동의함',
                    style: theme.textTheme.bodySmall),
              ),
            if (consent.marketing)
              ChannelChoices(
                channels: consent.channels,
                chosen: _chosen,
                enabled: _agreed.contains(consent.id),
                onChanged: (v) => setState(() => _chosen = v),
              ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('저장'),
          ),
        ],
      ),
    );
  }
}
