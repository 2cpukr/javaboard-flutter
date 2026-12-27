/// 서버 JSON에서 앱이 쓰는 값만 꺼낸 모델.
library;

import 'api_client.dart';

/// 아직 쓸 수 없는 까닭과 언제부터 쓸 수 있는지(서버의 작성 제한).
class WriteWait {
  WriteWait(this.reason, this.then, Duration left)
      : until = DateTime.now().add(left);

  /// 쓸 수 있으면(서버가 값을 주지 않으면) null.
  static WriteWait? from(Object? json) => json is! Map
      ? null
      : WriteWait('${json['reason']}', '${json['then']}',
          Duration(milliseconds: (json['millis'] as num).toInt()));

  /// 남은 시간이 이보다 짧으면 초를 셉니다.
  static const counted = Duration(minutes: 1);

  /// "10분에 1개까지 쓸 수 있습니다."
  final String reason;

  /// "16:45부터 다시 쓸 수 있습니다."
  final String then;
  final DateTime until;

  Duration get left {
    final left = until.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get over => left == Duration.zero;

  /// [then]. 1분이 안 남았으면 "42초 뒤에 다시 쓸 수 있습니다."
  String get thenNow => left > counted
      ? then
      : then.replaceFirst(RegExp(r'^.*?(부터|뒤에) '),
          '${(left.inMilliseconds / 1000).ceil()}초 뒤에 ');
}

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

/// 게시판의 글마다 본문 위나 아래에, 글을 쓰는 화면에서는 맨 위에 보이는 안내문(관리자가 씀).
class PostNotice {
  const PostNotice(this.parts, {this.top = false, this.bottom = false});

  static PostNotice? from(Object? json) => json is Map<String, dynamic>
      ? PostNotice(TextPart.listFrom(json['parts']),
          top: json['top'] == true, bottom: json['bottom'] == true)
      : null;

  final List<TextPart> parts;
  final bool top;
  final bool bottom;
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

/// 게시판 정보와 내 권한(GET /api/v1/boards/{code}).
class BoardInfo {
  const BoardInfo({
    this.name = '',
    this.canWrite = false,
    this.canReply = false,
    this.canComment = false,
    this.secretChoice = false,
    this.secretComments = false,
    this.reports = false,
    this.skin = '',
    this.fields = const [],
    this.canWriteLine = false,
    this.commentPhotos = false,
    this.commentVideos = false,
    this.writeTemplate = '',
    this.notice,
    this.polls = false,
    this.giveaways = false,
    this.editor = false,
    this.categories = const [],
    this.photoFilter = false,
    this.openState,
    this.canAsk = false,
  });

  factory BoardInfo.from(Map<String, dynamic> json) {
    final board = (json['board'] as Map?) ?? const {};
    final permissions = (json['permissions'] as Map?) ?? const {};
    final postForm = json['postForm'] == true;
    return BoardInfo(
      name: (board['name'] as String?) ?? '',
      canWrite: postForm && permissions['write'] == true,
      canReply: postForm && permissions['reply'] == true,
      canComment: permissions['comment'] == true,
      secretChoice: board['secretMode'] == 'OPTIONAL',
      secretComments:
          board['secretMode'] == 'OPTIONAL' && board['listScope'] == 'ALL',
      reports: board['reports'] == true,
      skin: (json['skin'] as String?) ?? '',
      fields:
          ((json['fields'] as List?) ?? const []).cast<Map<String, dynamic>>(),
      canWriteLine: json['skin'] == 'oneline' && permissions['write'] == true,
      commentPhotos: board['commentPhotos'] == true,
      commentVideos: board['commentVideos'] == true,
      writeTemplate: (json['writeTemplate'] as String?) ?? '',
      notice: PostNotice.from(json['postNotice']),
      polls: board['polls'] == true,
      giveaways: board['giveaways'] == true,
      editor: json['editor'] == true,
      categories: [
        for (final each in (json['categories'] as List?) ?? const [])
          (id: (each['id'] as num).toInt(), name: '${each['name']}'),
      ],
      photoFilter: json['photoFilter'] == true,
      openState: json['openState'] == null
          ? null
          : (
              key: '${json['openState']['key']}',
              label: '${json['openState']['label']}'
            ),
      canAsk: json['skin'] == 'guest_inquiry' && permissions['write'] == true,
    );
  }

