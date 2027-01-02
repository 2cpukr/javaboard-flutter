/// 글쓴이: 닉네임, 공개 ID(authorKey), 닉네임 아이콘 주소, 프로필 보기 가능 여부.
/// 회원이 아니라 사이트가 쓴 댓글(댓글 봇)이면 [rules]가 있습니다.
class Author {
  const Author({
    required this.name,
    this.key,
    this.icon,
    this.profile = false,
    this.rules = const [],
  });

  factory Author.from(Map<String, dynamic> json) => Author(
        name: (json['author'] as String?) ?? '',
        key: json['authorKey'] as String?,
        icon: json['authorIcon'] as String?,
        profile: json['authorProfile'] == true,
        rules: ((json['siteRules'] as List?) ?? const []).cast<String>(),
      );

  final String name;
  final String? key;
  final String? icon;

  /// 닉네임을 누르면 프로필을 볼 수 있는지(웹과 같은 기준, 서버가 정함).
  final bool profile;

  /// 댓글 봇이 어떻게 움직이는지 한 문장씩. 이름을 누르면 회원 메뉴 대신 보입니다. 회원이면 비어 있습니다.
  final List<String> rules;

  bool get bySite => rules.isNotEmpty;
}

/// 내 프로필 글(GET·PUT /api/v1/me/bio).
class MyBio {
  const MyBio(this.content, this.open, this.maxLength, {this.rich = false});

  factory MyBio.from(Map<String, dynamic> json) => MyBio(
        (json['content'] as String?) ?? '',
        json['open'] == true,
        (json['maxLength'] as num?)?.toInt() ?? 200,
        rich: json['rich'] == true,
      );

  final String content;
  final bool open;
  final int maxLength;

  /// 웹편집기로 쓴 글. [content]는 꾸밈을 뺀 글자이고, 다른 글자로 저장하면 꾸밈이 없어집니다.
  final bool rich;
}

/// 마케팅 정보를 받을 방법 하나(이메일·SMS·알림·쪽지 중 관리자가 쓰는 것).
class MarketingChannel {
  const MarketingChannel(
      {required this.id, required this.label, this.chosen = false});

  factory MarketingChannel.from(Map<String, dynamic> json) => MarketingChannel(
        id: json['id'] as String,
        label: (json['label'] as String?) ?? '',
        chosen: json['chosen'] == true,
      );

  final String id;
  final String label;
  final bool chosen;
}

/// 내 정보의 선택 동의 하나(GET /api/v1/me/profile의 consents).
class MyConsent {
  const MyConsent({
    required this.id,
    required this.title,
    required this.agreed,
    this.agreedAt,
    this.channels = const [],
  });

  factory MyConsent.from(Map<String, dynamic> json) {
    final document = json['document'] as Map<String, dynamic>;
    return MyConsent(
      id: document['id'] as String,
      title: (document['title'] as String?) ?? '',
      agreed: json['agreed'] == true,
      agreedAt: json['agreedAt'] as String?,
      channels: ((json['channels'] as List?) ?? const [])
          .map((c) => MarketingChannel.from(c as Map<String, dynamic>))
          .toList(),
    );
  }

  /// 서버 답의 consents(내 정보를 읽거나 선택 동의를 저장했을 때).
  static List<MyConsent> listFrom(Map<String, dynamic> json) =>
      ((json['consents'] as List?) ?? const [])
          .map((c) => MyConsent.from(c as Map<String, dynamic>))
          .toList();

  final String id;
  final String title;
  final bool agreed;
  final String? agreedAt;
  final List<MarketingChannel> channels;

  bool get marketing => id == 'marketing';
}
