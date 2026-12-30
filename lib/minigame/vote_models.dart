import '../board/board_models.dart';

/// A vs B 화면 하나(GET /api/v1/games/vote, 웹 /games/vote와 같은 내용).
class VoteView {
  VoteView.from(Map<String, dynamic> json)
      : today = VoteToday.from(json['today'] as Map<String, dynamic>),
        candidates = [
          for (final row in (json['candidates'] as List?) ?? const [])
            VoteCandidate.from(row as Map<String, dynamic>)
        ],
        past = [
          for (final row in (json['past'] as List?) ?? const [])
            VotePast.from(row as Map<String, dynamic>)
        ],
        morePast = json['morePast'] == true,
        rules = ((json['rules'] as List?) ?? const []).cast<String>(),
        askReport = '${json['askReport'] ?? '이 vs를 신고할까요?'}',
        photoMaxBytes = (json['photoMaxBytes'] as num?)?.toInt() ?? 0,
        page = (json['page'] as num?)?.toInt() ?? 1,
        pages = (json['pages'] as num?)?.toInt() ?? 1,
        putUpWait = WriteWait.from(json['putUpWait']);

  final VoteToday today;

  /// 올라온 vs(추천 많은 순)나 미진행 vs의 한 쪽.
  final List<VoteCandidate> candidates;
  final List<VotePast> past;

  /// 지난 vs가 더 있음.
  final bool morePast;
  final List<String> rules;

  /// 올라온 vs를 신고하기 전에 묻는 말.
  final String askReport;
  final int photoMaxBytes;
  final int page;
  final int pages;

  /// 아직 vs를 올릴 수 없으면 그 까닭.
  final WriteWait? putUpWait;
}

/// 지금 걸린 vs. [done]이 되기 전에는 결과([total]과 [percent])를 서버가 주지 않습니다.
class VoteToday {
  VoteToday.from(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        term = '${json['term'] ?? ''}',
        a = json['a'] as String?,
        b = json['b'] as String?,
        done = json['done'] == true,
        mine = json['mine'] as String?,
        total = (json['total'] as num?)?.toInt(),
        percent = {
          'A': (json['percentA'] as num?)?.toInt() ?? 0,
          'B': (json['percentB'] as num?)?.toInt() ?? 0,
        },
        author = json['author'] as String?,
        candidateId = (json['candidateId'] as num?)?.toInt(),
        askReport = json['askReport'] as String?,
        photos = VotePhoto.mapFrom(json['photos']);

  final int id;
  final String term;

  /// 비밀로 닫혀 볼 수 없으면 null.
  final String? a;
  final String? b;
  final bool done;

  /// 내가 고른 쪽('A'나 'B').
  final String? mine;
  final int? total;
  final Map<String, int> percent;
  final String? author;

  /// 신고할 때 쓰는 번호. 신고할 수 없으면 null.
  final int? candidateId;
  final String? askReport;
  final Map<String, VotePhoto> photos;
}

/// 회원이 올린 vs 한 줄.
class VoteCandidate {
  VoteCandidate.from(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        rank = (json['rank'] as num?)?.toInt() ?? 0,
        a = '${json['a'] ?? ''}',
        b = '${json['b'] ?? ''}',
        recommends = (json['recommends'] as num?)?.toInt() ?? 0,
        author = '${json['author'] ?? ''}',
        mine = json['mine'] == true,
        recommended = json['recommended'] == true,
        next = json['next'] == true,
        photos = VotePhoto.mapFrom(json['photos']),
        editable = json['editable'] == true,
        edits = (json['edits'] as num?)?.toInt() ?? 0,
        closed = json['closed'] == true,
        day = json['day'] as String?;

  final int id;

  /// 순위. 비밀로 닫혔으면 0.
  final int rank;
  final String a;
  final String b;
  final int recommends;
  final String author;
  final bool mine;
  final bool recommended;

  /// 다음에 걸릴 vs.
  final bool next;
  final Map<String, VotePhoto> photos;
  final bool editable;

  /// 고친 횟수. 추천하거나 신고할 때 본 것을 알려, 그사이 바뀐 vs를 추천하지 않게 합니다.
  final int edits;
  final bool closed;

  /// 미진행 vs를 올린 날.
  final String? day;

  String get words => '$a vs $b';
}

/// 지난 vs 한 줄.
class VotePast {
  VotePast.from(Map<String, dynamic> json)
      : day = '${json['day'] ?? ''}',
        a = json['a'] as String?,
        b = json['b'] as String?,
        winner = json['winner'] as String?,
        percent = (json['percent'] as num?)?.toInt(),
        author = json['author'] as String?;

  final String day;

  /// 비밀로 닫혀 볼 수 없으면 null.
  final String? a;
  final String? b;

  /// 이긴 쪽. 비겼거나 아무도 고르지 않았으면 null.
  final String? winner;
  final int? percent;
  final String? author;
}

/// 한쪽의 사진.
class VotePhoto {
  const VotePhoto(this.id);

  final int id;

  String get url => '/api/v1/games/vote/photos/$id';
  String get small => '$url?size=small';

  /// 쪽('A'나 'B') → 사진.
  static Map<String, VotePhoto> mapFrom(Object? json) => {
        for (final photo in (json as List?) ?? const [])
          '${(photo as Map)['side']}': VotePhoto((photo['id'] as num).toInt()),
      };
}
