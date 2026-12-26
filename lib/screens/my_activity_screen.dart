import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';
import '../widgets/search_row.dart';
import 'article_screen.dart';

/// 내 글, 내 댓글, 스크랩. 누르면 그 글(댓글이면 그 자리)을 엽니다. 스크랩은 제목으로 찾고 지울 수 있습니다.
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

  Future<void> _unscrap(Map<String, dynamic> row) async {
    try {
      await widget.session.api.delete('/api/v1/me/scraps/${row['scrapId']}');
      _scraps.currentState?.remove(row);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.session.api;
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
            key: tab.$1 == 'scraps' ? _scraps : null,
            edited: widget.session.edited,
            emptyText:
                tab.$1 == 'scraps' && _q.isNotEmpty ? '찾는 스크랩이 없습니다.' : tab.$3,
            load: (page) async => pageOf(await api
                .get(Uri(path: '/api/v1/me/${tab.$1}', queryParameters: {
              'page': '$page',
              if (tab.$1 == 'scraps' && _q.isNotEmpty) 'q': _q,
            }).toString())),
            itemBuilder: (context, row) {
              final text = row['text'] as String?;
              return ListTile(
                title: Text(
                  text ?? '${row['title'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${row['boardName'] ?? ''} · ${row['date'] ?? ''}'
                  '${text != null ? ' · ${row['title'] ?? ''}' : ' · 댓글 ${row['comments'] ?? 0}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: row['scrapId'] != null
                    ? IconButton(
                        tooltip: '삭제',
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => _unscrap(row),
                      )
                    : null,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => ArticleScreen(
                      session: widget.session,
                      boardCode: '${row['boardCode']}',
                      boardName: '${row['boardName'] ?? ''}',
                      articleId: (row['articleId'] as num).toInt(),
                      commentId: (row['commentId'] as num?)?.toInt()),
                )),
              );
            },
          ),
      ]),
    );
  }
}
