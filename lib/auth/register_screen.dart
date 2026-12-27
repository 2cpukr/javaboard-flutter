import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../widgets/open_failure.dart';
import '../widgets/required_mark.dart';
import '../widgets/toast.dart';
import 'human_check.dart';
import 'password_field.dart';
import 'session.dart';
import 'signup_agreement.dart';
import 'social_sign_in.dart';

/// 회원가입: 웹 가입 화면과 같은 칸·규칙(아이디, 비밀번호, 닉네임, 이메일)과 약관 동의,
/// 앱은 만 14세 이상 확인을 더 묻습니다. 맨 위에는 SNS로 가입하는 아이콘이 있습니다.
///
/// [social]을 주면 브라우저에서 SNS 동의를 마치고 돌아온 사람의 마지막 단계입니다: SNS가 알려 준
/// 닉네임과 이메일을 채워 두고 동의만 받습니다.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({
    super.key,
    required this.session,
    this.social,
    this.links,
    this.openBrowser,
    this.humanCheck = WebViewHumanCheck.new,
  });

  final Session session;
  final SocialSignup? social;

  /// 테스트에서 바꿉니다([SocialSignIn]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;
  final HumanCheckWeb humanCheck;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

/// 가입 칸 하나.
class _Box {
  _Box(
    this.name,
    this.title,
    this.empty, {
    String? text,
    this.keyboard,
    this.fill,
  }) : input = TextEditingController(text: text);

  /// 서버가 규칙과 틀린 이유에 쓰는 이름.
  final String name;
  final String title;

  /// 비워 두고 보낼 때의 말.
  final String empty;
  final TextInputType? keyboard;
  final String? fill;
  final TextEditingController input;
  final focus = FocusNode();
  final place = GlobalKey();

  /// 틀린 이유. 고치면 지웁니다.
  String? wrong;

  bool get secret => name.startsWith('password');

  String get text => secret ? input.text : input.text.trim();

  void dispose() {
    input.dispose();
    focus.dispose();
  }
}

class _RegisterScreenState extends State<RegisterScreen> {
  /// 보이는 차례대로.
  late final _boxes = [
    if (widget.social == null) ...[
      _Box(
        'username',
        '아이디',
        '아이디를 입력하세요.',
        keyboard: TextInputType.visiblePassword, // 영문 자판
        fill: AutofillHints.newUsername,
      ),
      _Box('password', '비밀번호', '비밀번호를 입력하세요.', fill: AutofillHints.newPassword),
      // 쓴 글자를 볼 수 없는 사이트에서만 한 번 더 씁니다.
      if (!widget.session.passwordReveal)
        _Box('passwordConfirm', '비밀번호 확인', '비밀번호를 한 번 더 입력하세요.'),
    ],
    _Box('nickname', '닉네임', '닉네임을 입력하세요.', text: widget.social?.nickname),
    _Box(
      'email',
      '이메일',
      '이메일을 입력하세요.',
      text: widget.social?.email,
      keyboard: TextInputType.emailAddress,
      fill: AutofillHints.email,
    ),
  ];

  SignupAgreement? _agreement;
  Object? _loadError;
  bool _busy = false;

  /// 사람 확인을 마치고 받은 티켓. 닉네임이 겹치는 등으로 다시 보낼 때 또 확인하지 않게 둡니다.
  String? _humanTicket;

