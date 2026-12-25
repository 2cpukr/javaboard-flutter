import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/consent_tiles.dart';
import '../widgets/required_mark.dart';

/// 회원가입: 웹 가입 화면과 같은 칸·규칙(아이디, 비밀번호, 닉네임, 이메일)과 약관 동의,
/// 앱은 만 14세 이상 확인을 더 묻습니다. 검사는 서버가 하고, 규칙과 틀린 이유는 서버 문구를 그대로
/// 칸 밑에 보입니다.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.session});

  final Session session;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  /// 칸 이름(서버가 규칙과 틀린 이유에 쓰는 이름) → 칸 제목. 보이는 차례대로.
  static const _boxes = {
    'username': '아이디',
    'password': '비밀번호',
    'passwordConfirm': '비밀번호 확인',
    'nickname': '닉네임',
    'email': '이메일',
  };
  final _inputs = {
    for (final name in _boxes.keys) name: TextEditingController()
  };
  final _places = {for (final name in _boxes.keys) name: GlobalKey()};
  final _scroll = ScrollController();
  SignupForm? _form;
  Object? _loadError;
  List<SignupConsent> get _consents => _form?.consents ?? const [];
  List<MarketingChannel> get _channels => _form?.channels ?? const [];
  final Set<String> _agreed = {};
  Set<String> _chosenChannels = {};
  bool _over14 = false;
  bool _showPassword = false;
  bool _busy = false;

  /// 틀린 칸 이름 → 이유. 그 칸을 고치면 지웁니다.
  final _wrong = <String, String>{};

  /// 칸이 아닌 것(약관, 연결) 때문에 가입하지 못한 이유.
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json = await widget.session.api.get('/api/v1/auth/register')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _form = SignupForm.from(json);
        _loadError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    for (final input in _inputs.values) {
      input.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  bool get _allAgreed =>
      _over14 && _consents.every((c) => _agreed.contains(c.id));

  void _agree(SignupConsent consent, bool on) => setState(() {
        if (on) {
          _agreed.add(consent.id);
          // 마케팅에 동의하면 받을 방법을 모두 골라 둡니다(웹과 같음).
          if (consent.marketing && _chosenChannels.isEmpty) {
            _chosenChannels = {for (final c in _channels) c.id};
          }
        } else {
          _agreed.remove(consent.id);
          if (consent.marketing) _chosenChannels = {};
        }
      });

  void _agreeAll(bool on) {
    for (final consent in _consents) {
      _agree(consent, on);
    }
    setState(() => _over14 = on);
  }

  String? _missing() {
    if (!_over14) return '만 14세 이상만 가입할 수 있습니다.';
    for (final c in _consents.where((c) => c.required)) {
      if (!_agreed.contains(c.id)) return '${c.title}에 동의해 주세요.';
    }
    if (_agreed.contains('marketing') &&
        _channels.isNotEmpty &&
        _chosenChannels.isEmpty) {
      return '마케팅 정보를 받을 방법을 하나 이상 고르세요.';
    }
    return null;
  }

  Future<void> _submit() async {
    final missing = _missing();
    if (missing != null) {
      setState(() => _error = missing);
      return;
    }
    // 키보드에 틀린 칸이 가리지 않게.
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _wrong.clear();
    });
    String text(String name) => _inputs[name]!.text;
    try {
      final verification = await widget.session.register({
        'username': text('username').trim(),
        'password': text('password'),
        'passwordConfirm': text('passwordConfirm'),
        'nickname': text('nickname').trim(),
        'email': text('email').trim(),
        'agreeTerms': _agreed.contains('terms'),
        'agreeCollection': _agreed.contains('collection'),
        'optionalConsents': [
          for (final c in _consents)
            if (!c.required && _agreed.contains(c.id)) c.id
        ],
        'channels': _chosenChannels.toList(),
        'over14': _over14,
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              verification ? '가입했습니다. 이메일로 보낸 인증 링크를 눌러 주세요.' : '가입했습니다.')));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _refused(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 틀린 이유를 그 칸 밑에 보이고 첫 틀린 칸으로 올라갑니다. 칸이 아닌 이유는 단추 위에.
  void _refused(Object e) {
    final reasons = {if (e is ApiException) ...e.fields};
    setState(() {
      for (final name in _boxes.keys) {
        if (reasons.remove(name) case final reason?) _wrong[name] = reason;
      }
      _error = _wrong.isEmpty ? '$e' : reasons.values.join('\n');
    });
    if (_wrong.isEmpty) return;
    _scroll.jumpTo(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final first = _places[_wrong.keys.firstOrNull]?.currentContext;
      if (first != null) {
        Scrollable.ensureVisible(first,
            alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      }
    });
  }

  /// 입력 칸 하나: 밑에 규칙, 틀렸으면 그 이유.
  Widget _box(String name,
      {bool secret = false, TextInputType? keyboard, String? fill}) {
    final colors = Theme.of(context).colorScheme;
    final reveal = widget.session.passwordReveal;
    return Padding(
      key: _places[name],
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: _inputs[name],
        decoration: InputDecoration(
          label: RequiredLabel(_boxes[name]!),
          helperText: _form!.hints[name],
          helperMaxLines: 3,
          errorText: _wrong[name],
          errorMaxLines: 3,
          suffixIcon: secret && reveal
              ? IconButton(
                  tooltip: _showPassword ? '비밀번호 숨기기' : '비밀번호 보기',
                  icon: Icon(
                      _showPassword ? Icons.visibility_off : Icons.visibility,
                      color: colors.onSurfaceVariant),
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                )
              : null,
        ),
        obscureText: secret && !(_showPassword && reveal),
        keyboardType: keyboard,
        autofillHints: [if (fill != null) fill],
        textInputAction: name == _boxes.keys.last ? null : TextInputAction.next,
        onChanged: (_) {
          if (_wrong.containsKey(name)) setState(() => _wrong.remove(name));
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final api = widget.session.api;
    if (_form == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('회원가입')),
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('가입 화면을 불러오지 못했습니다.\n$_loadError',
                      textAlign: TextAlign.center),
                  TextButton(onPressed: _load, child: const Text('다시 시도')),
                ]),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('회원가입')),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(24),
        children: [
          Column(children: [
            _box('username', fill: AutofillHints.newUsername),
            _box('password', secret: true, fill: AutofillHints.newPassword),
            _box('passwordConfirm', secret: true),
            _box('nickname'),
            _box('email',
                keyboard: TextInputType.emailAddress,
                fill: AutofillHints.email),
          ]),
          const SizedBox(height: 12),
          Card.outlined(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _allAgreed,
                    onChanged: (v) => _agreeAll(v ?? false),
                    title: Text.rich(TextSpan(children: [
                      TextSpan(
                          text: '전체 동의 ', style: theme.textTheme.titleSmall),
                      TextSpan(
                          text: '(선택 항목 포함)', style: theme.textTheme.bodySmall),
                    ])),
                  ),
                  const Divider(height: 1),
                  ConsentCheck(
                    title: '만 14세 이상',
                    sentence: '만 14세 이상입니다',
                    required: true,
                    value: _over14,
                    onChanged: (v) => setState(() => _over14 = v),
                  ),
                  for (final consent in _consents) ...[
                    ConsentCheck(
                      title: consent.title,
                      required: consent.required,
                      value: _agreed.contains(consent.id),
                      onChanged: (v) => _agree(consent, v),
                      onView: () => openPolicy(api, consent.url),
                    ),
                    if (consent.marketing)
                      ChannelChoices(
                        channels: _channels,
                        chosen: _chosenChannels,
                        enabled: _agreed.contains(consent.id),
                        onChanged: (v) => setState(() => _chosenChannels = v),
                      ),
                  ],
                  const Divider(height: 1),
                  Row(children: [
                    Expanded(
                      child: Text('회원 정보는 개인정보처리방침에 따라 처리됩니다.',
                          style: theme.textTheme.bodySmall),
                    ),
                    TextButton(
                      onPressed: () => openPolicy(api, _form!.privacyUrl),
                      child: const Text('보기'),
                    ),
                  ]),
                ],
              ),
            ),
          ),
          if (_error case final error? when error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child:
                  Text(error, style: TextStyle(color: theme.colorScheme.error)),
            ),
          const RequiredNote(padding: EdgeInsets.only(top: 24, bottom: 8)),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('가입하기'),
          ),
        ],
      ),
    );
  }
}
