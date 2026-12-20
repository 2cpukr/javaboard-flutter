/// 서버 JSON에서 앱이 쓰는 값만 꺼낸 모델.
library;

/// 글쓴이: 닉네임, 공개 ID(authorKey), 닉네임 아이콘 주소, 프로필 보기 가능 여부.
class Author {
  const Author({
    required this.name,
    this.key,
    this.icon,
    this.profile = false,
  });

  factory Author.from(Map<String, dynamic> json) => Author(
        name: (json['author'] as String?) ?? '',
        key: json['authorKey'] as String?,
        icon: json['authorIcon'] as String?,
        profile: json['authorProfile'] == true,
      );

  final String name;
  final String? key;
  final String? icon;

  /// 닉네임을 누르면 프로필을 볼 수 있는지(웹과 같은 기준, 서버가 정함).
  final bool profile;
}

/// 주소는 링크로 보이는 글 조각(프로필 글).
class TextPart {
  const TextPart(this.text, this.href);

  factory TextPart.from(Map<String, dynamic> json) =>
      TextPart((json['text'] as String?) ?? '', json['href'] as String?);

  final String text;
  final String? href;

  static List<TextPart> listFrom(Object? json) => json is List
      ? json.map((e) => TextPart.from(e as Map<String, dynamic>)).toList()
      : const [];
}

class BoardItem {
  const BoardItem(this.code, this.name);

  final String code;
  final String name;
}

class BoardGroup {
  const BoardGroup(this.name, this.boards);

  factory BoardGroup.from(Map<String, dynamic> json) => BoardGroup(
        (json['groupName'] as String?) ?? '',
        ((json['boards'] as List?) ?? const [])
            .map((b) => BoardItem(b['code'] as String, b['name'] as String))
            .toList(),
      );

  final String name;
  final List<BoardItem> boards;
}

class ArticleRow {
  const ArticleRow({
    required this.id,
    required this.title,
    required this.author,
    required this.date,
    required this.comments,
    required this.depth,
    required this.notice,
  });

  factory ArticleRow.from(Map<String, dynamic> json, {bool notice = false}) =>
      ArticleRow(
        id: (json['id'] as num).toInt(),
        title: (json['title'] as String?) ?? '',
        author: Author.from(json),
        date: (json['date'] as String?) ?? '',
        comments: (json['comments'] as num?)?.toInt() ?? 0,
        depth: (json['depth'] as num?)?.toInt() ?? 0,
        notice: notice,
      );

  final int id;
  final String title;
  final Author author;
  final String date;
  final int comments;
  final int depth;
  final bool notice;
}

class Comment {
  const Comment({
    required this.id,
    required this.reply,
    required this.deleted,
    required this.hidden,
    required this.author,
    required this.writtenAt,
    required this.content,
  });

  factory Comment.from(Map<String, dynamic> json) => Comment(
        id: (json['id'] as num).toInt(),
        reply: json['reply'] == true,
        deleted: json['deleted'] == true,
        hidden: json['hidden'] == true,
        author: Author.from(json),
        writtenAt: (json['writtenAt'] as String?) ?? '',
        content: (json['content'] as String?) ?? '',
      );

  final int id;
  final bool reply;
  final bool deleted;
  final bool hidden;
  final Author author;
  final String writtenAt;
  final String content;
}

/// 댓글 한 페이지: 답글 아닌 댓글 N개와 그 답글.
class CommentPage {
  const CommentPage(this.items, this.count, this.current, this.total);

  factory CommentPage.from(Map<String, dynamic> json) {
    final pages = (json['pages'] as Map?) ?? const {};
    return CommentPage(
      ((json['items'] as List?) ?? const [])
          .map((c) => Comment.from(c as Map<String, dynamic>))
          .toList(),
      (json['count'] as num?)?.toInt() ?? 0,
      (pages['current'] as num?)?.toInt() ?? 1,
      (pages['total'] as num?)?.toInt() ?? 1,
    );
  }

  final List<Comment> items;
  final int count;
  final int current;
  final int total;

  bool get hasMore => current < total;
}

class ArticleDetail {
  const ArticleDetail({
    required this.id,
    required this.title,
    required this.body,
    required this.author,
    required this.writtenAt,
    required this.views,
    required this.authorBio,
    required this.comments,
    this.votes,
  });

  factory ArticleDetail.from(Map<String, dynamic> json) {
    final article = json['article'] as Map<String, dynamic>;
    final html = article['contentHtml'] as String?;
    return ArticleDetail(
      id: (article['id'] as num).toInt(),
      title: (article['title'] as String?) ?? '',
      body: html != null
          ? htmlToText(html)
          : (article['content'] as String?) ?? '',
      author: Author.from(article),
      writtenAt: (article['writtenAt'] as String?) ?? '',
      views: (article['views'] as num?)?.toInt() ?? 0,
      authorBio: article['authorBio'] == null
          ? null
          : TextPart.listFrom(article['authorBio']),
      comments: json['comments'] == null
          ? const CommentPage([], 0, 1, 1)
          : CommentPage.from(json['comments'] as Map<String, dynamic>),
      votes: json['votes'] == null
          ? null
          : ArticleVotes.from(json['votes'] as Map<String, dynamic>),
    );
  }

  final int id;
  final String title;

  /// 본문 글자(편집기 글은 지금은 글자만 보여 줌).
  final String body;
  final Author author;
  final String writtenAt;
  final int views;

  /// 글 아래 공개 프로필. 비공개·빈 프로필·프로필 기능이 꺼져 있으면 null(숨김).
  final List<TextPart>? authorBio;
  final CommentPage comments;

  /// 추천·비추천 버튼. 게시판이 추천을 쓰지 않으면 null.
  final ArticleVotes? votes;
}

