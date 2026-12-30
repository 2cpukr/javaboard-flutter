import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';

/// 서버의 사다리(추첨의 `ladder`): 차지한 시작 자리와 결과, 추첨 뒤에는 가로대와 사람마다의 결과.
class Ladder {
  Ladder({
    required this.results,
    required this.rows,
    required this.rungs,
    required this.entries,
    this.seats = const {},
    this.mine,
    this.drawn = true,
  });

  factory Ladder.from(Map<String, dynamic> json) => Ladder(
        results: ((json['results'] as List?) ?? const []).cast<String>(),
        drawn: json['rungs'] != null,
        rows: (json['rows'] as num?)?.toInt() ?? 0,
        rungs: {
          for (final pair in ((json['rungs'] as String?) ?? '').split(';'))
            if (pair.split(':') case [final row, final lane])
              (int.parse(row), int.parse(lane))
        },
        entries: [
          for (final lane in (json['lanes'] as List?) ?? const [])
            LadderEntry.from(lane as Map<String, dynamic>)
        ],
        seats: {
          for (final seat in (json['seats'] as List?) ?? const [])
            ((seat as Map)['lane'] as num).toInt(): '${seat['name']}'
        },
        mine: [
          for (final seat in (json['seats'] as List?) ?? const [])
            if ((seat as Map)['mine'] == true) (seat['lane'] as num).toInt()
        ].firstOrNull,
      );

  /// 맨 아래 결과들(왼쪽부터). 결과 수가 줄 수입니다.
  final List<String> results;

  /// 가로대가 놓일 수 있는 층 수.
  final int rows;

  /// 가로대: (층, 왼쪽 줄).
  final Set<(int, int)> rungs;
  final List<LadderEntry> entries;

  /// 신청한 회원이 고른 시작 자리와 닉네임. 여기 없는 자리는 비어 있습니다.
  final Map<int, String> seats;

  /// 내가 고른 시작 자리(신청하지 않았으면 null).
  final int? mine;

  /// 추첨이 끝나 가로대가 있는지. 그 전에는 [seats]와 [results]만 있습니다.
  final bool drawn;

  String? seatOf(int? lane) => seats[lane];

  /// "꽝"인 결과.
  bool misses(int result) => results[result] == '꽝';

  String resultOf(LadderEntry entry) =>
      results.elementAtOrNull(entry.result) ?? '';

  /// [start] 줄에서 내려가는 길: (줄, 층). 맨 위 층은 -1, 맨 아래는 [rows].
  List<(int, int)> way(int start) {
    final points = [(start, -1)];
    var lane = start;
    for (var row = 0; row < rows; row++) {
      final next = rungs.contains((row, lane))
          ? lane + 1
          : rungs.contains((row, lane - 1))
              ? lane - 1
              : lane;
      if (next == lane) continue;
      points
        ..add((lane, row))
        ..add((next, row));
      lane = next;
    }
    return points..add((lane, rows));
  }
}

/// 사다리에 신청한 한 사람: 출발한 줄, 닿은 결과, 닉네임.
class LadderEntry {
  LadderEntry(
      {required this.lane,
      required this.result,
      required this.name,
      this.mine = false});

  factory LadderEntry.from(Map<String, dynamic> json) => LadderEntry(
        lane: (json['lane'] as num).toInt(),
        result: (json['result'] as num).toInt(),
        name: (json['name'] as String?) ?? '',
        mine: json['mine'] == true,
      );

  final int lane;
  final int result;
  final String name;
  final bool mine;
}

/// 사다리: 위에 시작 자리, 아래에 결과(웹 `fragments/giveaway`와 같음). 신청하는 동안에는 가운데를 가리고 빈 자리를
/// 눌러 고릅니다([onChoose]). 추첨 뒤에는 처음에 한 사람씩 내려가는 길을 보이고,
/// 이름을 누르면 그 사람의 길만 다시 보입니다. 결과는 서버가 정한 것이고 여기서는 그리기만 합니다.
class LadderBoard extends StatefulWidget {
  const LadderBoard(this.ladder,
      {super.key, this.covered = true, this.chosen, this.onChoose});

  /// 추첨 전에 가리는 가운데의 높이와, 사다리 상자 맨 아래에서의 거리.
  static const coverHeight = 104.0, coverBottom = 60.0;

  static const _minGap = 56.0, _maxGap = 110.0;

  /// 줄 하나의 폭: 정해진 폭까지만 벌리고, 줄이 많으면 좁히다가 옆으로 밉니다.
  static double _gap(double room, int lanes) =>
      ((room - 18) / lanes).clamp(_minGap, _maxGap);

  /// [room] 안에서 사다리 상자의 폭: 줄 수만큼만(웹과 같음).
  static double widthIn(double room, int lanes) =>
      min(room, lanes * _gap(room, lanes) + 18);

