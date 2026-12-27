import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/feed_row.dart';
import '../member/member_models.dart';
import '../member/member_name.dart';
import '../widgets/open_failure.dart';
import '../widgets/place_mark.dart';
import '../widgets/shown_values.dart';

/// 회원순위: 지난주·지난달의 포인트, 게시글, 댓글 순위를 탭으로 나눠 봅니다(동점은 같은 순위).
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key, required this.session});

  final Session session;

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  String _period = 'week';
  late Future<dynamic> _ranking = _load();

  Future<dynamic> _load() =>
      widget.session.api.get('/api/v1/rankings?period=$_period');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('회원순위')),
      body: Column(children: [
        FutureBuilder<dynamic>(
          future: _ranking,
          builder: (context, snap) => _head(snap.data as Map<String, dynamic>?),
        ),
        Expanded(
          child: FutureBuilder<dynamic>(
            future: _ranking,
            builder: (context, snap) {
              final json = snap.data as Map<String, dynamic>?;
              if (json == null) {
                return LoadingBody.of(snap,
                    onRetry: () => setState(() {
                          _ranking = _load()..ignore();
                        }));
              }
              if (json['from'] == null) {
                return const Center(child: Text('아직 집계한 순위가 없습니다.'));
              }
              final boards = ((json['boards'] as List?) ?? const [])
                  .cast<Map<String, dynamic>>();
              return DefaultTabController(
                length: boards.length,
                child: Column(children: [
                  TabBar(tabs: [
                    for (final board in boards)
                      Tab(text: '${board['label'] ?? ''}'),
                  ]),
                  Expanded(
                    // 기간을 바꾸는 동안에도 탭은 그대로 두어 보던 순위가 이어집니다.
                    child: snap.connectionState != ConnectionState.done
                        ? const Center(child: CircularProgressIndicator())
                        : TabBarView(children: [
                            for (final board in boards) _places(theme, board),
                          ]),
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }

  /// "2026-11-01"을 "11월 1일"로.
  static String _day(Object? date) {
    final day = DateTime.tryParse('$date');
    return day == null ? '$date' : '${day.month}월 ${day.day}일';
  }

  /// 맨 위 줄: 센 날들과 지난주·지난달 고르기.
  Widget _head(Map<String, dynamic>? json) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Row(children: [
          Expanded(
            child: Text(
                json?['from'] == null
                    ? ''
                    : '${_day(json!['from'])} ~ ${_day(json['to'])}',
                style: ArticleTile.metaStyle(context)),
          ),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'week', label: Text('지난주')),
              ButtonSegment(value: 'month', label: Text('지난달')),
            ],
            selected: {_period},
            onSelectionChanged: (v) => setState(() {
              _period = v.first;
              _ranking = _load();
            }),
          ),
        ]),
      );

  Widget _places(ThemeData theme, Map<String, dynamic> board) {
    final places =
        ((board['places'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return ListView(children: [
      if (places.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text('순위가 없습니다.', textAlign: TextAlign.center),
        ),
      for (final (i, place) in places.indexed)
        i == 0 ? _first(theme, board, place) : _place(theme, board, place),
      const SizedBox(height: 8),
    ]);
  }

  Widget _name(Map<String, dynamic> place, {bool strong = false}) => Align(
        alignment: Alignment.centerLeft,
        child: MemberName(_member(place),
            api: widget.session.api,
            signedIn: widget.session.signedIn,
            session: widget.session,
            style:
                strong ? const TextStyle(fontWeight: FontWeight.w700) : null),
      );

  static Author _member(Map<String, dynamic> place, {bool icon = true}) =>
      Author(
          name: '${place['name'] ?? ''}',
          key: place['key'] as String?,
          icon: icon ? place['icon'] as String? : null);

  /// 맨 위 한 명은 크게: 아이콘(없으면 첫 글자), 무슨 순위의 몇 위인지, 이름과 수.
  Widget _first(
      ThemeData theme, Map<String, dynamic> board, Map<String, dynamic> place) {
    final colors = theme.colorScheme;
    final name = '${place['name'] ?? ''}';
    final letter = Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(4)),
      child: Text(name.isEmpty ? '' : name.characters.first,
          style: theme.textTheme.titleMedium
              ?.copyWith(color: colors.onPrimaryContainer)),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [ArticleTile.faintTone(context), colors.surface]),
        border: Border(bottom: BorderSide(color: colors.surfaceContainerHigh)),
      ),
      child: Row(children: [
        ExcludeSemantics(
          child: Stack(clipBehavior: Clip.none, children: [
            place['icon'] == null
                ? letter
                : ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 88),
                    child: Image.network(
                        widget.session.api.resolve('${place['icon']}'),
                        height: 48,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => letter),
                  ),
            Positioned(
                right: -7,
                bottom: -6,
                child: PlaceMark((place['rank'] as num).toInt(), round: true)),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${board['label'] ?? ''} ${place['rank']}위',
                style: ArticleTile.metaStyle(context)),
            const SizedBox(height: 2),
            _name({...place, 'icon': null}, strong: true),
          ]),
        ),
        Text('${commas(place['score'] as num)}${board['unit'] ?? ''}',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: colors.primary, fontWeight: FontWeight.w700)),
      ]),
    );
  }

  Widget _place(
      ThemeData theme, Map<String, dynamic> board, Map<String, dynamic> place) {
    final rank = (place['rank'] as num).toInt();
    final medal = PlaceMark.medal(rank);
    return Container(
      // 내 줄은 옅은 바탕으로 찾기 쉽게.
      color: place['name'] == widget.session.nickname
          ? ArticleTile.faintTone(context)
          : null,
      constraints: const BoxConstraints(minHeight: 38),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(children: [
        PlaceMark(rank),
        const SizedBox(width: 10),
        Expanded(child: _name(place, strong: medal)),
        Text('${commas(place['score'] as num)}${board['unit'] ?? ''}',
            style: theme.textTheme.bodyMedium?.copyWith(
                color: medal ? null : theme.colorScheme.onSurfaceVariant,
                fontWeight: medal ? FontWeight.w700 : null)),
      ]),
    );
  }
}
