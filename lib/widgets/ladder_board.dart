import 'dart:async';

import 'package:flutter/material.dart';

/// 서버가 그린 사다리(나눔의 `ladder`): 줄 수, 가로대, 참가한 사람과 결과.
class Ladder {
  Ladder({
    required this.results,
    required this.rows,
    required this.rungs,
    required this.entries,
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
      );

  /// 맨 아래 결과들(왼쪽부터). 결과 수가 줄 수입니다.
  final List<String> results;

  /// 가로대가 놓일 수 있는 층 수.
  final int rows;

  /// 가로대: (층, 왼쪽 줄).
  final Set<(int, int)> rungs;
  final List<LadderEntry> entries;

  /// 추첨이 끝나 사다리가 그려졌는지. 그 전에는 [results]만 있습니다.
  final bool drawn;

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

/// 사다리에 참가한 한 사람: 출발한 줄, 닿은 결과, 닉네임.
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

/// 사다리 그림과 결과 목록(웹 `site-ui/ladder.js`와 같음). 처음에 한 사람씩 내려가는 길을 보이고,
/// 이름을 누르면 그 사람의 길만 다시 보입니다. 결과는 서버가 정한 것이고 여기서는 그리기만 합니다.
class LadderBoard extends StatefulWidget {
  const LadderBoard(this.ladder, {super.key});

  final Ladder ladder;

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
  static const _minGap = 64.0, _maxGap = 110.0;
  static const _step = 20.0, _top = 28.0, _side = 36.0;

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
    final names = {
      for (final entry in _ladder.entries) entry.lane: entry.name,
    };
    final height = _top + (_ladder.rows + 1) * _step + 28;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        margin: const EdgeInsets.only(top: 8),
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.surface,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        // 결과는 아래 목록이 글자로 읽어 줍니다.
        child: ExcludeSemantics(
          child: LayoutBuilder(builder: (context, box) {
            // 줄이 적으면 폭에 맞춰 벌리고, 많으면 옆으로 밉니다.
            final gap = ((box.maxWidth - 16 - _side * 2) / (lanes - 1))
                .clamp(_minGap, _maxGap);
            return Center(
                child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              child: SizedBox(
                width: _side * 2 + (lanes - 1) * gap,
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
                          done: {..._done},
                          walking: _walking,
                          progress: _walk.value,
                        ),
                      ),
                    ),
                  ),
                  for (var lane = 0; lane < lanes; lane++) ...[
                    _label(names[lane] ?? '-', lane, gap, 0,
                        theme.textTheme.bodySmall),
                    _label(
                        _ladder.results[lane],
                        lane,
                        gap,
                        height - 22,
                        theme.textTheme.bodySmall
                            ?.copyWith(fontWeight: FontWeight.w600)),
                  ],
                ]),
              ),
            ));
          }),
        ),
      ),
      if (mine != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text('내 결과: ${_ladder.resultOf(mine)}',
              style: TextStyle(
                  color: colors.primary, fontWeight: FontWeight.w600)),
        ),
      const SizedBox(height: 4),
      if (_ladder.entries.isEmpty)
        Text('참가한 회원이 없습니다.', style: theme.textTheme.bodySmall)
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

  /// 줄 위(닉네임)·아래(결과)의 글자 하나. 길면 줄입니다.
  Widget _label(
          String text, int lane, double gap, double top, TextStyle? style) =>
      Positioned(
        left: _side + lane * gap - gap / 2 + 2,
        top: top,
        width: gap - 4,
        child: Text(text,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: style),
      );
}

class _LadderPainter extends CustomPainter {
  _LadderPainter({
    required this.ladder,
    required this.gap,
    required this.lines,
    required this.done,
    required this.walking,
    required this.progress,
  });

  final Ladder ladder;

  /// 줄 사이.
  final double gap;
  final Color lines;
  final Set<int> done;
  final int? walking;
  final double progress;

  double _x(int lane) => _LadderBoardState._side + lane * gap;
  static double _y(int row) =>
      _LadderBoardState._top + (row + 1) * _LadderBoardState._step;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = lines
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var lane = 0; lane < ladder.results.length; lane++) {
      canvas.drawLine(
          Offset(_x(lane), _y(-1)), Offset(_x(lane), _y(ladder.rows)), line);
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
