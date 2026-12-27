import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_screen.dart';
import '../board/feed_row.dart';
import '../board/read_mark.dart';
import '../board/relist.dart';
import '../widgets/confirm.dart';
import '../widgets/faint_color.dart';
import '../widgets/paged_list.dart';
import '../widgets/pick_chips.dart';
import '../widgets/search_row.dart';
import '../widgets/toast.dart';

/// 내 글, 내 댓글, 스크랩. 거래 상태가 있는 글(중고장터)이 있으면 내 글을 게시판과 상태로 거르고,
/// 끝난 글을 다시 올릴 수 있습니다. 누르면 그 글(댓글이면 그 자리)을 엽니다. 스크랩은 제목으로 찾고 지울 수 있습니다.
class MyActivityScreen extends StatefulWidget {
  const MyActivityScreen({super.key, required this.session, this.initial = 0});

  final Session session;

  /// 처음 보일 탭: 0 내 글, 1 내 댓글, 2 스크랩.
  final int initial;

  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen>
    with SingleTickerProviderStateMixin {
  static const _tabs = [
    ('articles', '내 글', '쓴 글이 없습니다.'),
    ('comments', '내 댓글', '쓴 댓글이 없습니다.'),
    ('scraps', '스크랩', '스크랩한 글이 없습니다.'),
  ];
  late final _tab = TabController(
      length: _tabs.length, initialIndex: widget.initial, vsync: this)
    ..addListener(() => setState(() {}));

  /// 검색은 스크랩에서만 합니다.
  bool get _canSearch => _tabs[_tab.index].$1 == 'scraps';

  final _scraps = GlobalKey<PagedListState<Map<String, dynamic>>>();
  final _articles = GlobalKey<PagedListState<Map<String, dynamic>>>();

  /// 내 글이 있는 게시판과 고른 게시판 글의 상태별 수. 거래 상태가 있는 글을 볼 때까지 거르기는 없습니다.
  List<Map<String, dynamic>> _boards = const [];
  List<Map<String, dynamic>> _states = const [];
  bool _hasStates = false;
  int? _board;
  String? _state;

  final _search = TextEditingController();
  bool _searching = false;
  String _q = '';

  @override
  void dispose() {
    _tab.dispose();
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    setState(() => _searching = false);
    if (_q.isNotEmpty) _find();
  }

  void _find() {
    setState(() => _q = _search.text.trim());
    _scraps.currentState?.refresh();
  }

  Future<PageData<Map<String, dynamic>>> _load(String kind, int page) async {
    final json = await widget.session.api
        .get(Uri(path: '/api/v1/me/$kind', queryParameters: {
      'page': '$page',
      if (kind == 'scraps' && _q.isNotEmpty) 'q': _q,
      if (kind == 'articles' && _board != null) 'board': '$_board',
      if (kind == 'articles' && _state != null) 'state': _state!,
    }).toString());
    final data = pageOf(json);
    if (kind == 'articles' && mounted) {
      setState(() {
        _boards = ((json['tabs'] as List?) ?? const []).cast();
        _states = ((json['states'] as List?) ?? const []).cast();
        _hasStates =
            _hasStates || data.items.any((row) => row['state'] != null);
      });
    }
    return data;
  }

  void _pickBoard(int? board) {
    _board = board;
    _state = null;
    _articles.currentState?.refresh();
  }

  void _pickState(String? state) {
    _state = state;
    _articles.currentState?.refresh();
  }

  Widget? get _filters => !_hasStates
      ? null
      : Column(children: [
          const SizedBox(height: 8),
          PickChips<int>(
            choices: [
              (null, '전체'),
              for (final each in _boards)
                (
                  (each['boardId'] as num).toInt(),
                  '${each['name']} ${each['count']}'
                ),
            ],
            picked: _board,
            onPick: _pickBoard,
          ),
          if (_states.isNotEmpty)
            PickChips<String>(
              choices: [
                (null, '모두'),
                for (final each in _states)
                  ('${each['key']}', '${each['label']} ${each['count']}'),
              ],
              picked: _state,
              onPick: _pickState,
            ),
        ]);

  Future<void> _relist(Map<String, dynamic> row) async {
    final done = await openRelist(context, widget.session,
        boardCode: '${row['boardCode']}',
        boardName: '${row['boardName'] ?? ''}',
        articleId: (row['articleId'] as num).toInt());
    if (done) await _articles.currentState?.renew();
  }

  Future<void> _unscrap(Map<String, dynamic> row) async {
    if (!await confirm(context, '이 스크랩을 삭제할까요?')) return;
    try {
      await widget.session.api.delete('/api/v1/me/scraps/${row['scrapId']}');
      _scraps.currentState?.remove(row);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final searching = _searching && _canSearch;
    return Scaffold(
      appBar: AppBar(
        title: const Text('내 활동'),
        actions: [
          if (_canSearch)
            SearchToggle(
              open: _searching,
              onPressed: () => _searching
                  ? _closeSearch()
                  : setState(() => _searching = true),
            ),
        ],
        bottom: PreferredSize(
          preferredSize:
              Size.fromHeight(48 + (searching ? SearchRow.height : 0)),
          child: Column(children: [
            if (searching)
              SearchRow(controller: _search, hint: '글 제목', onFind: _find),
            TabBar(
                controller: _tab,
                tabs: [for (final tab in _tabs) Tab(text: tab.$2)]),
          ]),
        ),
      ),
      body: TabBarView(controller: _tab, children: [
        for (final tab in _tabs)
          PagedList<Map<String, dynamic>>(
            key: switch (tab.$1) {
              'scraps' => _scraps,
              'articles' => _articles,
              _ => null,
            },
            header: tab.$1 == 'articles' ? _filters : null,
            lines: false,
            edited: widget.session.edited,
            emptyText:
                tab.$1 == 'scraps' && _q.isNotEmpty ? '찾는 스크랩이 없습니다.' : tab.$3,
            load: (page) => _load(tab.$1, page),
            itemBuilder: (context, row) {
              return _ActivityRow(
                session: widget.session,
                row: row,
                onRelist: row['relist'] == true ? () => _relist(row) : null,
                onUnscrap: row['scrapId'] != null ? () => _unscrap(row) : null,
              );
            },
          ),
      ]),
    );
  }
}

/// 한 줄: 글 제목과 작은 게시판 이름, 오른쪽에 날짜. 내 댓글은 그 아래에 들여 쓴 댓글.
class _ActivityRow extends StatelessWidget {
  const _ActivityRow(
      {required this.session,
      required this.row,
      this.onRelist,
      this.onUnscrap});

  final Session session;
  final Map<String, dynamic> row;
  final VoidCallback? onRelist;
  final VoidCallback? onUnscrap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = ArticleTile.metaStyle(context);
    final text = row['text'] as String?;
    final article = (row['articleId'] as num).toInt();
    final comments = (row['comments'] as num?)?.toInt() ?? 0;
    return InkWell(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ArticleScreen(
            session: session,
            boardCode: '${row['boardCode']}',
            boardName: '${row['boardName'] ?? ''}',
            articleId: article,
            commentId: (row['commentId'] as num?)?.toInt()),
      )),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, onUnscrap == null ? 16 : 4, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: text == null ? 44 : 36),
            child: Row(children: [
              if (row['state'] case final Map<String, dynamic> state)
                Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _StateMark(state)),
              Expanded(
                  child: Row(children: [
                Flexible(
                  child: ReadBuilder(
                    reads: session.reads,
                    post: article,
                    builder: (context, read) => Text('${row['title'] ?? ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: postTitleStyle(
                            context, PostHeading.textStyle(context),
                            read: read != null && text == null)),
                  ),
                ),
                if (text == null)
                  CommentCount(comments, style: theme.textTheme.bodySmall),
                const SizedBox(width: 8),
                Text('${row['boardName'] ?? ''}', style: small),
              ])),
              const SizedBox(width: 8),
              Text('${row['date'] ?? ''}',
                  style: small?.copyWith(color: faintTextColor(context))),
              if (onUnscrap != null)
                IconButton(
                  tooltip: '삭제',
                  icon: Icon(Icons.delete_outline,
                      size: 20, color: faintColor(context)),
                  onPressed: onUnscrap,
                ),
            ]),
          ),
          if (text != null)
            Padding(
              padding: const EdgeInsets.only(left: 16, bottom: 10),
              child: Text(text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          if (onRelist != null)
            TextButton(onPressed: onRelist, child: const Text('다시 올리기')),
        ]),
      ),
    );
  }
}

/// 내 글의 거래 상태(판매중, 보류, 완료·미판매). 색은 웹과 같습니다.
class _StateMark extends StatelessWidget {
  const _StateMark(this.state);

  final Map<String, dynamic> state;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final (back, ink) = switch (state['tone']) {
      'OPEN' when dark => (const Color(0xFF064E3B), const Color(0xFFA7F3D0)),
      'OPEN' => (const Color(0xFFECFDF5), const Color(0xFF047857)),
      'PAUSED' when dark => (const Color(0xFF78350F), const Color(0xFFFDE68A)),
      'PAUSED' => (const Color(0xFFFFFBEB), const Color(0xFF92400E)),
      _ => (colors.surfaceContainerHighest, colors.onSurfaceVariant),
    };
    return Container(
      constraints: const BoxConstraints(minWidth: 52),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration:
          BoxDecoration(color: back, borderRadius: BorderRadius.circular(4)),
      child: Text('${state['text']}',
          textAlign: TextAlign.center,
          style:
              TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink)),
    );
  }
}