  final Ladder ladder;

  /// 가린 자리에 물음표를 보일지(취소한 추첨에서는 그 자리에 도장).
  final bool covered;
  final int? chosen;

  /// 빈 자리를 누를 때. 신청할 수 없으면 null.
  final ValueChanged<int>? onChoose;

  @override
  State<LadderBoard> createState() => _LadderBoardState();
}

class _LadderBoardState extends State<LadderBoard>
    with SingleTickerProviderStateMixin {
  static const _colors = [
    Color(0xff4f46e5),
    Color(0xffe11d48),
    Color(0xff059669),
    Color(0xffd97706),
    Color(0xff0891b2),
    Color(0xff7c3aed),
    Color(0xffdb2777),
    Color(0xff65a30d),
    Color(0xffea580c),
    Color(0xff0284c7),
  ];
  static const _step = 20.0, _seat = 58.0, _top = _seat + 2;
  static const _prize = 28.0, _open = 140.0;

  late final _walk = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));

  /// 다 내려간 줄과 지금 내려가는 줄.
  final _done = <int>{};
  int? _walking;
  bool _started = false;

  Ladder get _ladder => widget.ladder;

  static Color _colorOf(int lane) => _colors[lane % _colors.length];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _done.addAll(_ladder.entries.map((entry) => entry.lane));
    } else {
      unawaited(_walkAll());
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  Future<void> _walkAll() async {
    for (final entry in _ladder.entries) {
      if (!await _go(entry.lane)) return;
    }
  }

  /// 한 줄을 내려갑니다. 그사이 다른 줄을 누르거나 화면이 닫히면 false.
  Future<bool> _go(int lane) async {
    setState(() => _walking = lane);
    try {
      await _walk.forward(from: 0).orCancel;
    } on TickerCanceled {
      return false;
    }
    if (!mounted || _walking != lane) return false;
    setState(() {
      _done.add(lane);
      _walking = null;
    });
    return true;
  }

  void _again(int lane) {
    _walk.stop();
    setState(_done.clear);
    unawaited(_go(lane));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final lanes = _ladder.results.length;
    final mine = _ladder.entries.where((entry) => entry.mine).firstOrNull;
    final lines = _ladder.drawn ? (_ladder.rows + 1) * _step : _open;
    final height = _top + lines + 4 + _prize;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, room) {
        final gap = LadderBoard._gap(room.maxWidth, lanes);
        return Container(
          margin: const EdgeInsets.only(top: 8),
          width: LadderBoard.widthIn(room.maxWidth, lanes),
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          // 추첨 뒤의 결과는 아래 목록이 글자로 읽어 줍니다.
          child: ExcludeSemantics(
            excluding: _ladder.drawn,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: lanes * gap,
                height: height,
                child: Stack(children: [
                  Positioned.fill(
                    child: AnimatedBuilder(
                      animation: _walk,
                      builder: (_, __) => CustomPaint(
                        painter: _LadderPainter(
                          ladder: _ladder,
                          gap: gap,
                          lines: colors.outlineVariant,
                          bottom: _top + lines,
                          done: {..._done},
                          walking: _walking,
                          progress: _walk.value,
                        ),
                      ),
                    ),
                  ),
                  for (var lane = 0; lane < lanes; lane++) ...[
                    _at(lane, gap, 0, _seat, _start(lane)),
                    _at(lane, gap, height - _prize, _prize, _result(lane)),
                  ],
                  if (!_ladder.drawn)
                    Positioned(
                      left: 4,
                      right: 4,
                      top: _top + (_open - LadderBoard.coverHeight) / 2,
                      height: LadderBoard.coverHeight,
                      child: DecoratedBox(
                        key: const ValueKey('cover'),
                        decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6)),
                        child: widget.covered
                            ? ExcludeSemantics(
                                child: Center(
                                    child: Text('?',
                                        textScaler: TextScaler.noScaling,
                                        style: theme.textTheme.headlineSmall
                                            ?.copyWith(
                                                color: faintColor(context)))))
                            : null,
                      ),
                    ),
                ]),
              ),
            ),
          ),
        );
      }),
      if (mine != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('내 결과: ${_ladder.resultOf(mine)}',
              style: TextStyle(
                  color: colors.primary, fontWeight: FontWeight.w600)),
        ),
      if (_ladder.drawn) const SizedBox(height: 4),
      if (!_ladder.drawn)
        const SizedBox.shrink()
      else if (_ladder.entries.isEmpty)
        Text('신청한 회원이 없습니다.', style: theme.textTheme.bodySmall)
      else
        Wrap(spacing: 8, children: [
          for (final entry in _ladder.entries)
            ActionChip(
              avatar: CircleAvatar(
                  radius: 5, backgroundColor: _colorOf(entry.lane)),
              label: Text('${entry.name}: ${_ladder.resultOf(entry)}',
                  style: entry.mine
                      ? const TextStyle(fontWeight: FontWeight.w600)
                      : null),
              tooltip: '내려가는 길 다시 보기',
              onPressed: () => _again(entry.lane),
            ),
        ]),
    ]);
  }

  /// [lane]번 줄 가운데에 놓기.
  Widget _at(int lane, double gap, double top, double height, Widget child) =>
      Positioned(
          left: lane * gap + 2,
          top: top,
          width: gap - 4,
          height: height,
          child: child);

  /// 줄 위의 시작 자리: 닉네임과 번호. 빈 자리는 고를 수 있으면 누를 수 있습니다.
  Widget _start(int lane) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final name = _ladder.seatOf(lane);
    final mine = _ladder.mine == lane;
    final chosen = widget.chosen == lane;
    final choose = name == null ? widget.onChoose : null;
    final seat = Column(children: [
      SizedBox(
        height: 18,
        child: Text(name ?? '',
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
                color: mine ? colors.primary : null,
                fontWeight: mine ? FontWeight.w700 : null)),
      ),
      Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: mine
              ? colors.primary
              : chosen
                  ? colors.primaryContainer
                  : name != null
                      ? colors.surfaceContainerHighest
                      : colors.surface,
          border: Border.all(
              color: mine || choose != null
                  ? colors.primary
                  : colors.outlineVariant,
              width: chosen ? 3 : 2),
        ),
        child: Text('${lane + 1}',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: mine
                    ? colors.onPrimary
                    : chosen
                        ? colors.onPrimaryContainer
                        : choose != null
                            ? colors.primary
                            : colors.onSurfaceVariant)),
      ),
    ]);
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          '${lane + 1}번 자리${name == null ? '' : ', $name'}${mine ? ', 내 자리' : ''}',
      inMutuallyExclusiveGroup: choose != null ? true : null,
      checked: choose != null ? chosen : null,
      onTap: choose == null ? null : () => choose(lane),
      child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: choose == null ? null : () => choose(lane),
          child: seat),
    );
  }

  /// 줄 아래의 결과. "꽝"은 흐리고 상품은 노랗습니다.
  Widget _result(int lane) {
    final theme = Theme.of(context);
    final miss = _ladder.misses(lane);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(
        color: miss
            ? theme.colorScheme.surfaceContainerHighest
            : dark
                ? const Color(0xff5c3d0a)
                : const Color(0xfffef3c7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(_ladder.results[lane],
          maxLines: 1,
          textScaler: TextScaler.noScaling,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
              color: miss
                  ? theme.colorScheme.onSurfaceVariant
                  : dark
                      ? const Color(0xfffde68a)
                      : const Color(0xff92400e),
              fontWeight: miss ? null : FontWeight.w600)),
    );
  }
}