  /// 게시판 이름. 불러오지 못했으면 빈 문자열.
  final String name;

  /// 내 글에 투표, 나눔·사다리를 만들 수 있는 게시판.
  final bool polls;
  final bool giveaways;

  /// 상담 문의 게시판에 문의할 수 있는지(글쓰기 화면 대신 문의 폼으로 씀). 비회원에게 열린 게시판이면 로그인 전에도 참.
  final bool canAsk;

  /// 글의 분류(글 목록 위의 단추). 안 쓰는 게시판은 빈 목록.
  final List<({int id, String name})> categories;

  /// 글 목록 위에 "사진 글만" 아이콘을 두는 게시판.
  final bool photoFilter;

  /// 글 목록 위에 "<label>만" 아이콘을 두는 상태(중고장터의 판매중). 없으면 null.
  final ({String key, String label})? openState;

  /// 글에서 이름을 눌러 쓰는 쪽지에 글 제목을 넣는 게시판(웹과 같음).
  bool get messagesNamePost => skin == 'market';

  /// 닉네임 아이콘 옆에 닉네임도 보이는 게시판(웹과 같음). 아이콘은 따라 만들 수 있지만 닉네임은
  /// 겹치지 않으므로, 거래하는 상대를 닉네임으로 확인합니다(사용자 결정 2026-12-27).
  bool get namesBesideIcons => skin == 'market';

  /// 그 분류의 이름. 없으면 null.
  String? categoryName(int? id) =>
      categories.where((each) => each.id == id).firstOrNull?.name;

  /// 웹편집기로 쓰는 게시판(앱에서도 편집기를 열 수 있음).
  final bool editor;

  /// 글쓰기 버튼을 보일지(권한이 있고 앱에서 쓸 수 있는 게시판).
  final bool canWrite;
  final bool canReply;
  final bool canComment;

  /// 글쓴이가 비밀글을 고를 수 있는 게시판.
  final bool secretChoice;

  /// 댓글 쓴 사람이 비밀 댓글을 고를 수 있는 게시판.
  final bool secretComments;

  /// 신고를 쓰는 게시판.
  final bool reports;

  /// 게시판 스킨(basic, gallery, qna, market, jobs, oneline 등). 모르면 빈 문자열.
  final String skin;

  /// 글쓰기 때 스킨이 받는 칸(name, label, kind, required, choices …). 글쓰기 요청의 extras에 넣습니다.
  final List<Map<String, dynamic>> fields;

  /// 한줄 게시판에 쓸 수 있는지(글 화면 없이 목록에서 한 줄씩 씀).
  final bool canWriteLine;

  /// 새 댓글에 사진 한 장을 넣을 수 있는 게시판.
  final bool commentPhotos;

  /// 새 댓글에 동영상 링크 하나를 넣을 수 있는 게시판.
  final bool commentVideos;

  /// 새 글의 내용 칸에 미리 채우는 글쓰기 양식. 없으면 빈 문자열.
  final String writeTemplate;

  /// 글을 쓰는 화면 맨 위에 보일 안내문. 없으면 null.
  final PostNotice? notice;

  /// 목록을 사진 카드로 보이는 갤러리 게시판.
  bool get gallery => skin == 'gallery';

  /// 글 화면이 없는 한줄 게시판.
  bool get oneLine => skin == 'oneline';

  /// 게시판 정보를 불러옵니다. 실패하면 아무 권한 없는 값(버튼을 숨김).
  static Future<BoardInfo> load(ApiClient api, String code) async {
    try {
      return BoardInfo.from(
          await api.get('/api/v1/boards/$code') as Map<String, dynamic>);
    } catch (_) {
      return const BoardInfo();
    }
  }
}

class ArticleRow {
  ArticleRow({
    required this.id,
    required this.title,
    required this.author,
    required this.date,
    required this.comments,
    required this.depth,
    required this.notice,
    this.boardCode,
    this.mine = false,
    this.badge,
    this.picture,
    this.views = 0,
    this.recommends = 0,
    this.secret = false,
    this.categoryId,
  });

