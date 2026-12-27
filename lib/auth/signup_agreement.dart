import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../member/consent_tiles.dart';
import 'signup_models.dart';

/// 가입할 때 고른 동의: 약관, 만 14세 이상, 마케팅 정보를 받을 방법.
class SignupAgreement {
  SignupAgreement(this.form);

  final SignupForm form;
  final _agreed = <String>{};
  var _channels = <String>{};
  var _over14 = false;

  bool get _all =>
      _over14 && form.consents.every((c) => _agreed.contains(c.id));

  void _agree(SignupConsent consent, bool on) {
    if (on) {
      _agreed.add(consent.id);
      // 마케팅에 동의하면 받을 방법을 모두 골라 둡니다(웹과 같음).
      if (consent.marketing && _channels.isEmpty) {
        _channels = {for (final c in form.channels) c.id};
      }
    } else {
      _agreed.remove(consent.id);
      if (consent.marketing) _channels = {};
    }
  }

  void _agreeAll(bool on) {
    for (final consent in form.consents) {
      _agree(consent, on);
    }
    _over14 = on;
  }

  /// 아직 가입할 수 없는 이유. 다 골랐으면 null.
  String? get missing {
    if (!_over14) return '만 14세 이상만 가입할 수 있습니다.';
    for (final c in form.consents.where((c) => c.required)) {
      if (!_agreed.contains(c.id)) return '${c.title}에 동의해 주세요.';
    }
    if (_agreed.contains('marketing') &&
        form.channels.isNotEmpty &&
        _channels.isEmpty) {
      return '마케팅 정보를 받을 방법을 하나 이상 고르세요.';
    }
    return null;
  }

  /// 가입할 때 함께 보낼 값.
  Map<String, dynamic> get values => {
        'agreeTerms': _agreed.contains('terms'),
        'agreeCollection': _agreed.contains('collection'),
        'optionalConsents': [
          for (final c in form.consents)
            if (!c.required && _agreed.contains(c.id)) c.id,
        ],
        'channels': _channels.toList(),
        'over14': _over14,
      };
}

/// 가입 화면의 동의 상자. 고를 때마다 [onChanged]를 부릅니다.
class SignupAgreementCard extends StatelessWidget {
  const SignupAgreementCard({
    super.key,
    required this.agreement,
    required this.api,
    required this.onChanged,
  });

  final SignupAgreement agreement;
  final ApiClient api;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    void change(VoidCallback choose) {
      choose();
      onChanged();
    }

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: agreement._all,
              onChanged: (v) => change(() => agreement._agreeAll(v ?? false)),
              title: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '전체 동의 ', style: theme.textTheme.titleSmall),
                    TextSpan(
                      text: '(선택 항목 포함)',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const Divider(height: 1),
            ConsentCheck(
              title: '만 14세 이상',
              sentence: '만 14세 이상입니다',
              required: true,
              value: agreement._over14,
              onChanged: (v) => change(() => agreement._over14 = v),
            ),
            for (final consent in agreement.form.consents) ...[
              ConsentCheck(
                title: consent.title,
                required: consent.required,
                value: agreement._agreed.contains(consent.id),
                onChanged: (v) => change(() => agreement._agree(consent, v)),
                onView: () => openPolicy(api, consent.url),
              ),
              if (consent.marketing)
                ChannelChoices(
                  channels: agreement.form.channels,
                  chosen: agreement._channels,
                  enabled: agreement._agreed.contains(consent.id),
                  onChanged: (v) => change(() => agreement._channels = v),
                ),
            ],
            const Divider(height: 1),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '회원 정보는 개인정보처리방침에 따라 처리됩니다.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                TextButton(
                  onPressed: () => openPolicy(api, agreement.form.privacyUrl),
                  child: const Text('보기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