class _LadderPainter extends CustomPainter {
  _LadderPainter({
    required this.ladder,
    required this.gap,
    required this.lines,
    required this.bottom,
    required this.done,
    required this.walking,
    required this.progress,
  });

  final Ladder ladder;

  /// 줄 사이.
  final double gap;
  final Color lines;

  /// 줄이 끝나는 높이.
  final double bottom;
  final Set<int> done;
  final int? walking;
  final double progress;

  double _x(int lane) => (lane + .5) * gap;
  static double _y(int row) =>
      _LadderBoardState._top + (row + 1) * _LadderBoardState._step;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = lines
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var lane = 0; lane < ladder.results.length; lane++) {
      canvas.drawLine(Offset(_x(lane), _y(-1)), Offset(_x(lane), bottom), line);
    }
    for (final (row, lane) in ladder.rungs) {
      canvas.drawLine(
          Offset(_x(lane), _y(row)), Offset(_x(lane + 1), _y(row)), line);
    }
    for (final lane in done) {
      _walk(canvas, lane, 1);
    }
    if (walking case final lane?) _walk(canvas, lane, progress);
  }

  /// [lane]에서 내려가는 길을 [part](0~1)만큼 그립니다.
  void _walk(Canvas canvas, int lane, double part) {
    final way = [
      for (final (at, row) in ladder.way(lane)) Offset(_x(at), _y(row))
    ];
    final path = Path()..addPolygon(way, false);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
        metric.extractPath(0, metric.length * part),
        Paint()
          ..color = _LadderBoardState._colorOf(lane)
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_LadderPainter old) =>
      old.progress != progress ||
      old.gap != gap ||
      old.walking != walking ||
      old.done.length != done.length ||
      old.ladder != ladder ||
      old.lines != lines;
}
