import '../member/member_models.dart';

/// 가입 때 묻는 약관 하나(GET /api/v1/app의 signupConsents).
/// [required]가 아니면 선택 동의(관리자가 켠 것)입니다.
class SignupConsent {
  const SignupConsent({
    required this.id,
    required this.title,
    required this.required,
    required this.url,
  });

  factory SignupConsent.from(Map<String, dynamic> json) => SignupConsent(
        id: json['id'] as String,
        title: (json['title'] as String?) ?? '',
        required: json['required'] == true,
        url: (json['url'] as String?) ?? '/policies/${json['id']}',
      );

  final String id;
  final String title;
  final bool required;

  /// 약관 웹 주소(사이트 기준 경로).
  final String url;

  /// 마케팅 정보 수신 동의: 동의하면 받을 방법을 하나 이상 고릅니다.
  bool get marketing => id == 'marketing';
}

/// 가입 화면이 묻는 것(GET /api/v1/auth/register): 약관, 마케팅 받을 방법, 개인정보처리방침 주소, 칸의 규칙.
class SignupForm {
  const SignupForm(
      {required this.consents,
      required this.channels,
      required this.privacyUrl,
      this.hints = const {},
      this.rules = const {}});

  factory SignupForm.from(Map<String, dynamic> json) => SignupForm(
        consents: ((json['consents'] as List?) ?? const [])
            .map((c) => SignupConsent.from(c as Map<String, dynamic>))
            .toList(),
        channels: ((json['channels'] as List?) ?? const [])
            .map((c) => MarketingChannel.from(c as Map<String, dynamic>))
            .toList(),
        privacyUrl: (json['privacyUrl'] as String?) ?? '/policies/privacy',
        hints: {
          for (final MapEntry(:key, :value)
              in ((json['hints'] as Map?) ?? const {}).entries)
            '$key': '$value'
        },
        rules: {
          for (final MapEntry(:key, :value)
              in ((json['rules'] as Map?) ?? const {}).entries)
            '$key': [
              for (final rule in value as List)
                BoxRule.from(rule as Map<String, dynamic>),
            ],
        },
      );

  final List<SignupConsent> consents;
  final List<MarketingChannel> channels;
  final String privacyUrl;

  /// 칸 이름 → 그 칸의 규칙("2~30자"). 규칙이 없는 칸은 없습니다.
  final Map<String, String> hints;

  /// 칸 이름 → 보내기 전에 볼 규칙들.
  final Map<String, List<BoxRule>> rules;

  /// 그 칸에 쓴 글이 규칙에 맞지 않으면 할 말, 맞으면 null.
  String? problem(String box, String text) =>
      BoxRule.problem(rules[box] ?? const [], text);
}

/// 칸에 쓴 글이 맞아야 하는 규칙 하나(웹 가입 화면과 같은 것).
class BoxRule {
  BoxRule.from(Map<String, dynamic> json)
      : _pattern = RegExp(json['pattern'] as String, unicode: true),
        _message = json['message'] as String,
        _missing = json['missing'] as String?;

  final RegExp _pattern;
  final String _message;

  /// 모자란 것("숫자"). 이런 규칙은 어긴 것을 모아 한 번에 말합니다.
  final String? _missing;

  /// 어긴 첫 규칙의 말: "비밀번호에 더 필요한 것: 숫자, 특수문자". 다 맞으면 null.
  static String? problem(List<BoxRule> rules, String text) {
    final broken = rules.where((rule) => !rule._pattern.hasMatch(text));
    final first = broken.firstOrNull;
    if (first == null || first._missing == null) return first?._message;
    return first._message +
        broken.map((rule) => rule._missing).nonNulls.join(', ');
  }
}

/// 브라우저에서 SNS 로그인을 마쳤지만 아직 회원이 아닌 계정(POST /api/v1/auth/social/signup).
/// 가입하거나 있는 계정에 연동할 때 [proof]를 함께 보냅니다.
class SocialSignup {
  SocialSignup(this.proof, Map<String, dynamic> json)
      : provider = json['provider'] as String,
        nickname = json['nickname'] as String?,
        email = json['email'] as String?,
        account = switch (json['account']) {
          final Map account => (
              username: account['username'] as String?,
              refusal: account['refusal'] as String?,
            ),
          _ => null,
        };

  /// 서버가 준 티켓과, 앱만 아는 확인 값.
  final Map<String, String> proof;

  /// SNS 이름("카카오").
  final String provider;

  /// SNS가 알려 준 것. 없거나 쓸 수 없으면 null.
  final String? nickname;
  final String? email;

  /// 같은 이메일로 가입한 계정: 일부를 가린 아이디(알려 줄 수 없으면 null)와 연동할 수 없는 이유.
  final ({String? username, String? refusal})? account;
}

/// 앱에서 쓸 수 있는 SNS(GET /api/v1/app의 socialProviders).
class SocialProvider {
  const SocialProvider(this.id, this.label, this.startPath);

  factory SocialProvider.from(Map<String, dynamic> json) => SocialProvider(
        (json['id'] as String?) ?? '',
        (json['label'] as String?) ?? '',
        (json['startPath'] as String?) ?? '',
      );

  final String id;
  final String label;
  final String startPath;
}
