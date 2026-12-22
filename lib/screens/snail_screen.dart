import 'dart:math';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import 'login_screen.dart';

/// 달팽이 경주(웹 /games/snail과 같은 규칙): 달팽이 한 마리를 골라 포인트를 걸면
/// 서버가 순위를 정해 돌려주고(POST /api/v1/games/snail), 앱은 그 순위대로 달리는 모습만 보여 줍니다.
class SnailScreen extends StatefulWidget {
  const SnailScreen({super.key, required this.session, this.random});

  final Session session;

  /// 달리는 속도의 흔들림(테스트에서 고정).
  final Random? random;

  @override
  State<SnailScreen> createState() => _SnailScreenState();
}

class _SnailScreenState extends State<SnailScreen>
    with SingleTickerProviderStateMixin {
  late final Random _random = widget.random ?? Random();
  late final AnimationController _run = AnimationController(vsync: this)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) setState(() {});
    });

  SnailRules? _rules;
  Object? _loadError;
  int? _pick;
  final _bet = TextEditingController();
  String? _error;
  bool _sending = false;
  SnailRace? _race;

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
    try {
      final json = await widget.session.api.get('/api/v1/games/snail')
          as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _rules = SnailRules.from(json);
        _loadError = null;
        if (_bet.text.isEmpty) _bet.text = '${_rules!.minBet}';
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    }
  }

  bool get _running => _run.isAnimating;
  bool get _finished => _race != null && !_running;

  final _once = RequestKey();

  Future<void> _play() async {
    final rules = _rules!;
    final bet = int.tryParse(_bet.text.trim());
    if (_pick == null) {
      setState(() => _error = '달팽이를 고르세요.');
      return;
    }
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

  /// 뒤 등수일수록 0.45초씩 늦게(흔들림은 그보다 작게) 들어오게 해 서버 순위를 지킵니다.
  void _start(SnailRace race) {
    final paces = <int, ({int duration, List<double> points})>{};
    for (var i = 0; i < race.order.length; i++) {
      paces[race.order[i]] = (
        duration: 3000 + i * 450 + _random.nextInt(300),
        points: _pace(6),
      );
    }
    _paces = paces;
    final longest = paces.values.map((p) => p.duration).reduce(max);
    _run.duration = Duration(milliseconds: longest);
    if (MediaQuery.of(context).disableAnimations) {
      _run.value = 1;
      return;
    }
    _run.forward(from: 0);
  }

  List<double> _pace(int steps) {
    final points = [0.0];
    var left = 1.0;
    for (var i = 1; i < steps; i++) {
      final step = left * (0.15 + _random.nextDouble() * 0.35);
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
      appBar: AppBar(title: const Text('달팽이 경주')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child:
              Text('게임을 불러오지 못했습니다.\n$_loadError', textAlign: TextAlign.center),
        ),
      );
    }
    final rules = _rules;
    if (rules == null) return const Center(child: CircularProgressIndicator());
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
        _box(context, '포인트 걸기', _betForm(context, rules)),
        _box(context, '게임 방법', [
          for (final line in _ruleLines(rules))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('• $line'),
            ),
        ]),
      ],
    );
  }

  Widget _box(BuildContext context, String title, List<Widget> children) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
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
                : '건 ${race.bet}점을 잃었어요.'),
            const SizedBox(height: 4),
            Text('남은 포인트 ${race.balance}점 · 오늘 남은 판 ${race.left}판',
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
      const Text('달팽이 고르기'),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var n = 1; n <= rules.snails; n++)
          ChoiceChip(
            label: Text('$n번'),
            selected: _pick == n,
            onSelected: busy ? null : (_) => setState(() => _pick = n),
          ),
      ]),
      const SizedBox(height: 12),
      TextField(
        controller: _bet,
        enabled: !busy,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
          labelText: '걸 포인트 (${rules.minBet}~${rules.maxBet}점)',
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      Text('오늘 남은 판 ${rules.left}판 (하루 ${rules.dailyPlays}판)',
          style: Theme.of(context).textTheme.bodySmall),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(_error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: busy ? null : _play,
          child: Text(_running ? '달리는 중…' : '걸고 출발'),
        ),
      ),
    ];
  }

  static List<String> _ruleLines(SnailRules r) => [
        '달팽이 ${r.snails}마리 중 한 마리를 골라 ${r.minBet}~${r.maxBet}점을 걸어요.',
        '1등이면 건 포인트의 ${r.firstTimes}배를 받아요.',
        if (r.secondTimes == 1) '2등이면 건 포인트를 그대로 돌려받아요.',
        if (r.secondTimes > 1) '2등이면 건 포인트의 ${r.secondTimes}배를 받아요.',
        if (r.thirdPoints > 0) '3등이면 위로 포인트 ${r.thirdPoints}점을 받아요.',
        '그 밖의 등수면 건 포인트를 잃어요.',
        '순위는 거는 순간 서버가 정하고, 하루 ${r.dailyPlays}판까지 할 수 있어요.',
      ];
}