  factory ArticleRow.from(Map<String, dynamic> json,
          {bool notice = false,
          String? boardCode,
          Object? badges,
          Object? pictures}) =>
      ArticleRow(
        id: (json['id'] as num).toInt(),
        title: (json['title'] as String?) ?? '',
        author: Author.from(json),
        date: (json['date'] as String?) ?? '',
        comments: (json['comments'] as num?)?.toInt() ?? 0,
        depth: (json['depth'] as num?)?.toInt() ?? 0,
        notice: notice,
        boardCode: boardCode,
        mine: json['mine'] == true,
        views: (json['views'] as num?)?.toInt() ?? 0,
        recommends: (json['recommends'] as num?)?.toInt() ?? 0,
        secret: json['secret'] == true,
        categoryId: (json['categoryId'] as num?)?.toInt(),
        badge: badges is Map
            ? badges['${json['id']}'] as Map<String, dynamic>?
            : null,
        picture: pictures is Map ? pictures['${json['id']}'] as String? : null,
      );

  final int id;

  /// 이 앱에서 글을 고치면 바뀝니다(`just_edited.dart`). [secret]도 같습니다.
  String title;
  final Author author;
  final String date;

  /// 글의 분류([BoardInfo.categories]의 번호).
  final int? categoryId;
  final int comments;
  final int depth;
  final bool notice;

  /// 다른 게시판의 글(전체·그룹 공지)이면 그 게시판 코드.
  final String? boardCode;

  /// 내가 쓴 글(한줄 게시판에서 고치고 지울 수 있음).
  final bool mine;

  /// 스킨이 붙인 표시(text, done): 채택, 거래 상태, 마감.
  final Map<String, dynamic>? badge;

  /// 갤러리 게시판: 글의 첫 사진 주소. 사진이 없거나 볼 수 없으면 null.
  final String? picture;

  /// 조회수, 추천수(0이면 목록에 보이지 않음), 비밀글.
  final int views;
  final int recommends;
  bool secret;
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
    this.mine = false,
    this.canReply = false,
    this.secret = false,
    this.edited = false,
    this.byWriter = false,
    this.imageId,
    this.video,
  });

  factory Comment.from(Map<String, dynamic> json) => Comment(
        id: (json['id'] as num).toInt(),
        reply: json['reply'] == true,
        deleted: json['deleted'] == true,
        hidden: json['hidden'] == true,
        author: Author.from(json),
        writtenAt: (json['writtenAt'] as String?) ?? '',
        content: (json['content'] as String?) ?? '',
        mine: json['mine'] == true,
        canReply: json['canReply'] == true,
        secret: json['secret'] == true,
        edited: json['edited'] == true,
        byWriter: json['byWriter'] == true,
        imageId: (json['imageId'] as num?)?.toInt(),
        video: json['video'] is Map
            ? CommentVideo.from(json['video'] as Map<String, dynamic>)
            : null,
      );

  final int id;
  final bool reply;
  final bool deleted;
  final bool hidden;
  final Author author;
  final String writtenAt;
  final String content;

  /// 내가 쓴 댓글(수정·삭제 메뉴).
  final bool mine;

  /// 답글을 달 수 있는 댓글(서버가 정함: 권한, 답글 수 한도).
  final bool canReply;
  final bool secret;
  final bool edited;

  /// 이 글을 쓴 사람의 댓글(이름 뒤에 흐린 점). 값을 안 주는 예전 서버면 false.
  final bool byWriter;

  /// 댓글 사진(글의 댓글 사진 주소로 받음). 없으면 null.
  final int? imageId;

  /// 댓글의 동영상 링크. 없으면 null.
  final CommentVideo? video;
}

/// 댓글에 넣은 유튜브(쇼츠)·틱톡·인스타그램 릴스 동영상.
class CommentVideo {
  const CommentVideo({
    required this.url,
    required this.embedUrl,
    required this.linkText,
    this.vertical = false,
  });

  factory CommentVideo.from(Map<String, dynamic> json) => CommentVideo(
        url: (json['url'] as String?) ?? '',
        embedUrl: (json['embedUrl'] as String?) ?? '',
        linkText: (json['linkText'] as String?) ?? '원래 주소에서 보기',
        vertical: json['vertical'] == true,
      );

  /// 그 사이트의 동영상 주소(아래 링크).
  final String url;

  /// 댓글 안에서 재생하는 그 사이트의 플레이어 주소.
  final String embedUrl;

  /// "유튜브에서 보기" 같은 링크 글자.
  final String linkText;

  /// 세로 동영상(쇼츠·틱톡·릴스).
  final bool vertical;
}

/// 댓글 한 페이지: 답글 아닌 댓글 N개와 그 답글.
class CommentPage {
  const CommentPage(this.items, this.count, this.current, this.total,
      {this.membersOnly = false});

