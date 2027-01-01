import 'dart:ui' show Size;

import '../member/member_models.dart';
import '../photo/auth_image.dart' show photoSize;
import '../widgets/linked_text.dart';
import 'board_models.dart';
import 'link_summary.dart';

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
    this.secret = false,
    this.confirmedAd = false,
    this.paid = false,
    this.categoryId,
  });

  factory ArticleRow.from(Map<String, dynamic> json,
          {bool notice = false,
          bool paid = false,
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
        secret: json['secret'] == true,
        confirmedAd: json['confirmedAd'] == true,
        paid: paid,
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
  final int depth;
  final bool notice;

  /// 이 앱에서 글을 열면 그때의 수로 바뀝니다.
  int comments;

  /// 다른 게시판의 글(전체·그룹 공지)이면 그 게시판 코드.
  final String? boardCode;

  /// 내가 쓴 글(한줄 게시판에서 고치고 지울 수 있음).
  final bool mine;

  /// 스킨이 붙인 표시(text, done): 채택, 거래 상태, 마감.
  final Map<String, dynamic>? badge;

  /// 갤러리 게시판: 글의 첫 사진 주소. 사진이 없거나 볼 수 없으면 null.
  final String? picture;

  /// 비밀글.
  bool secret;

  /// 관리자가 광고로 확인해 비밀글로 둔 글: 자물쇠 대신 "광고", 제목에 취소선.
  final bool confirmedAd;

  /// 글쓴이가 값을 내고 목록 맨 위에 보이는 줄: 제목 앞에 흐린 "광고" 상자. 제자리의 같은 글에는 없습니다.
  final bool paid;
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
    this.reportedAd = false,
    this.secret = false,
    this.edited = false,
    this.byWriter = false,
    this.imageId,
    this.video,
    this.heldAd,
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
        reportedAd: json['reportedAd'] == true,
        secret: json['secret'] == true,
        edited: json['edited'] == true,
        byWriter: json['byWriter'] == true,
        imageId: (json['imageId'] as num?)?.toInt(),
        video: json['video'] is Map
            ? CommentVideo.from(json['video'] as Map<String, dynamic>)
            : null,
        heldAd: json['heldAd'] as String?,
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

  /// AI가 광고로 신고한 내 댓글: 수정과 삭제를 서버가 거절합니다.
  final bool reportedAd;
  final bool secret;
  final bool edited;

  /// 이 글을 쓴 사람의 댓글(이름 뒤에 흐린 점). 값을 안 주는 예전 서버면 false.
  final bool byWriter;

  /// 댓글 사진(글의 댓글 사진 주소로 받음). 없으면 null.
  final int? imageId;

  /// 댓글의 동영상 링크. 없으면 null.
  final CommentVideo? video;

  /// AI가 광고로 보고 비밀 댓글로 바꾼 내 댓글이면 그 상태([HeldAdBox]). 아니면 null.
  final String? heldAd;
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
    this.shownSize,
  });

  factory Attachment.from(Map<String, dynamic> json) => Attachment(
        id: (json['id'] as num).toInt(),
        name: (json['name'] as String?) ?? '',
        size: (json['size'] as String?) ?? '',
        imageUrl: json['imageUrl'] as String?,
        downloadUrl: json['downloadUrl'] as String?,
        originalUrl: json['originalUrl'] as String?,
        shownSize: photoSize(json['displayWidth'], json['displayHeight']),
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

  /// [imageUrl] 사진의 크기. 서버가 모르면 null.
  final Size? shownSize;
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
    this.confirmedAd = false,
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
    this.analyticsTitle,
    this.editRefusal,
    this.secretAsk,
    this.secretReaders,
    this.commentsClosed,
    this.canCloseComments = false,
    this.closeRefusal,
    this.links = const [],
    this.heldAd,
  });

  factory ArticleDetail.from(Map<String, dynamic> json) {
    final article = json['article'] as Map<String, dynamic>;
    final html = article['contentHtml'] as String?;
    final permissions = (json['permissions'] as Map?) ?? const {};
    final attachments = (json['attachments'] as Map?) ?? const {};
    final own = (json['own'] as Map?) ?? const {};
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
      confirmedAd: article['confirmedAd'] == true,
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
      analyticsTitle: json['analyticsTitle'] as String?,
      editRefusal: own['editRefusal'] as String?,
      secretAsk: own['secretAsk'] as String?,
      secretReaders: own['secretReaders'] as String?,
      commentsClosed: switch (article['commentsClosed']) {
        null => null,
        'AUTHOR' => '글쓴이가 댓글을 닫았습니다.',
        _ => '관리자가 댓글을 닫았습니다.',
      },
      canCloseComments: article['canCloseComments'] == true,
      closeRefusal: own['closeRefusal'] as String?,
      links: LinkSummary.listFrom(article['links']),
      heldAd: json['heldAd'] as String?,
    );
  }

  final int id;
  final String title;

  /// AI가 광고로 보고 닫은 내 글의 상태(CLOSED, OBJECTED, CONFIRMED). 아니면 null.
  final String? heldAd;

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

  /// 관리자가 광고로 확인해 비밀글로 둔 글.
  final bool confirmedAd;
  final bool edited;

  /// 첨부 파일(사진 아닌 것)과 첨부 사진.
  final List<Attachment> files;
  final List<Attachment> images;

  /// 첨부 사진을 본문 아래에 둘지(게시판 설정, 아니면 위).
  final bool imagesBelow;
  final bool canDownload;

  /// 내가 스크랩했는지(스크랩할 수 없으면 null: 버튼을 숨김).
  final bool? scrapped;

  /// 투표·추첨(서버 JSON 그대로, 없으면 null).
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

  /// 바깥 통계로 보낼 이름(글 제목이나 게시판 이름). 이 글을 보내면 안 되면(비밀글, 내 문의) null.
  final String? analyticsTitle;

  /// 내 글을 지금 수정할 수 없는 까닭(댓글이 달리면 수정을 막는 게시판). 수정할 수 있으면 null.
  final String? editRefusal;

  /// 수정할 수 없는 내 글을 비밀글로 바꾸거나 해제하기 전에 물을 말. 바꿀 수 없으면 null.
  final String? secretAsk;

  /// 고칠 때 비밀글로 하면 볼 사람(댓글 단 회원도 보는 게시판만, 아니면 null).
  final String? secretReaders;

  /// 댓글을 닫은 사람을 알리는 말(닫힌 동안 아무도 댓글과 답글을 쓰거나 고치지 못함). 열려 있으면 null.
  final String? commentsClosed;

  /// 댓글을 닫거나 다시 열 수 있는지.
  final bool canCloseComments;

  /// 내 글의 댓글을 아직 닫을 수 없는 까닭(다른 회원의 댓글이 모자람). 닫을 수 있으면 null.
  final String? closeRefusal;

  /// 글 속 링크가 무엇인지(사이트가 AI 요약을 켰을 때).
  final List<LinkSummary> links;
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
