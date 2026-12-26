import 'package:flutter/material.dart';

import '../just_edited.dart';
import 'open_failure.dart';

/// 서버가 준 한 페이지: 줄 목록과 지금·전체 페이지.
typedef PageData<T> = ({List<T> items, int page, int totalPages});

/// 아래로 스크롤하면 다음 페이지를 불러오는 목록. 당기면 새로 고칩니다.
/// 쪽지함·내 글·포인트 내역처럼 "새것부터, 더 불러오기" 화면이 함께 씁니다.
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.load,
    required this.itemBuilder,
    required this.emptyText,
    this.header,
    this.footer,
    this.edited,
  });

  /// [page](1부터)를 불러옵니다.
  final Future<PageData<T>> Function(int page) load;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyText;

  /// 목록 맨 위에 두는 것(잔액, 안내 등).
  final Widget? header;

  /// 끝까지 불러온 목록의 맨 아래에 두는 것(보관 기간 안내 등).
  final Widget? footer;

  /// 글이나 댓글 목록이면: 이 앱에서 고친 글의 제목과 댓글을 그 줄에서 바꿉니다.
  final JustEdited? edited;

  @override
  State<PagedList<T>> createState() => PagedListState<T>();
}

class PagedListState<T> extends State<PagedList<T>> {
  final _items = <T>[];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;

  /// 처음부터 다시 불러올 때마다 1씩 늘립니다. 그 전에 물은 답은 버립니다.
  int _turn = 0;
  Object? _error;

  /// 지금까지 불러온 줄("모두 고르기" 등).
  List<T> get items => List.unmodifiable(_items);

  @override
  void initState() {
    super.initState();
    widget.edited?.addListener(_edited);
    _more();
  }

  @override
  void dispose() {
    widget.edited?.removeListener(_edited);
    super.dispose();
  }

  void _edited() => setState(
      () => widget.edited!.renewJson(_items.cast<Map<String, dynamic>>()));

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    final turn = _turn;
    bool current() => mounted && turn == _turn;
    setState(() => _loading = true);
    try {
      final data = await widget.load(_page + 1);
      if (!current()) return;
      setState(() {
        // 더 있는 줄 알고 물었는데 앞의 쪽을 다시 주면 끝입니다.
        if (data.page <= _page) {
          _totalPages = _page;
          return;
        }
        _items.addAll(data.items);
        _page = data.page;
        _totalPages = data.totalPages;
        _error = null;
      });
    } catch (e) {
      if (current()) setState(() => _error = e);
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  /// 처음부터 다시 불러옵니다.
  Future<void> refresh() async {
    setState(() {
      _turn++;
      _loading = false;
      _error = null;
      _items.clear();
      _page = 0;
      _totalPages = 1;
    });
    await _more();
  }

  /// 지금까지 불러온 쪽을 다시 받아 한 번에 바꿉니다. 목록이 비었다 차지 않아 보던 자리가 그대로입니다
  /// (한 줄을 읽고 돌아왔을 때, 탭을 다시 열었을 때). 받지 못하면 보던 것을 그대로 둡니다.
  Future<void> renew() async {
    if (_page == 0) return _loading ? null : refresh();
    final turn = ++_turn;
    _loading = false;
    final items = <T>[];
    var page = 0;
    var totalPages = 1;
    try {
      do {
        final data = await widget.load(page + 1);
        if (!mounted || turn != _turn) return;
        items.addAll(data.items);
        page = data.page;
        totalPages = data.totalPages;
      } while (page < _page && page < totalPages);
    } catch (_) {
      return;
    }
    setState(() {
      _items
        ..clear()
        ..addAll(items);
      _page = page;
      _totalPages = totalPages;
      _error = null;
    });
  }

  /// 서버에 다시 묻지 않고 한 줄을 뺍니다(지운 뒤).
  void remove(T item) => setState(() => _items.remove(item));

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final offset = header == null ? 0 : 1;
    return RefreshIndicator(
      onRefresh: refresh,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400) _more();
          return false;
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _items.length + 1 + offset,
          separatorBuilder: (_, i) =>
              i < offset ? const SizedBox.shrink() : const Divider(height: 1),
          itemBuilder: (context, i) {
            if (i < offset) return header!;
            final index = i - offset;
            if (index < _items.length) {
              return widget.itemBuilder(context, _items[index]);
            }
            if (_loading) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_error != null) return OpenFailure(_error!, onRetry: _more);
            final footer = _page >= _totalPages ? widget.footer : null;
            return Column(children: [
              if (_items.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(widget.emptyText, textAlign: TextAlign.center),
                ),
              footer ?? const SizedBox(height: 24),
            ]);
          },
        ),
      ),
    );
  }
}

/// 불러올 수 있는 쪽 수. 검색은 결과를 어느 만큼까지만 세므로(capped), 그 끝에서 다음 쪽을 물으면
/// 서버가 이어서 찾습니다. 사이트가 정한 최대 수에서 멈춘 검색([stoppedAt])은 거기가 끝입니다.
int totalPagesOf(Map json) {
  final page = (json['page'] as num?)?.toInt() ?? 1;
  final total = (json['totalPages'] as num?)?.toInt() ?? page;
  final goesOn = json['capped'] == true && stoppedAt(json) == 0;
  return goesOn && page >= total ? page + 1 : total;
}

/// 검색이 사이트가 정한 최대 수에서 멈췄으면 그 수, 아니면 0.
int stoppedAt(Map json) => (json['stoppedAt'] as num?)?.toInt() ?? 0;

/// 서버 JSON(rows, page, totalPages)을 한 페이지로 읽습니다.
PageData<Map<String, dynamic>> pageOf(Object? json, {String rows = 'rows'}) {
  final map = (json as Map?) ?? const {};
  final page = (map['page'] as num?)?.toInt() ?? 1;
  return (
    items: ((map[rows] as List?) ?? const []).cast<Map<String, dynamic>>(),
    page: page,
    totalPages: totalPagesOf(map),
  );
}

/// 화면 아래에 짧은 안내를 띄웁니다. 앞의 안내가 남아 있으면 바로 바꿉니다(여러 번 하면 밀리지 않게).
void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..clearSnackBars()
  ..showSnackBar(SnackBar(content: Text(text)));

/// 예/아니오를 묻습니다. [action]은 확인 버튼 글자.
Future<bool> confirm(BuildContext context, String question,
        {String action = '삭제', String keep = '취소'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(keep)),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action)),
        ],
      ),
    ) ==
    true;
