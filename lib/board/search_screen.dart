import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';
import '../widgets/search_row.dart';
import 'article_screen.dart';

/// 통합 검색: 읽을 수 있는 모든 게시판에서 제목·내용·댓글을 찾습니다.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.session, this.query = ''});

  /// 처음부터 찾을 검색어(없으면 검색창만).
  final String query;

  final Session session;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _input = TextEditingController(text: widget.query);
  late String _query = widget.query.trim();
  String _sort = 'RELEVANCE';
  int? _board;

  /// 첫 페이지에서 받은 것: 게시판별 수, 전체 수, 검색하지 않은 까닭.
  List<Map<String, dynamic>> _tabs = const [];
  String _total = '';

  /// 검색이 사이트가 정한 최대 수에서 멈췄으면 그 수, 아니면 0.
  int _stoppedAt = 0;
  String? _refusal;
  late final Future<List<String>> _popular = _loadPopular();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<List<String>> _loadPopular() async {
    try {
      final json = await widget.session.api.get('/api/v1/search/popular')
          as Map<String, dynamic>;
      return ((json['keywords'] as List?) ?? const []).cast<String>();
    } catch (_) {
      return const [];
    }
  }

  void _search(String words) {
    final query = words.trim();
    _input.text = query;
    setState(() {
      _query = query;
      _board = null;
      _tabs = const [];
      _total = '';
      _stoppedAt = 0;
      _refusal = null;
    });
  }

  Future<PageData<Map<String, dynamic>>> _load(int page) async {
    final asked = (_query, _board, _sort);
    final json = await widget.session.api.get('/api/v1/search?q='
        '${Uri.encodeQueryComponent(_query)}&sort=$_sort&page=$page'
        '${_board == null ? '' : '&board=$_board'}') as Map<String, dynamic>;
    // 그사이 다른 말로 찾았으면 늦게 온 답으로 덮지 않습니다.
    if (mounted && asked == (_query, _board, _sort)) {
      setState(() {
        _stoppedAt = stoppedAt(json);
        _total = '${json['total'] ?? 0}${json['capped'] == true ? '+' : ''}';
        if (page > 1) return;
        _tabs =
            ((json['tabs'] as List?) ?? const []).cast<Map<String, dynamic>>();
        _refusal = json['refusal'] as String?;
      });
    }
    return pageOf(json, rows: 'results');
  }

  /// 찾은 낱말을 굵게 칠한 글(서버가 나눠 준 조각).
  Widget _marked(Object? parts, TextStyle? style, {int maxLines = 2}) {
    final theme = Theme.of(context);
    return Text.rich(
      TextSpan(children: [
        for (final part in ((parts as List?) ?? const []).cast<Map>())
          TextSpan(
            text: '${part['text'] ?? ''}',
            style: part['match'] == true
                ? TextStyle(
                    fontWeight: FontWeight.bold,
                    backgroundColor: theme.colorScheme.primaryContainer)
                : null,
          ),
      ]),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          controller: _input,
          autofocus: widget.query.isEmpty,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
              hintText: '전체 게시판에서 검색', border: InputBorder.none),
          onSubmitted: _search,
        ),
        actions: [
          IconButton(
            tooltip: '검색',
            icon: const Icon(Icons.search),
            onPressed: () => _search(_input.text),
          ),
        ],
      ),
      body: _query.isEmpty ? _popularList(theme) : _results(theme, small),
    );
  }

  Widget _popularList(ThemeData theme) => FutureBuilder<List<String>>(
        future: _popular,
        builder: (context, snap) {
          final words = snap.data ?? const <String>[];
          return ListView(padding: const EdgeInsets.all(16), children: [
            Text(
                '${widget.session.minSearchWordLength}글자 이상인 낱말을 하나는 넣어 주세요. '
                '띄어 쓴 낱말이 모두 든 글을 찾습니다.',
                style: theme.textTheme.bodySmall),
            if (words.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text('인기 검색어', style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final word in words)
                  ActionChip(label: Text(word), onPressed: () => _search(word)),
              ]),
            ],
          ]);
        },
      );

  Widget _results(ThemeData theme, TextStyle? small) =>
      PagedList<Map<String, dynamic>>(
        key: ValueKey('$_query|$_board|$_sort'),
        edited: widget.session.edited,
        emptyText: _refusal ?? '찾은 글이 없습니다.',
        load: _load,
        footer: _stoppedAt > 0 ? SearchStopped(_stoppedAt) : null,
        header: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(children: [
              Expanded(
                  child: Text(_total.isEmpty ? '' : '결과 $_total개',
                      style: theme.textTheme.titleSmall)),
              SegmentedButton<String>(
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                segments: const [
                  ButtonSegment(value: 'RELEVANCE', label: Text('정확도')),
                  ButtonSegment(value: 'RECENT', label: Text('최신')),
                ],
                selected: {_sort},
                onSelectionChanged: (v) => setState(() => _sort = v.first),
              ),
            ]),
          ),
          if (_tabs.length > 1)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(children: [
                ChoiceChip(
                  label: const Text('전체'),
                  showCheckmark: false,
                  selected: _board == null,
                  onSelected: (_) => setState(() => _board = null),
                ),
                for (final tab in _tabs)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text('${tab['name']} ${tab['count']}'
                          '${tab['capped'] == true ? '+' : ''}'),
                      showCheckmark: false,
                      selected: _board == (tab['boardId'] as num?)?.toInt(),
                      onSelected: (_) => setState(
                          () => _board = (tab['boardId'] as num?)?.toInt()),
                    ),
                  ),
              ]),
            ),
          const Divider(height: 1),
        ]),
        itemBuilder: (context, row) => ListTile(
          title: _marked(row['title'], null),
          subtitle:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (((row['snippet'] as List?) ?? const []).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 2),
                child: _marked(row['snippet'], theme.textTheme.bodyMedium),
              ),
            Text(
                '${row['boardName']} · ${row['author']} · ${row['date']}'
                '${row['inComments'] == true ? ' · 댓글에서 찾음' : ''}',
                style: small),
          ]),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => ArticleScreen(
                session: widget.session,
                boardCode: row['boardCode'] as String,
                boardName: (row['boardName'] as String?) ?? '',
                articleId: (row['id'] as num).toInt()),
          )),
        ),
      );
}
