import '../api/api_client.dart';
import '../widgets/linked_text.dart';
import 'article_models.dart';
import 'list_checks.dart';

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

/// 게시판의 글마다 본문 위나 아래에, 글을 쓰는 화면에서는 맨 위에 보이는 안내문(관리자가 씀).
class PostNotice {
  const PostNotice(this.parts,
      {this.top = false, this.bottom = false, this.html});

  static PostNotice? from(Object? json) => json is Map<String, dynamic>
      ? PostNotice(TextPart.listFrom(json['parts']),
          top: json['top'] == true,
          bottom: json['bottom'] == true,
          html: json['html'] as String?)
      : null;

  final List<TextPart> parts;
  final bool top;
  final bool bottom;

  /// 웹편집기로 쓴 안내문의 꾸민 모양. 텍스트로 썼거나 옛 서버면 null.
  final String? html;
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
    this.secretChoice = false,
    this.secretComments = false,
    this.secretCommentsShared = false,
    this.secretPostsShared = false,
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
    this.sellerFilter = false,
    this.listChoice,
    this.canAsk = false,
    this.signInToWrite = false,
    this.maxFiles,
    this.noSummarySites,
  });

  factory BoardInfo.from(Map<String, dynamic> json) {
    final board = (json['board'] as Map?) ?? const {};
    final permissions = (json['permissions'] as Map?) ?? const {};
    final postForm = json['postForm'] == true;
    return BoardInfo(
      name: (board['name'] as String?) ?? '',
      canWrite: postForm && permissions['write'] == true,
      canReply: postForm && permissions['reply'] == true,
      secretChoice: board['secretMode'] == 'OPTIONAL',
      secretComments:
          board['secretMode'] == 'OPTIONAL' && board['listScope'] == 'ALL',
      secretCommentsShared: board['secretCommentsShared'] == true,
      secretPostsShared: board['secretPostsShared'] == true,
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
      sellerFilter: json['sellerFilter'] == true,
      listChoice: json['listChoice'] == null
          ? null
          : ListChoice.from(json['listChoice'] as Map),
      maxFiles: (json['maxFiles'] as num?)?.toInt(),
      noSummarySites: (json['noSummarySites'] as List?)?.cast<String>(),
      canAsk: json['skin'] == 'guest_inquiry' && permissions['write'] == true,
      signInToWrite: json['signInToWrite'] == true,
    );
  }

  /// 글 하나에 붙일 수 있는 파일 수. 0이면 첨부를 쓰지 않는 게시판, 알려 주지 않는 옛 서버면 null.
  final int? maxFiles;

  /// 새 글의 링크에 AI 요약이 붙으면 요약하지 않는 사이트들, 붙지 않거나 옛 서버면 null.
  final List<String>? noSummarySites;

  /// 게시판 이름. 불러오지 못했으면 빈 문자열.
  final String name;

  /// 글을 쓸 때 투표를 넣을 수 있는 게시판. 그 아래는 내 글에 추첨을 만들 수 있는 게시판.
  final bool polls;
  final bool giveaways;

  /// 상담 문의 게시판에 문의할 수 있는지(글쓰기 화면 대신 문의 폼으로 씀). 비회원에게 열린 게시판이면 로그인 전에도 참.
  final bool canAsk;

  /// 비회원에게도 글쓰기 버튼을 보이고, 누르면 로그인부터 하는 게시판(서버 javaboard 0.7.53부터). 로그인했으면 거짓.
  final bool signInToWrite;

  /// 글의 분류(글 목록 위의 단추). 안 쓰는 게시판은 빈 목록.
  final List<({int id, String name})> categories;

  /// 글 목록 위에 "사진 글만" 아이콘을 두는 게시판.
  final bool photoFilter;

  /// 글 목록 위에 "<label>만" 체크 버튼을 두는 상태(중고장터의 판매중). 없으면 null.
  final ({String key, String label})? openState;

  /// 글 목록 위에 "일반판매" 체크 버튼을 두는 게시판(판매자 그룹을 고른 중고장터).
  final bool sellerFilter;

  /// 내가 켜 둔 체크 버튼. 기억하지 않는 옛 서버면 null.
  final ListChoice? listChoice;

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

  /// 글쓴이가 비밀글을 고를 수 있는 게시판.
  final bool secretChoice;

  /// 댓글 쓴 사람이 비밀 댓글을 고를 수 있는 게시판.
  final bool secretComments;

  /// 새 비밀 댓글을 글쓴이와 답글 받는 사람도 보는 게시판(서버 javaboard 0.6.78부터).
  final bool secretCommentsShared;

  /// 지금 쓰는 비밀 댓글을 볼 사람(웹과 같은 글). [ownPost]는 내 글, [to]는 답글을 받는 댓글.
  String secretReaders({required bool ownPost, Comment? to}) {
    final others = [
      if (secretCommentsShared) ...[
        if (!ownPost) '글쓴이',
        if (to != null && !to.mine && !to.byWriter) '${to.author.name}님',
      ],
    ];
    return '나와 ${[...others, '관리자'].join(', ')}만 봅니다';
  }

  /// 글쓴이가 비밀글로 바꾼 글을 그 글에 댓글을 단 회원도 계속 보는 게시판.
  final bool secretPostsShared;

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

  /// 게시판 정보를 불러옵니다(관리자가 바꾼 설정은 5분까지 늦음). 실패하면 아무 권한 없는 값(버튼을 숨김).
  static Future<BoardInfo> load(ApiClient api, String code) async {
    try {
      return BoardInfo.from(
          await api.getRecent('/api/v1/boards/$code') as Map<String, dynamic>);
    } catch (_) {
      return const BoardInfo();
    }
  }
}