  /// 칸이 아닌 것(약관, 연결) 때문에 가입하지 못한 이유.
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final box in _boxes) {
      box.focus.addListener(() => _left(box));
    }
    _load();
  }

  Future<void> _load() async {
    if (_loadError != null) setState(() => _loadError = null);
    try {
      final json = await widget.session.api.get(
        '/api/v1/auth/register',
      ) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() => _agreement = SignupAgreement(SignupForm.from(json)));
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  @override
  void dispose() {
    for (final box in _boxes) {
      box.dispose();
    }
    super.dispose();
  }

  /// 칸이 틀렸으면 이유. 빈 칸은 보낼 때만 봅니다.
  String? _problem(_Box box, {bool sending = false}) {
    if (box.text.isEmpty) return sending ? box.empty : null;
    if (box.name == 'passwordConfirm') {
      final password = _boxes.firstWhere((box) => box.name == 'password');
      return box.text == password.text ? null : '비밀번호가 서로 다릅니다.';
    }
    return _agreement!.form.problem(box.name, box.text);
  }

  /// 칸을 떠나면 틀린 것을 바로 알립니다(웹과 같음).
  void _left(_Box box) {
    if (box.focus.hasFocus || !mounted) return;
    if (_problem(box) case final reason?) setState(() => box.wrong = reason);
  }

  /// 틀렸다고 알린 칸은 쓰는 대로 다시 봅니다. 비밀번호를 고치면 비밀번호 확인도.
  void _typed(_Box box) {
    for (final each in _boxes) {
      if (each.wrong == null) continue;
      if (each == box || each.name == '${box.name}Confirm') {
        setState(() => each.wrong = _problem(each));
      }
    }
  }

  Future<void> _submit() async {
    // 키보드에 틀린 칸이 가리지 않게.
    FocusScope.of(context).unfocus();
    final agreement = _agreement!;
    setState(() {
      for (final box in _boxes) {
        box.wrong = _problem(box, sending: true);
      }
      _error = agreement.missing;
    });
    if (_showWrong() || _error != null) return;
    setState(() => _busy = true);
    try {
      final joined = await _register({
        for (final box in _boxes) ...{
          if (box.name == 'password') 'passwordConfirm': box.text,
          box.name: box.text,
        },
        ...agreement.values,
      });
      if (!joined) return;
      // 비밀번호 관리자가 새 비밀번호를 저장할지 묻게 합니다.
      TextInput.finishAutofillContext();
      if (!mounted) return;
      toast(
        context,
        widget.session.emailAwaited != null
            ? '가입했습니다. 이메일로 보낸 인증 링크를 눌러 주세요.'
            : '가입했습니다.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _refused(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 가입을 보냅니다. 서버가 사람 확인을 먼저 하라고 하면 확인 창을 띄우고, 확인되면 바로 다시
  /// 보냅니다. 창을 그냥 닫았으면 false.
  Future<bool> _register(Map<String, dynamic> form) async {
    Future<void> send() => widget.session.register(
          form,
          social: widget.social,
          humanTicket: _humanTicket,
        );
    try {
      await send();
    } on ApiException catch (e) {
      if (e.code != ApiException.humanCheck) rethrow;
      if (!mounted) return false;
      final page = Uri.parse(widget.session.api.resolve('/challenge/app'));
      _humanTicket = await askHuman(context, page, widget.humanCheck);
      if (_humanTicket == null) return false;
      await send();
    }
    return true;
  }

  /// 서버가 거절한 이유를 그 칸 밑에 보입니다. 칸이 아닌 이유는 단추 위에.
  void _refused(Object e) {
    final reasons = {if (e is ApiException) ...e.fields};
    setState(() {
      for (final box in _boxes) {
        box.wrong = reasons.remove(box.name);
      }
      final others = reasons.values.join('\n');
      _error = others.isEmpty && _boxes.every((box) => box.wrong == null)
          ? '$e'
          : others;
    });
    _showWrong();
  }

  /// 틀린 칸이 있으면 첫 칸이 보이게 하고 true.
  bool _showWrong() {
    final first = _boxes.where((box) => box.wrong != null).firstOrNull;
    if (first == null) return false;
    // 키보드가 닫히고 이유가 그려진 다음에.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => first.place.currentContext?.findRenderObject()?.showOnScreen(),
    );
    return true;
  }

  /// 입력 칸 하나: 밑에 규칙, 틀렸으면 그 이유.
  Widget _field(_Box box, _Box? next) {
    final decoration = InputDecoration(
      label: RequiredLabel(box.title),
      helperText: _agreement!.form.hints[box.name],
      helperMaxLines: 3,
      errorText: box.wrong,
      errorMaxLines: 3,
    );
    final action = next == null ? TextInputAction.done : TextInputAction.next;
    // 키보드의 "다음"은 눈 단추가 아니라 다음 칸으로.
    final onEditingComplete = next == null
        ? null
        : () {
            box.input.clearComposing();
            next.focus.requestFocus();
          };
    return Padding(
      key: box.place,
      padding: const EdgeInsets.only(bottom: 12),
      child: box.secret
          ? PasswordField(
              controller: box.input,
              focusNode: box.focus,
              decoration: decoration,
              eye: widget.session.passwordReveal,
              shown: true,
              autofillHints: [if (box.fill case final fill?) fill],
              textInputAction: action,
              onChanged: (_) => _typed(box),
              onEditingComplete: onEditingComplete,
            )
          : TextField(
              controller: box.input,
              focusNode: box.focus,
              decoration: decoration,
              keyboardType: box.keyboard,
              autocorrect: false,
              autofillHints: [if (box.fill case final fill?) fill],
              textInputAction: action,
              onChanged: (_) => _typed(box),
              onEditingComplete: onEditingComplete,
            ),
    );
  }

  /// 칸 위: SNS 아이콘과 "아이디로 가입", SNS로 가입하는 중이면 어느 SNS인지.
  List<Widget> _top(TextTheme text) {
    if (widget.social case final social?) {
      return [
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: social.provider,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const TextSpan(text: ' 계정으로 가입합니다.'),
            ],
          ),
          style: text.bodyLarge,
        ),
        const RequiredNote(padding: EdgeInsets.only(top: 4, bottom: 8)),
      ];
    }
    return [
      SocialSignIn(
        session: widget.session,
        action: '가입',
        busy: _busy,
        onBusy: (busy) => setState(() => _busy = busy),
        onSignedIn: () => Navigator.of(context).pop(true),
        links: widget.links,
        openBrowser: widget.openBrowser,
      ),
      Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (widget.session.socialProviders.isNotEmpty)
            Text('아이디로 가입', style: text.titleSmall),
          const RequiredNote(padding: EdgeInsets.zero),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final agreement = _agreement;
    return Scaffold(
      appBar: AppBar(title: const Text('회원가입')),
      body: agreement == null
          ? LoadingBody(error: _loadError, onRetry: _load)
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ..._top(theme.textTheme),
                  AutofillGroup(
                    onDisposeAction: AutofillContextAction.cancel,
                    child: Column(
                      children: [
                        for (final (i, box) in _boxes.indexed)
                          _field(box, _boxes.elementAtOrNull(i + 1)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SignupAgreementCard(
                    agreement: agreement,
                    api: widget.session.api,
                    onChanged: () => setState(() {}),
                  ),
                  if (_error case final error? when error.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        error,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: const Text('가입하기'),
                  ),
                ],
              ),
            ),
    );
  }
}
