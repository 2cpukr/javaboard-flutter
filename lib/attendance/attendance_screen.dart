import 'package:flutter/material.dart';

import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../board/article_body.dart';
import '../board/feed_row.dart';
import '../widgets/confirm.dart';
import '../widgets/open_failure.dart';
import '../widgets/place_mark.dart';
import '../widgets/toast.dart';

/// 출석체크: 달력, 오늘 출석하기(덕담·가위바위보), 방법, 이번 주 순위, 고른 날의 출석 목록.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, required this.session});

  final Session session;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  static const _path = '/api/v1/attendance';
  static const _hands = [
    ('ROCK', '✊', '바위'),
    ('SCISSORS', '✌️', '가위'),
    ('PAPER', '✋', '보'),
  ];

  final _greeting = TextEditingController();
  Map<String, dynamic>? _view;
  final _rows = <Map<String, dynamic>>[];
  Object? _error;
  String? _month;
  String? _date;
  String? _hand;
  bool _busy = false;
  String? _refusal;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _greeting.dispose();
    super.dispose();
  }

  String _query({int page = 1}) => [
        if (_month != null) 'month=$_month',
        if (_date != null) 'date=$_date',
        'page=$page',
      ].join('&');

  void _show(Map<String, dynamic> view, {bool more = false}) {
    if (!mounted) return;
    setState(() {
      _view = view;
      if (!more) _rows.clear();
      _rows.addAll(((view['greetings'] as List?) ?? const [])
          .cast<Map<String, dynamic>>());
    });
  }

  Future<void> _load({int page = 1}) async {
    if (_error != null) setState(() => _error = null);
    try {
      final view = await widget.session.api.get('$_path?${_query(page: page)}')
          as Map<String, dynamic>;
      _show(view, more: page > 1);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _attend() async {
    setState(() {
      _busy = true;
      _refusal = null;
    });
    try {
      final view = await widget.session.api
              .post(_path, {'greeting': _greeting.text.trim(), 'choice': _hand})
          as Map<String, dynamic>;
      _month = null;
      _date = null;
      _greeting.clear();
      _show(view);
    } catch (e) {
      if (mounted) setState(() => _refusal = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    if (!await confirm(
        context, '덕담을 삭제할까요? 받은 포인트를 돌려놓고, 오늘은 다시 출석할 수 없습니다.')) {
      return;
    }
    try {
      await widget.session.api.delete('$_path/${row['id']}');
      await _load();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    return Scaffold(
      appBar: AppBar(title: const Text('출석체크')),
      body: view == null
          ? LoadingBody(error: _error, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _todayCard(view),
                  const SizedBox(height: 12),
                  _calendarCard(view['calendar'] as Map<String, dynamic>),
                  const SizedBox(height: 12),
                  _rulesCard(view['game'] as Map<String, dynamic>),
                  const SizedBox(height: 12),
                  _rankingCard(view['ranking'] as Map<String, dynamic>?),
                  const SizedBox(height: 20),
                  ..._greetings(view),
                ],
              ),
            ),
    );
  }

  Widget _card(String title, List<Widget> children, {Widget? trailing}) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            if (trailing != null) trailing,
          ]),
          const SizedBox(height: 8),
          ...children,
        ]),
      ),
    );
  }

  Widget _todayCard(Map<String, dynamic> view) {
    final theme = Theme.of(context);
    final today = (view['today'] as Map?) ?? const {};
    final attend = view['attend'] as Map<String, dynamic>?;
    final game = view['game'] as Map<String, dynamic>;
    final count = Text(
        '오늘 ${today['members'] ?? 0}명 출석'
        '${today['summary'] == null ? '' : '   ${today['summary']}'}',
        style: theme.textTheme.bodySmall);
    final List<Widget> body;
    if (attend == null) {
      body = [
        const Text('로그인하면 출석할 수 있습니다.'),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () async {
            final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
                builder: (_) => LoginScreen(session: widget.session)));
            if (ok == true) _load();
          },
          child: const Text('로그인'),
        ),
      ];
    } else if (attend['result'] != null) {
      final result = attend['result'] as Map<String, dynamic>;
      body = result['deleted'] == true
          ? [const Text('덕담을 지워서 오늘은 다시 출석할 수 없습니다.')]
          : [
              _resultBand(result),
              if (_playedHands(result) case (final mine, final site)?)
                _HandsRow(
                    mine: mine, site: site, nickname: widget.session.nickname),
            ];
    } else if (view['pointsOn'] != true) {
      body = [const Text('포인트 설정이 되지 않아서 출석을 할 수 없습니다.')];
    } else if (view['open'] != true) {
      body = [const Text('지금은 출석할 수 있는 시간이 아닙니다.')];
    } else {
      body = _form(game);
    }
    return _card('오늘 출석', [...body, const SizedBox(height: 8), count],
        trailing: Text('${game['label'] ?? ''}',
            style: ArticleTile.metaStyle(context)));
  }

  /// 옅은 띠 한 줄: 받은 포인트와 이어진 날(가위바위보는 "3 연승").
  Widget _resultBand(Map<String, dynamic> result) {
    final theme = Theme.of(context);
    final mine = _rows.where((row) => row['mine'] == true).firstOrNull;
    final note = '${mine?['note'] ?? ''}'.split(', ').last;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: ArticleTile.faintTone(context),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: '${result['points']}점',
              style: TextStyle(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700)),
          if (note.isNotEmpty) TextSpan(text: '   $note'),
        ]),
        semanticsLabel: '오늘 출석했습니다. ${result['points']}점 $note',
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyMedium,
      ),
    );
  }

  /// 가위바위보에서 나와 사이트가 낸 손. 다른 방식이면 null.
  static (String, String)? _playedHands(Map<String, dynamic> result) {
    final detail = result['detail'];
    if (detail is! Map) return null;
    String? symbol(Object? hand) =>
        _hands.where((each) => each.$1 == hand).firstOrNull?.$2;
    final mine = symbol(detail['hand']);
    final site = symbol(detail['server']);
    return mine == null || site == null ? null : (mine, site);
  }

  List<Widget> _form(Map<String, dynamic> game) {
    final theme = Theme.of(context);
    final form = game['form'];
    final rps = game['key'] == 'rps';
    if (!rps && game['key'] != 'greeting') {
      return [
        Text('${game['label'] ?? '이 출석 방식'}은(는) 웹에서 출석해 주세요.'),
        const SizedBox(height: 8),
        OutlinedButton(
            onPressed: () => openLink(widget.session.api, '/attendance'),
            child: const Text('웹에서 출석하기')),
      ];
    }
    final phrases = rps && form is Map
        ? ((form['phrases'] as List?) ?? const []).cast<String>()
        : const <String>[];
    final max = form is Map ? (form['maxLength'] as num?)?.toInt() : null;
    return [
      if (rps) ...[
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<String>(
            showSelectedIcon: false,
            emptySelectionAllowed: true,
            segments: [
              for (final (value, symbol, label) in _hands)
                ButtonSegment(value: value, label: Text('$symbol $label')),
            ],
            selected: {if (_hand != null) _hand!},
            onSelectionChanged: (v) =>
                setState(() => _hand = v.isEmpty ? null : v.first),
          ),
        ),
        const SizedBox(height: 12),
      ],
      TextField(
        controller: _greeting,
        maxLength: max,
        decoration: InputDecoration(
          labelText: '덕담',
          hintText: phrases.isEmpty ? null : '고르거나 직접 입력',
          floatingLabelBehavior: FloatingLabelBehavior.always,
          border: const OutlineInputBorder(),
          errorText: _refusal,
          errorMaxLines: 3,
        ),
      ),
      if (phrases.isNotEmpty)
        Wrap(spacing: 8, children: [
          for (final phrase in phrases)
            ActionChip(
              label: Text(phrase, style: theme.textTheme.bodySmall),
              onPressed: () => setState(() => _greeting.text = phrase),
            ),
        ]),
      const SizedBox(height: 8),
      SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _busy || (rps && _hand == null) ? null : _attend,
          child: const Text('출석하기'),
        ),
      ),
    ];
  }

  Widget _calendarCard(Map<String, dynamic> calendar) {
    final theme = Theme.of(context);
    final weeks = ((calendar['weeks'] as List?) ?? const []).cast<List>();
    void go(Object? month) {
      if (month is! String) return;
      _month = month;
      _load();
    }

    Widget cell(Map day) {
      final number = (day['day'] as num?)?.toInt() ?? 0;
      if (number == 0) return const Expanded(child: SizedBox(height: 36));
      final attended = day['attended'] == true;
      final today = day['today'] == true;
      final listed = day['date'] == _view?['listDate'];
      return Expanded(
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            _date = day['date'] as String?;
            _load();
          },
          child: Container(
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: attended ? theme.colorScheme.primary : null,
              border: today || listed
                  ? Border.all(
                      color: today
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outline,
                      width: today ? 2 : 1)
                  : null,
            ),
            child: Text('$number',
                style: TextStyle(
                    color: attended ? theme.colorScheme.onPrimary : null,
                    fontWeight: today ? FontWeight.bold : null)),
          ),
        ),
      );
    }

    return _card(
      '${calendar['title'] ?? ''}',
      [
        Row(children: [
          for (final name in const ['일', '월', '화', '수', '목', '금', '토'])
            Expanded(
                child: Center(
                    child: Text(name, style: theme.textTheme.bodySmall))),
        ]),
        const SizedBox(height: 4),
        for (final week in weeks)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [for (final day in week) cell(day as Map)]),
          ),
        if (widget.session.signedIn)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('색칠한 날이 내가 출석한 날입니다. 날짜를 누르면 그날 출석 목록을 봅니다.',
                style: theme.textTheme.bodySmall),
          ),
      ],
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: '이전 달',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_left),
            onPressed: calendar['previous'] == null
                ? null
                : () => go(calendar['previous'])),
        IconButton(
            tooltip: '다음 달',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.chevron_right),
            onPressed:
                calendar['next'] == null ? null : () => go(calendar['next'])),
      ]),
    );
  }

  Widget _rulesCard(Map<String, dynamic> game) {
    final rules = ((game['rules'] as List?) ?? const []).cast<String>();
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        title: const Text('출석체크 방법'),
        shape: const Border(),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final rule in rules)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(rule),
            ),
        ],
      ),
    );
  }

  Widget _rankingCard(Map<String, dynamic>? ranking) {
    final rows =
        ((ranking?['rows'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return _card('${ranking?['title'] ?? '명예의 전당'}', [
      if (rows.isEmpty) const Text('아직 순위가 없습니다.'),
      for (final row in rows)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            PlaceMark((row['rank'] as num?)?.toInt() ?? 0),
            const SizedBox(width: 10),
            Expanded(
                child: Text('${row['nickname']}',
                    overflow: TextOverflow.ellipsis,
                    style: PlaceMark.medal((row['rank'] as num?)?.toInt() ?? 0)
                        ? const TextStyle(fontWeight: FontWeight.w700)
                        : null)),
            Text(
                row['run'] != null
                    ? '${row['run']}'
                    : '${row['points']}점   ${row['days']}일',
                style: ArticleTile.metaStyle(context)),
          ]),
        ),
    ]);
  }

  List<Widget> _greetings(Map<String, dynamic> view) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final page = (view['page'] as num?)?.toInt() ?? 1;
    final pages = (view['totalPages'] as num?)?.toInt() ?? 1;
    return [
      Text('${view['listDay']} 출석 ${view['total'] ?? 0}명',
          style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      if (_rows.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text('아직 출석한 회원이 없습니다.'),
        ),
      for (final row in _rows) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
            child: Text('${row['arrivalRank']}', style: small),
          ),
          title: Text('${row['greeting'] ?? ''}'),
          subtitle: Text(
              [
                '${row['nickname']}',
                '${row['time']}',
                if ('${row['note'] ?? ''}'.isNotEmpty) '${row['note']}',
              ].join('   '),
              style: small),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(
                '+${row['points']}'
                '${row['badge'] == null ? '' : ' ${row['badge']}'}',
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: theme.colorScheme.primary)),
            if (row['mine'] == true)
              IconButton(
                tooltip: '삭제',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(row),
              ),
          ]),
        ),
        const Divider(height: 1),
      ],
      if (page < pages)
        TextButton(
            onPressed: () => _load(page: page + 1), child: const Text('더 보기')),
    ];
  }
}

/// 나와 사이트가 낸 손을 나란히.
class _HandsRow extends StatelessWidget {
  const _HandsRow({required this.mine, required this.site, this.nickname});

  final String mine;
  final String site;
  final String? nickname;

  @override
  Widget build(BuildContext context) {
    final small = ArticleTile.metaStyle(context);
    Widget hand(String whose, String symbol) => Column(children: [
          Text(whose,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
          const SizedBox(height: 4),
          Text(symbol, style: const TextStyle(fontSize: 40, height: 1.2)),
        ]);
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox(width: 96, child: hand(nickname ?? '나', mine)),
        Text('vs', style: small),
        SizedBox(width: 96, child: hand('사이트', site)),
      ]),
    );
  }
}