/// 글의 추천·비추천 버튼 상태(서버 ArticleVotes, 글 보기와 POST .../vote 응답의 state).
class ArticleVotes {
  const ArticleVotes({
    required this.recommend,
    required this.disrecommend,
    required this.recommends,
    required this.disrecommends,
    required this.mine,
    required this.canVote,
  });

  factory ArticleVotes.from(Map<String, dynamic> json) => ArticleVotes(
        recommend: json['recommend'] == true,
        disrecommend: json['disrecommend'] == true,
        recommends: (json['recommends'] as num?)?.toInt() ?? 0,
        disrecommends: (json['disrecommends'] as num?)?.toInt() ?? 0,
        mine: json['mine'] as String?,
        canVote: json['canVote'] == true,
      );

  /// 게시판이 쓰는 버튼: 추천, 비추천.
  final bool recommend;
  final bool disrecommend;
  final int recommends;
  final int disrecommends;

  /// 내가 누른 것: 'UP', 'DOWN', 없으면 null.
  final String? mine;

  /// 누를 수 있는지(로그인한 회원이고 내 글이 아님).
  final bool canVote;
}

/// 편집기(RICH) 글의 HTML을 글자만 남깁니다. 서식 보기는 다음 단계에서.
String htmlToText(String html) {
  final withBreaks = html
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(
          RegExp(r'</(p|div|h[1-6]|li|blockquote|pre)>', caseSensitive: false),
          '\n');
  final text = withBreaks
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

/// 내 프로필 글(GET·PUT /api/v1/me/bio).
class MyBio {
  const MyBio(this.content, this.open, this.maxLength);

  factory MyBio.from(Map<String, dynamic> json) => MyBio(
        (json['content'] as String?) ?? '',
        json['open'] == true,
        (json['maxLength'] as num?)?.toInt() ?? 200,
      );

  final String content;
  final bool open;
  final int maxLength;
}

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

  final String id;
  final String title;
  final bool agreed;
  final String? agreedAt;
  final List<MarketingChannel> channels;

  bool get marketing => id == 'marketing';
}

/// 가입 화면이 묻는 것(GET /api/v1/auth/register): 약관, 마케팅 받을 방법, 개인정보처리방침 주소.
class SignupForm {
  const SignupForm(
      {required this.consents,
      required this.channels,
      required this.privacyUrl});

  factory SignupForm.from(Map<String, dynamic> json) => SignupForm(
        consents: ((json['consents'] as List?) ?? const [])
            .map((c) => SignupConsent.from(c as Map<String, dynamic>))
            .toList(),
        channels: ((json['channels'] as List?) ?? const [])
            .map((c) => MarketingChannel.from(c as Map<String, dynamic>))
            .toList(),
        privacyUrl: (json['privacyUrl'] as String?) ?? '/policies/privacy',
      );

  final List<SignupConsent> consents;
  final List<MarketingChannel> channels;
  final String privacyUrl;
}

/// 미니 게임 목록(GET /api/v1/games)의 한 줄.
class MiniGameInfo {
  MiniGameInfo({required this.key, required this.name, required this.summary});

  factory MiniGameInfo.from(Map<String, dynamic> json) => MiniGameInfo(
        key: json['key'] as String,
        name: json['name'] as String,
        summary: (json['summary'] as String?) ?? '',
      );

  final String key;
  final String name;
  final String summary;
}

/// 달팽이 경주 규칙과 오늘 남은 판(GET /api/v1/games/snail). 로그인 안 했으면 [left]는 null.
class SnailRules {
  SnailRules({
    required this.snails,
    required this.minBet,
    required this.maxBet,
    required this.firstTimes,
    required this.secondTimes,
    required this.thirdPoints,
    required this.dailyPlays,
    required this.pointsOn,
    required this.left,
  });

  factory SnailRules.from(Map<String, dynamic> json) => SnailRules(
        snails: json['snails'] as int,
        minBet: json['minBet'] as int,
        maxBet: json['maxBet'] as int,
        firstTimes: json['firstTimes'] as int,
        secondTimes: json['secondTimes'] as int,
        thirdPoints: json['thirdPoints'] as int,
        dailyPlays: json['dailyPlays'] as int,
        pointsOn: json['pointsOn'] as bool,
        left: json['left'] as int?,
      );

  final int snails;
  final int minBet;
  final int maxBet;
  final int firstTimes;
  final int secondTimes;
  final int thirdPoints;
  final int dailyPlays;
  final bool pointsOn;
  final int? left;

  bool get canPlay => pointsOn && left != null && left! > 0;

  SnailRules withLeft(int left) => SnailRules(
        snails: snails,
        minBet: minBet,
        maxBet: maxBet,
        firstTimes: firstTimes,
        secondTimes: secondTimes,
        thirdPoints: thirdPoints,
        dailyPlays: dailyPlays,
        pointsOn: pointsOn,
        left: left,
      );
}

/// 한 판의 결과(POST /api/v1/games/snail): 서버가 정한 순위(1등부터)와 받은 포인트.
class SnailRace {
  SnailRace({
    required this.pick,
    required this.bet,
    required this.order,
    required this.place,
    required this.payout,
    required this.balance,
    required this.left,
  });

  factory SnailRace.from(Map<String, dynamic> json) => SnailRace(
        pick: json['pick'] as int,
        bet: json['bet'] as int,
        order: (json['order'] as List).cast<int>(),
        place: json['place'] as int,
        payout: json['payout'] as int,
        balance: json['balance'] as int,
        left: json['left'] as int,
      );

  final int pick;
  final int bet;
  final List<int> order;
  final int place;
  final int payout;
  final int balance;
  final int left;

  int get net => payout - bet;
}
