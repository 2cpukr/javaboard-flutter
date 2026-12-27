import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/feed_row.dart';
import '../widgets/confirm.dart';
import '../widgets/count_tab.dart';
import '../widgets/paged_list.dart';
import '../widgets/search_row.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'message_screen.dart';
import 'message_tile.dart';
import 'message_write_screen.dart';

/// 쪽지함: 받은 쪽지, 보낸 쪽지, 보관함. 검색하고, 여러 통을 골라 보관하거나 지웁니다(웹과 같음).
class MessagesScreen extends StatefulWidget {
  const MessagesScreen(
      {super.key, required this.session, this.visits, this.onUnread});

  final Session session;

  /// 이 탭을 다시 열거나 앱으로 돌아오면 울립니다. 그때 새 쪽지를 받습니다.
  final Listenable? visits;

  /// 목록을 받을 때마다 안 읽은 수를 알립니다.
  final ValueChanged<int>? onUnread;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen>
    with SingleTickerProviderStateMixin {
  /// 쪽지함의 서버 이름, 탭 글자, 비었을 때의 말.
  static const _boxes = [
    ('inbox', '받은 쪽지', '받은 쪽지가 없습니다.'),
    ('sent', '보낸 쪽지', '보낸 쪽지가 없습니다.'),
    ('kept', '보관함', '보관한 쪽지가 없습니다.'),
  ];
  final _keys = [
    for (final _ in _boxes) GlobalKey<PagedListState<Map<String, dynamic>>>()
  ];

  static const _fields = [
    ('TITLE_CONTENT', '제목+내용'),
    ('TITLE', '제목'),
    ('CONTENT', '내용'),
    ('NICKNAME', '닉네임'),
  ];
  final _search = TextEditingController();
  String _field = 'TITLE_CONTENT';
  bool _searching = false;

  /// 지금 찾는 조건(주소 뒤에 붙음). 적기만 하고 아직 찾지 않은 말은 넣지 않습니다.
  String _query = '';

  /// 닉네임으로 찾고 있는지. 서버는 닉네임이 모두 같은 회원만 찾습니다.
  bool _byNickname = false;
  int _unread = 0;

  /// 쪽지함마다의 안내(보관 기간·한도)와, 찾는 중이면 찾은 수.
  final _notices = <String, String>{};
  final _found = <String, int>{};

  late final _tabs = TabController(length: _boxes.length, vsync: this)
    ..addListener(_tabChanged);
  int _tab = 0;

  /// 고른 쪽지 번호. null이면 고르는 중이 아닙니다.
  Set<int>? _picked;

  bool get _kept => _boxes[_tab].$1 == 'kept';

  /// 고른 것은 그 쪽지함에서만: 탭을 옮기면 고르기를 끝냅니다.
  void _tabChanged() {
    if (_tab == _tabs.index) return;
    setState(() {
      _tab = _tabs.index;
      _picked = null;
    });
  }

  @override
  void initState() {
    super.initState();
    widget.visits?.addListener(_renewAll);
  }

  @override
  void dispose() {
    widget.visits?.removeListener(_renewAll);
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  void _closeSearch() {
    _search.clear();
    setState(() => _searching = false);
    if (_query.isNotEmpty) _find();
  }

  void _find() {
    final q = _search.text.trim();
    setState(() {
      _query =
          q.isEmpty ? '' : '&field=$_field&q=${Uri.encodeQueryComponent(q)}';
      _byNickname = q.isNotEmpty && _field == 'NICKNAME';
      _found.clear();
      _picked = null;
    });
    for (final key in _keys) {
      key.currentState?.refresh();
    }
  }

  Future<PageData<Map<String, dynamic>>> _load(String box, int page) async {
    final query = _query;
    final json = await widget.session.api
        .get('/api/v1/messages?box=$box&page=$page$query');
    if (mounted && query == _query) {
      setState(() {
        _unread = (json['unread'] as num?)?.toInt() ?? 0;
        _notices[box] = (json['notice'] as String?) ?? '';
        if (query.isNotEmpty) {
          _found[box] = (json['total'] as num?)?.toInt() ?? 0;
        }
      });
      widget.onUnread?.call(_unread);
    }
    return pageOf(json);
  }

  /// 지금 탭에 불러온 쪽지를 모두 고르거나, 이미 모두면 모두 풉니다.
  void _pickAll() {
    final ids = {
      for (final row in _keys[_tab].currentState?.items ?? const [])
        (row['id'] as num).toInt()
    };
    setState(() => _picked = _picked!.length == ids.length ? {} : ids);
  }

  /// 고른 쪽지를 보관(보관함에서는 해제)하거나 지웁니다.
  Future<void> _doPicked({required bool delete}) async {
    final ids = _picked!.toList();
    final keep = !_kept;
    if (delete &&
        !await confirm(
            context, '고른 쪽지 ${ids.length}통을 삭제할까요? 내 쪽지함에서만 지워집니다.')) {
      return;
    }
    try {
      final json = await widget.session.api.post(
          '/api/v1/messages/${delete ? 'delete' : 'keep'}',
          {'ids': ids, if (!delete) 'keep': keep});
      if (!mounted) return;
      final count = (json as Map?)?['count'] ?? ids.length;
      toast(
          context,
          delete
              ? '쪽지 $count통을 지웠습니다.'
              : keep
                  ? '쪽지 $count통을 보관했습니다.'
                  : '쪽지 $count통의 보관을 해제했습니다.');
      // 이 쪽지함에서 없어지는 줄은 바로 빼고, 보던 자리에서 이어서 고를 수 있게 합니다.
      final list = _keys[_tab].currentState;
      if (list != null && (delete || _kept)) {
        for (final row in list.items) {
          if (ids.contains(row['id'])) list.remove(row);
        }
      }
      setState(() => _picked = null);
      _renewAll();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  void _pick(int id) => setState(() {
        final picked = _picked ??= {};
        if (!picked.remove(id)) picked.add(id);
      });

  /// 보던 자리 그대로 다시 받습니다.
  void _renewAll() {
    for (final key in _keys) {
      key.currentState?.renew();
    }
  }

  Future<void> _write() async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => MessageWriteScreen(session: widget.session)));
    if (sent == true) _renewAll();
  }

  Future<void> _open(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => MessageScreen(session: widget.session, id: id)));
    _renewAll();
  }

  /// 목록 맨 아래의 안내. 오른쪽은 쓰기 버튼이 마지막 줄을 가리지 않게 비웁니다.
  Widget _footer(String box) => Container(
        constraints: const BoxConstraints(minHeight: 88),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 16, 88, 16),
        child: WordText(_query.isEmpty ? _notices[box] ?? '' : '',
            style: ArticleTile.metaStyle(context)),
      );

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    // 뒤로 가기는 고르는 중이면 고르기만, 찾는 중이면 찾기만 끝냅니다(다른 탭을 보는 중이면 빼고).
    return PopScope(
      canPop: (picked == null && !_searching) || !Visibility.of(context),
      onPopInvokedWithResult: (popped, _) {
        if (popped) return;
        picked == null ? _closeSearch() : setState(() => _picked = null);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: picked == null
              ? null
              : IconButton(
                  tooltip: '고르기 끝내기',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _picked = null)),
          title: picked == null
              ? const Text('쪽지')
              : Text('${picked.length}',
                  semanticsLabel: '고른 쪽지 ${picked.length}'),
          actions: picked != null
              ? [
                  TextButton(onPressed: _pickAll, child: const Text('모두')),
                  if (!_kept)
                    TextButton(
                        onPressed: picked.isEmpty
                            ? null
                            : () => _doPicked(delete: true),
                        child: const Text('삭제')),
                  TextButton(
                      onPressed: picked.isEmpty
                          ? null
                          : () => _doPicked(delete: false),
                      child: Text(_kept ? '보관 해제' : '보관')),
                ]
              : [
                  SearchToggle(
                    open: _searching,
                    onPressed: () => _searching
                        ? _closeSearch()
                        : setState(() => _searching = true),
                  ),
                  IconButton(
                    tooltip: '여러 개 고르기',
                    icon: const Icon(Icons.checklist),
                    onPressed: () => setState(() => _picked = {}),
                  ),
                ],
          bottom: PreferredSize(
            preferredSize:
                Size.fromHeight(48 + (_searching ? SearchRow.height : 0)),
            child: Column(children: [
              if (_searching)
                SearchRow(
                    controller: _search,
                    hint: _field == 'NICKNAME' ? '닉네임 전체' : '검색어',
                    fields: _fields,
                    field: _field,
                    onField: (field) => setState(() => _field = field),
                    onFind: _find),
              TabBar(
                controller: _tabs,
                // 글자를 키운 작은 폰에서도 이름과 안 읽은 수가 다 보이게.
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  for (final (box, label, _) in _boxes)
                    CountTab(label, count: box == 'inbox' ? _unread : 0),
                ],
              ),
            ]),
          ),
        ),
        // 고르는 중에는 쓰지 않으므로 줄을 가리지 않게 치웁니다.
        floatingActionButton: picked != null
            ? null
            : FloatingActionButton(
                tooltip: '쪽지 쓰기',
                onPressed: _write,
                child: const Icon(Icons.edit),
              ),
        body: TabBarView(controller: _tabs, children: [
          for (final (i, (box, _, empty)) in _boxes.indexed)
            PagedList<Map<String, dynamic>>(
              key: _keys[i],
              emptyText: _byNickname
                  ? '찾은 쪽지가 없습니다.\n닉네임은 빠짐없이 써야 찾습니다.'
                  : _query.isNotEmpty
                      ? '찾은 쪽지가 없습니다.'
                      : empty,
              header: _found[box] == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text('검색 결과 ${_found[box]}',
                          style: ArticleTile.metaStyle(context)),
                    ),
              footer: _footer(box),
              load: (page) => _load(box, page),
              itemBuilder: (_, row) {
                final id = (row['id'] as num).toInt();
                return MessageTile(
                  row,
                  inKept: box == 'kept',
                  picked: picked?.contains(id),
                  onTap: () => picked == null ? _open(id) : _pick(id),
                  onLongPress: () => _pick(id),
                );
              },
            ),
        ]),
      ),
    );
  }
}
