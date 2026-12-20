import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/member_name.dart';
import 'article_screen.dart';
import 'article_write_screen.dart';

/// 게시판의 글 목록. 아래로 스크롤하면 다음 페이지를 불러옵니다.
class ArticleListScreen extends StatefulWidget {
  const ArticleListScreen(
      {super.key, required this.session, required this.board});

  final Session session;
  final BoardItem board;

  @override
  State<ArticleListScreen> createState() => _ArticleListScreenState();
}

class _ArticleListScreenState extends State<ArticleListScreen> {
  final _rows = <ArticleRow>[];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;
  Object? _error;
  BoardInfo _info = const BoardInfo();

  @override
  void initState() {
    super.initState();
    _more();
    _loadInfo();
    widget.session.addListener(_loadInfo);
  }

  @override
  void dispose() {
    widget.session.removeListener(_loadInfo);
    super.dispose();
  }

  /// 내 권한(글쓰기 버튼을 보일지). 로그인 상태가 바뀌면 다시 불러옵니다.
  Future<void> _loadInfo() async {
    final info = await BoardInfo.load(widget.session.api, widget.board.code);
    if (mounted) setState(() => _info = info);
  }

  Future<void> _open(int id) async {
    final deleted = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ArticleScreen(
          session: widget.session,
          boardCode: widget.board.code,
          articleId: id,
          board: _info),
    ));
    if (deleted == true && mounted) await _refresh();
  }

  Future<void> _write() async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => ArticleWriteScreen(
          session: widget.session,
          boardCode: widget.board.code,
          board: _info),
    ));
    if (id == null || !mounted) return;
    await _refresh();
    if (mounted) await _open(id);
  }

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    setState(() => _loading = true);
    try {
      final json = await widget.session.api.get(
              '/api/v1/boards/${widget.board.code}/articles?page=${_page + 1}')
          as Map<String, dynamic>;
      setState(() {
        if (_page == 0) {
          _rows.addAll(((json['notices'] as List?) ?? const []).map(
              (r) => ArticleRow.from(r as Map<String, dynamic>, notice: true)));
        }
        _rows.addAll(((json['rows'] as List?) ?? const [])
            .map((r) => ArticleRow.from(r as Map<String, dynamic>)));
        _page = (json['page'] as num?)?.toInt() ?? _page + 1;
        _totalPages = (json['totalPages'] as num?)?.toInt() ?? _page;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _rows.clear();
      _page = 0;
      _totalPages = 1;
    });
    await _more();
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.session.api;
    final small = Theme.of(context).textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: Text(widget.board.name)),
      floatingActionButton: widget.session.signedIn && _info.canWrite
          ? FloatingActionButton(
              tooltip: '글쓰기',
              onPressed: _write,
              child: const Icon(Icons.edit),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 400) _more();
            return false;
          },
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: _rows.length + 1,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              if (i == _rows.length) {
                if (_error != null) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('$_error', textAlign: TextAlign.center),
                  );
                }
                if (_loading) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                return _rows.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('글이 없습니다.', textAlign: TextAlign.center),
                      )
                    : const SizedBox(height: 24);
              }
              final row = _rows[i];
              return ListTile(
                contentPadding: EdgeInsets.only(
                    left: 16.0 + 12 * row.depth.clamp(0, 4), right: 16),
                leading: row.notice ? const Icon(Icons.campaign) : null,
                title: Text(
                  row.comments > 0
                      ? '${row.title} [${row.comments}]'
                      : row.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Row(children: [
                  Flexible(
                      child: MemberName(row.author,
                          api: api,
                          signedIn: widget.session.signedIn,
                          style: small)),
                  Text(' · ${row.date}', style: small),
                ]),
                onTap: () => _open(row.id),
              );
            },
          ),
        ),
      ),
    );
  }
}
