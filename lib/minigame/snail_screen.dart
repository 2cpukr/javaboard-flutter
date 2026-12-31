import 'dart:math';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../widgets/note_button.dart';
import '../widgets/open_failure.dart';
import '../widgets/submitting.dart';
import 'game_models.dart';
import 'game_ranking.dart';

/// 달팽이 경주(웹 /games/snail과 같은 규칙): 달팽이 한 마리를 골라 포인트를 걸면
/// 서버가 순위를 정해 돌려주고(POST /api/v1/games/snail), 앱은 그 순위대로 달리는 모습만 보여 줍니다.
class SnailScreen extends StatefulWidget {
  const SnailScreen({super.key, required this.session, this.random});

  final Session session;

  /// 미리 골라 두는 달팽이와 달리는 속도의 흔들림(테스트에서 고정).
  final Random? random;

  @override
  State<SnailScreen> createState() => _SnailScreenState();
}

class _SnailScreenState extends State<SnailScreen>
    with SingleTickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final AnimationController _run = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // 다음 판의 달팽이도 미리 골라 둡니다.
        setState(() => _pick = _anySnail());
        // 달리는 동안 순위가 먼저 결과를 알려 주지 않게, 다 들어온 뒤에 읽습니다.
        _loadRanking();
      }
    });

  SnailRules? _rules;
  Object? _loadError;

  /// 고른 달팽이. 열 때와 한 판이 끝날 때마다 무작위로 골라 두어 "출발"만 눌러도 됩니다(웹과 같음).
  int? _pick;
  final _bet = TextEditingController();
  String? _error;
  bool _sending = false;
  SnailRace? _race;

  /// 게임 순위. 로그인 전이거나 순위가 없는 옛 서버면 null(상자 없음).
  Map<String, dynamic>? _ranking;

  /// 달팽이 번호 → 결승선까지 걸리는 시간(ms)과 중간 지점(0..1).
  Map<int, ({int duration, List<double> points})> _paces = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _run.dispose();
    _bet.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadError != null) setState(() => _loadError = null);
    try {
      final json = await widget.session.api.get('/api/v1/games/snail')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _rules = SnailRules.from(json);
        _pick ??= _anySnail();
        if (_bet.text.isEmpty) _bet.text = '${_rules!.minBet}';
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
      return;
    }
    _loadRanking();
  }

  /// 못 읽으면 보던 순위를 그대로 둡니다(게임은 순위 없이도 됨).
  Future<void> _loadRanking() async {
    if (!widget.session.signedIn) return;
    try {
      final json = await widget.session.api.get('/api/v1/games/snail/ranking')
          as Map<String, dynamic>;
      if (mounted) setState(() => _ranking = json);
    } catch (_) {}
  }

  int _anySnail() => _random.nextInt(_rules!.snails) + 1;

  bool get _running => _run.isAnimating;
  bool get _finished => _race != null && !_running;

  final _once = RequestKey();

  Future<void> _play() async {
    final rules = _rules!;
    final bet = int.tryParse(_bet.text.trim());
    if (bet == null || bet < rules.minBet || bet > rules.maxBet) {
      setState(() => _error = '포인트는 ${rules.minBet}~${rules.maxBet}점 사이로 거세요.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final json = await widget.session.api.postOnce(
              _once, '/api/v1/games/snail', {'snail': _pick, 'bet': bet})
          as Map<String, dynamic>;
      if (!mounted) return;
      final race = SnailRace.from(json);
      _start(race);
      setState(() {
        _race = race;
        _rules = rules.withLeft(race.left);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// 뒤 등수일수록 0.75초씩 늦게(흔들림은 그보다 작게) 들어오게 해 서버 순위를 지킵니다.
  /// 길이 짧은 폰에서 튀어 보이지 않게 웹의 휴대폰 화면과 같은 빠르기입니다.
  void _start(SnailRace race) {
    final paces = <int, ({int duration, List<double> points})>{};
    for (var i = 0; i < race.order.length; i++) {
      paces[race.order[i]] = (
        duration: 5000 + i * 750 + _random.nextInt(500),
        points: _pace(6),
      );
    }
    _paces = paces;
    final longest = paces.values.map((p) => p.duration).reduce(max);
    _run.duration = Duration(milliseconds: longest);
    if (MediaQuery.of(context).disableAnimations) {
      // 0부터 다시: 이미 1이면 끝났다는 알림이 오지 않습니다.
      _run.value = 0;
      _run.value = 1;
      return;
    }
    _run.forward(from: 0);
  }

  /// 남은 길을 남은 걸음으로 나눈 만큼씩, 조금 흔들며 갑니다.
  List<double> _pace(int steps) {
    final points = [0.0];
    var left = 1.0;
    for (var i = 1; i < steps; i++) {
      final step = left * (0.6 + _random.nextDouble() * 0.8) / (steps - i + 1);
      points.add(points.last + step);
      left -= step;
    }
    points.add(1);
    return points;
  }

  /// 지금 달팽이가 간 거리(0..1).
  double _progress(int snail) {
    final pace = _paces[snail];
    if (pace == null) return 0;
    final total = _run.duration?.inMilliseconds ?? 0;
    final t = (_run.value * total / pace.duration).clamp(0.0, 1.0);
    final at = t * (pace.points.length - 1);
    final i = at.floor().clamp(0, pace.points.length - 2);
    final f = at - i;
    return pace.points[i] + (pace.points[i + 1] - pace.points[i]) * f;
  }

  Future<void> _login() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => LoginScreen(session: widget.session)));
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('달팽이 경주'), actions: [
        if (_rules case final rules?)
          NoteButton(about: '게임 방법', note: _ruleLines(rules).join('\n')),
        const SizedBox(width: 4),
      ]),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final rules = _rules;
    if (rules == null) return LoadingBody(error: _loadError, onRetry: _load);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _box(context, '경주', [
          AnimatedBuilder(
            animation: _run,
            builder: (context, _) => Column(children: [
              for (var n = 1; n <= rules.snails; n++) _lane(context, n),
            ]),
          ),
          if (_finished) _result(context, _race!),
        ]),
        _box(context, '달팽이를 고르고 포인트 걸기', _betForm(context, rules),
            note: rules.canPlay ? '남은 판 ${rules.left}' : null),
        if (_ranking != null)
          GameRanking(ranking: _ranking!, session: widget.session),
      ],
    );
  }

  /// [note]는 제목 줄 오른쪽의 흐린 글.
  Widget _box(BuildContext context, String title, List<Widget> children,
      {String? note}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child:
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
              ),
              if (note != null)
                Text(note, style: Theme.of(context).textTheme.bodySmall),
            ]),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _lane(BuildContext context, int number) {
    final scheme = Theme.of(context).colorScheme;
    final picked = _race?.pick == number;
    final place = _race == null ? null : _race!.order.indexOf(number) + 1;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(
          width: 36,
          child: Text('$number번',
              textAlign: TextAlign.right,
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: picked ? scheme.primary : null)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 40,
              color: const Color(0xFFECFDF5),
              foregroundDecoration: picked
                  ? BoxDecoration(
                      border: Border.all(color: scheme.primary, width: 2),
                      borderRadius: BorderRadius.circular(8),
                    )
                  : null,
              child: Stack(children: [
                // 결승선
                const Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 4,
                  child: ColoredBox(color: Color(0xFFFB7185)),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Align(
                    alignment: Alignment(_progress(number) * 2 - 1, 0),
                    child: Transform.flip(
                      flipX: true,
                      child: const Text('🐌', style: TextStyle(fontSize: 24)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 36,
          child: Text(_finished && place != null ? '$place등' : '',
              style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  Widget _result(BuildContext context, SnailRace race) {
    final won = race.net >= 0;
    final color = won ? const Color(0xFF065F46) : const Color(0xFF92400E);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: won ? const Color(0xFFECFDF5) : const Color(0xFFFFFBEB),
        border: Border.all(
            color: won ? const Color(0xFFA7F3D0) : const Color(0xFFFDE68A)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: color),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${race.pick}번 달팽이가 ${race.place}등을 했어요.',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(race.payout > 0
                ? '${race.bet}점을 걸어 ${race.payout}점을 받았어요.'
                : '${race.bet}점을 잃었어요.'),
            const SizedBox(height: 4),
            Text('남은 포인트 ${race.balance}점',
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }

  List<Widget> _betForm(BuildContext context, SnailRules rules) {
    if (!rules.pointsOn) {
      return [
        const Text('포인트 설정이 되지 않아서 게임을 할 수 없습니다. 관리자에게 포인트 설정을 요청하세요'),
      ];
    }
    if (!widget.session.signedIn) {
      return [
        const Text('로그인하면 게임을 할 수 있습니다.'),
        const SizedBox(height: 8),
        FilledButton(onPressed: _login, child: const Text('로그인')),
      ];
    }
    if (!rules.canPlay) {
      return [const Text('오늘 판을 모두 했어요. 내일 다시 해 주세요.')];
    }
    final busy = _sending || _running;
    return [
      // 다섯 마리까지는 좁은 폰에서도 한 줄에.
      if (rules.snails <= 5)
        Row(spacing: 4, children: [
          for (var n = 1; n <= rules.snails; n++)
            Expanded(child: _snailChip(n, busy)),
        ])
      else
        Wrap(spacing: 6, runSpacing: 4, children: [
          for (var n = 1; n <= rules.snails; n++) _snailChip(n, busy),
        ]),
      const SizedBox(height: 8),
      // 버튼은 아래 칸을 채우고, 칸에는 범위 안의 다른 포인트를 직접 쓸 수 있습니다(웹과 같음).
      ListenableBuilder(
        listenable: _bet,
        builder: (context, _) => Wrap(spacing: 6, runSpacing: 4, children: [
          for (final points in rules.bets)
            ChoiceChip(
              showCheckmark: false,
              label: Text('$points점'),
              selected: int.tryParse(_bet.text.trim()) == points,
              onSelected: busy ? null : (_) => _bet.text = '$points',
            ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: TextField(
            controller: _bet,
            enabled: !busy,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: '걸 포인트 (${rules.minBet}~${rules.maxBet}점)',
              suffixText: '점',
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: busy ? null : _play,
            child: Text(_running ? '달리는 중…' : '출발'),
          ),
        ),
      ]),
      if (_error != null) ErrorText(_error!, top: 8),
    ];
  }

  Widget _snailChip(int number, bool busy) => ChoiceChip(
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        labelPadding: EdgeInsets.zero,
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ExcludeSemantics(
              child: Transform.flip(flipX: true, child: const Text('🐌')),
            ),
            const SizedBox(width: 2),
            Text('$number번'),
          ]),
        ),
        selected: _pick == number,
        onSelected: busy ? null : (_) => setState(() => _pick = number),
      );

  static List<String> _ruleLines(SnailRules r) => [
        '달팽이 ${r.snails}마리 중 한 마리를 골라 ${r.minBet}~${r.maxBet}점을 걸어요.',
        for (final (i, times)
            in [r.firstTimes, r.secondTimes, r.thirdTimes].indexed)
          if (times > 0) _payLine(i + 1, times),
        '그 밖의 등수면 입력한 포인트를 잃어요.',
        '순위는 출발하는 순간 서버가 정하고, 하루 ${r.dailyPlays}판까지 할 수 있어요.',
      ];

  static String _payLine(int place, num times) {
    if (times == 1) return '$place등이면 입력한 포인트를 그대로 돌려받아요.';
    return '$place등이면 입력한 포인트의 $times배를 ${times < 1 ? '돌려받아요' : '받아요'}.';
  }
}
