import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../auth/social_browser.dart';
import '../screens/register_screen.dart';
import '../screens/social_link_screen.dart';
import 'social_mark.dart';

/// 로그인과 회원가입 맨 위의 SNS 아이콘 한 줄(서버에서 켠 것만, 없으면 자리도 없음)과 "또는".
///
/// 누르면 바깥 브라우저에서 동의만 하고, 브라우저가 앱 주소(javaboard://auth)를 열어 바로 돌아옵니다.
/// 회원이면 그대로 로그인하고, 처음이면 앱 화면에서 가입하거나 같은 이메일로 가입한 계정에 연동합니다.
class SocialSignIn extends StatefulWidget {
  const SocialSignIn({
    super.key,
    required this.session,
    required this.action,
    required this.busy,
    required this.onBusy,
    required this.onSignedIn,
    this.links,
    this.openBrowser,
  });

  final Session session;

  /// 화면 낭독기가 "네이버로 가입"처럼 읽을 말.
  final String action;

  /// 화면이 서버의 답을 기다리는 중인지. 이 줄이 기다리기 시작하고 끝낼 때 [onBusy]로 알립니다.
  final bool busy;
  final ValueChanged<bool> onBusy;
  final VoidCallback onSignedIn;

  /// 브라우저가 연 앱 주소가 들어오는 곳(테스트에서 바꿈). 기본은 기기의 앱 링크.
  final Stream<Uri>? links;

  /// 주소를 바깥 브라우저로 여는 방법(테스트에서 바꿈).
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<SocialSignIn> createState() => _SocialSignInState();
}

class _SocialSignInState extends State<SocialSignIn> {
  String? _error;

  late final _browser = SocialBrowser(
    widget.session,
    links: widget.links,
    openBrowser: widget.openBrowser,
    onCode: (code, verifier) => _run(() async {
      await widget.session.socialExchange(code, verifier);
      return true;
    }),
    onSignup: (ticket, verifier) => _run(() async {
      final social = await widget.session.socialSignup(ticket, verifier);
      return mounted && await _finish(social);
    }),
    onError: (message) {
      if (mounted) setState(() => _error = message);
    },
  );

  /// 아직 회원이 아닌 SNS 계정의 마지막 단계. 가입하거나 연동했으면 true.
  Future<bool> _finish(SocialSignup social) async =>
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => social.account == null
              ? RegisterScreen(session: widget.session, social: social)
              : SocialLinkScreen(session: widget.session, social: social),
        ),
      ) ==
      true;

  /// 브라우저에서 돌아온 뒤의 일. 로그인됐으면 [SocialSignIn.onSignedIn].
  Future<void> _run(Future<bool> Function() signIn) async {
    if (!mounted) return;
    widget.onBusy(true);
    var signedIn = false;
    try {
      signedIn = await signIn();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
    if (!mounted) return;
    widget.onBusy(false);
    if (signedIn) widget.onSignedIn();
  }

  void _open(SocialProvider provider) {
    setState(() => _error = null);
    _browser.open(provider);
  }

  @override
  void dispose() {
    _browser.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providers = widget.session.socialProviders;
    if (providers.isEmpty) return const SizedBox.shrink();
    return Column(
      children: [
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 20,
          runSpacing: 12,
          children: [
            for (final provider in providers)
              SocialMarkButton(
                id: provider.id,
                label: provider.label,
                tooltip: '${provider.label}로 ${widget.action}',
                onPressed: widget.busy ? null : () => _open(provider),
              ),
          ],
        ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(child: Divider()),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text('또는'),
              ),
              Expanded(child: Divider()),
            ],
          ),
        ),
      ],
    );
  }
}
