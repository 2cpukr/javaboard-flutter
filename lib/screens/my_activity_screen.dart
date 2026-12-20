import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';
import 'article_screen.dart';

/// 내 글, 내 댓글, 스크랩. 누르면 그 글을 엽니다. 스크랩은 제목으로 찾고 지울 수 있습니다.
class MyActivityScreen extends StatefulWidget {
  const MyActivityScreen({super.key, required this.session, this.initial = 0});

  final Session session;

  /// 처음 보일 탭: 0 내 글, 1 내 댓글, 2 스크랩.
  final int initial;

  @override
  State<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends State<MyActivityScreen> {
  static const _tabs = [
    ('articles', '내 글', '쓴 글이 없습니다.'),
    ('comments', '내 댓글', '쓴 댓글이 없습니다.'),
    ('scraps', '스크랩', '스크랩한 글이 없습니다.'),
  ];
  final _scraps = GlobalKey<PagedListState<Map<String, dynamic>>>();
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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
    return DefaultTabController(
      length: _tabs.length,
      initialIndex: widget.initial,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('내 활동'),
          bottom: TabBar(tabs: [for (final tab in _tabs) Tab(text: tab.$2)]),
        ),
        body: TabBarView(children: [
          for (final tab in _tabs)
            PagedList<Map<String, dynamic>>(
              key: tab.$1 == 'scraps' ? _scraps : null,
              emptyText: tab.$1 == 'scraps' && _q.isNotEmpty
                  ? '찾는 스크랩이 없습니다.'
                  : tab.$3,
              header: tab.$1 == 'scraps'
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _find(),
                        decoration: InputDecoration(
                          hintText: '스크랩한 글 제목 찾기',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _q.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: '검색 지우기',
                                  icon: const Icon(Icons.close),
                                  onPressed: () {
                                    _search.clear();
                                    _find();
                                  },
                                ),
                        ),
                      ),
                    )
                  : null,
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
                          tooltip: '스크랩 지우기',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () => _unscrap(row),
                        )
                      : null,
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ArticleScreen(
                        session: widget.session,
                        boardCode: '${row['boardCode']}',
                        articleId: (row['articleId'] as num).toInt()),
                  )),
                );
              },
            ),
        ]),
      ),
    );
  }
}