  factory CommentPage.from(Map<String, dynamic> json) {
    final pages = (json['pages'] as Map?) ?? const {};
    return CommentPage(
      ((json['items'] as List?) ?? const [])
          .map((c) => Comment.from(c as Map<String, dynamic>))
          .toList(),
      (json['count'] as num?)?.toInt() ?? 0,
      (pages['current'] as num?)?.toInt() ?? 1,
      (pages['total'] as num?)?.toInt() ?? 1,
      membersOnly: json['membersOnly'] == true,
    );
  }

  final List<Comment> items;
  final int count;
  final int current;
  final int total;

  /// 댓글이 있지만 회원에게만 보이는 글(수만 알려 줌).
  final bool membersOnly;

  bool get hasMore => current < total;
}

/// 첨부 파일 하나(주소는 /api/v1/..., 토큰으로 받음).
class Attachment {
  const Attachment({
    required this.id,
    required this.name,
    required this.size,
    this.imageUrl,
    this.downloadUrl,
    this.originalUrl,
  });

  factory Attachment.from(Map<String, dynamic> json) => Attachment(
        id: (json['id'] as num).toInt(),
        name: (json['name'] as String?) ?? '',
        size: (json['size'] as String?) ?? '',
        imageUrl: json['imageUrl'] as String?,
        downloadUrl: json['downloadUrl'] as String?,
        originalUrl: json['originalUrl'] as String?,
      );

  static List<Attachment> listFrom(Object? json) => json is List
      ? json.map((e) => Attachment.from(e as Map<String, dynamic>)).toList()
      : const [];

  final int id;
  final String name;
  final String size;
  final String? imageUrl;
  final String? downloadUrl;

