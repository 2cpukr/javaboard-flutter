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
    this.bets = const [],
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
        bets: (json['bets'] as List?)?.cast<int>() ?? const [],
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

  /// 버튼으로 고르는 포인트(최저, 1.5배, 2배). 옛 서버는 보내지 않아 비어 있습니다.
  final List<int> bets;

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
        bets: bets,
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