  /// 줄이지 않은 사진. 게시판이 원본을 보여 주고 받을 권한이 있을 때만.
  final String? originalUrl;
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
    this.signature = const [],
    required this.comments,
    this.votes,
    this.html,
    this.mine = false,
    this.canReply = false,
    this.canComment = false,
    this.commentWait,
    this.secret = false,
    this.edited = false,
    this.files = const [],
    this.images = const [],
    this.imagesBelow = false,
    this.canDownload = false,
    this.scrapped,
    this.poll,
    this.giveaway,
    this.skin = const {},
    this.extras = const [],
    this.manage = false,
    this.notice,
  });

  factory ArticleDetail.from(Map<String, dynamic> json) {
    final article = json['article'] as Map<String, dynamic>;
    final html = article['contentHtml'] as String?;
    final permissions = (json['permissions'] as Map?) ?? const {};
    final attachments = (json['attachments'] as Map?) ?? const {};
    return ArticleDetail(
      id: (article['id'] as num).toInt(),
      title: (article['title'] as String?) ?? '',
      body: html != null
          ? htmlToText(html)
          : (article['content'] as String?) ?? '',
      html: html,
      author: Author.from(article),
      writtenAt: (article['writtenAt'] as String?) ?? '',
      views: (article['views'] as num?)?.toInt() ?? 0,
      signature: article['authorSignature'] == null
          ? const []
          : TextPart.listFrom(article['authorSignature']),
      authorBio: article['authorBio'] == null
          ? null
          : TextPart.listFrom(article['authorBio']),
      comments: json['comments'] == null
          ? const CommentPage([], 0, 1, 1)
          : CommentPage.from(json['comments'] as Map<String, dynamic>),
      votes: json['votes'] == null
          ? null
          : ArticleVotes.from(json['votes'] as Map<String, dynamic>),
      mine: article['mine'] == true,
      canReply: article['canReply'] == true,
      canComment: permissions['comment'] == true,
      commentWait: WriteWait.from(json['commentWait']),
      secret: article['secret'] == true,
      edited: article['editedAt'] != null,
      files: Attachment.listFrom(attachments['files']),
      images: Attachment.listFrom(attachments['images']),
      imagesBelow: attachments['imagePosition'] == 'BOTTOM',
      canDownload: attachments['canDownload'] == true,
      scrapped: json['scrapped'] as bool?,
      poll: json['poll'] as Map<String, dynamic>?,
      giveaway: json['giveaway'] as Map<String, dynamic>?,
      skin: (json['skin'] as Map<String, dynamic>?) ?? const {},
      extras: (((json['article'] as Map?)?['extras'] as List?) ?? const [])
          .cast<Map<String, dynamic>>(),
      manage: (json['permissions'] as Map?)?['manage'] == true,
      notice: PostNotice.from(json['postNotice']),
    );
  }

  final int id;
  final String title;

  /// 본문 글자(일반 글의 본문, 편집기 글은 서식을 뺀 글자: 수정 화면에서 씀).
  final String body;

  /// 편집기로 쓴 글의 본문(서식·사진 포함). 일반 글이면 null.
  final String? html;
  final Author author;
  final String writtenAt;
  final int views;

  /// 글 아래 공개 프로필. 비공개·빈 프로필·프로필 기능이 꺼져 있으면 null(숨김).
  final List<TextPart>? authorBio;

  /// 글 아래에 보이는 글쓴이 서명(없으면 빈 목록).
  final List<TextPart> signature;
  final CommentPage comments;

  /// 추천·비추천 버튼. 게시판이 추천을 쓰지 않으면 null.
  final ArticleVotes? votes;

  /// 내가 쓴 글(수정·삭제 메뉴).
  final bool mine;
  final bool canReply;
  final bool canComment;

  /// 아직 댓글을 쓸 수 없으면 까닭과 언제부터인지.
  final WriteWait? commentWait;
  final bool secret;
  final bool edited;

  /// 첨부 파일(사진 아닌 것)과 첨부 사진.
  final List<Attachment> files;
  final List<Attachment> images;

  /// 첨부 사진을 본문 아래에 둘지(게시판 설정, 아니면 위).
  final bool imagesBelow;
  final bool canDownload;

  /// 내가 스크랩했는지(스크랩할 수 없으면 null: 버튼을 숨김).
  final bool? scrapped;

  /// 투표·나눔(서버 JSON 그대로, 없으면 null).
  final Map<String, dynamic>? poll;
  final Map<String, dynamic>? giveaway;

  /// 스킨이 글에 두는 상태(question, trade, job). 없으면 빈 값.
  final Map<String, dynamic> skin;

  /// 스킨 칸의 값(label, value): 가격, 마감일 등.
  final List<Map<String, dynamic>> extras;

  /// 내가 이 게시판을 관리할 수 있는지.
  final bool manage;

  /// 게시판 안내문. 없으면 null.
  final PostNotice? notice;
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
    required this.thirdTimes,
    required this.dailyPlays,
    required this.pointsOn,
    required this.left,
  });

  factory SnailRules.from(Map<String, dynamic> json) => SnailRules(
        snails: json['snails'] as int,
        minBet: json['minBet'] as int,
        maxBet: json['maxBet'] as int,
        firstTimes: json['firstTimes'] as num,
        secondTimes: json['secondTimes'] as num,
        thirdTimes: json['thirdTimes'] as num,
        dailyPlays: json['dailyPlays'] as int,
        pointsOn: json['pointsOn'] as bool,
        left: json['left'] as int?,
      );

  final int snails;
  final int minBet;
  final int maxBet;

  /// 등수마다 건 포인트의 몇 배를 받는지(2.5처럼 소수일 수 있음, 0이면 없음).
  final num firstTimes;
  final num secondTimes;
  final num thirdTimes;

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
        thirdTimes: thirdTimes,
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

/// 알림 한 줄(GET /api/v1/notifications).
class AppNotification {
  const AppNotification({
    required this.id,
    this.type = '',
    required this.label,
    required this.actor,
    required this.sentence,
    required this.post,
    required this.summary,
    required this.read,
    required this.createdAt,
  });

  factory AppNotification.from(Map<String, dynamic> json) => AppNotification(
        id: (json['id'] as num).toInt(),
        type: (json['type'] as String?) ?? '',
        label: (json['label'] as String?) ?? '',
        actor: (json['actor'] as String?) ?? '',
        sentence: (json['sentence'] as String?) ?? '',
        post: (json['post'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        read: json['read'] == true,
        createdAt: (json['createdAt'] as String?) ?? '',
      );

  final int id;

  /// 알림 종류(COMMENT, MESSAGE 등)와 그 이름(댓글, 쪽지 등).
  final String type;
  final String label;

  /// 누가(닉네임) 무엇을 했는지(sentence), 어느 글에(post) 또는 어떤 내용인지(summary).
  final String actor;
  final String sentence;
  final String post;
  final String summary;
  final bool read;
  final String createdAt;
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
