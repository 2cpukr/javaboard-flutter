import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/count_tab.dart';
import '../widgets/no_seconds.dart';
import '../widgets/paged_list.dart';
import '../widgets/search_row.dart';
import 'blocks_screen.dart';
import 'message_screen.dart';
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
  static const _boxes = [
    ('inbox', '받은 쪽지'),
    ('sent', '보낸 쪽지'),
    ('kept', '보관함')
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
  int _unread = 0;

  /// 쪽지함마다 목록 위의 안내(보관 기간·한도, 찾는 중이면 찾은 수).
  final _notes = <String, String>{};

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
    _query = q.isEmpty ? '' : '&field=$_field&q=${Uri.encodeQueryComponent(q)}';
    setState(() => _picked = null);
    _refreshAll();
  }

  Future<PageData<Map<String, dynamic>>> _load(String box, int page) async {
    final query = _query;
    final json = await widget.session.api
        .get('/api/v1/messages?box=$box&page=$page$query');
    if (mounted && query == _query) {
      setState(() {
        _unread = (json['unread'] as num?)?.toInt() ?? 0;
        _notes[box] = query.isEmpty
            ? (json['notice'] as String?) ?? ''
            : '검색 결과 ${json['total'] ?? 0}';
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
            context, '고른 쪽지 ${ids.length}통을 지울까요? 내 쪽지함에서만 지워집니다.')) {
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
                  : '쪽지 $count통의 보관을 풀었습니다.');
      setState(() => _picked = null);
      _refreshAll();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  void _pick(int id) => setState(() {
        final picked = _picked ??= {};
        if (!picked.remove(id)) picked.add(id);
      });

  void _refreshAll() {
    for (final key in _keys) {
      key.currentState?.refresh();
    }
  }

  /// 보던 자리 그대로 다시 받습니다.
  void _renewAll() {
    for (final key in _keys) {
      key.currentState?.renew();
    }
  }

  Future<void> _write() async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => MessageWriteScreen(session: widget.session)));
    if (sent == true) _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final picked = _picked;
    // 뒤로 가기는 고르는 중이면 고르기만 끝냅니다(다른 탭을 보는 중이면 빼고).
    return PopScope(
      canPop: picked == null || !Visibility.of(context),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) setState(() => _picked = null);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _picked == null
              ? null
              : IconButton(
                  tooltip: '고르기 끝내기',
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _picked = null)),
          title: Text(_picked == null ? '쪽지' : '${_picked!.length}통 선택'),
          actions: _picked != null
              ? [
                  TextButton(onPressed: _pickAll, child: const Text('모두')),
                  TextButton(
                      onPressed: picked!.isEmpty
                          ? null
                          : () => _doPicked(delete: false),
                      child: Text(_kept ? '보관 해제' : '보관')),
                  if (!_kept)
                    TextButton(
                        onPressed: picked.isEmpty
                            ? null
                            : () => _doPicked(delete: true),
                        child: const Text('삭제')),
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
                  IconButton(
                    tooltip: '차단한 회원',
                    icon: const Icon(Icons.block),
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) =>
                                BlocksScreen(session: widget.session))),
                  ),
                ],
          bottom: PreferredSize(
            preferredSize:
                Size.fromHeight(48 + (_searching ? SearchRow.height : 0)),
            child: Column(children: [
              if (_searching)
                SearchRow(
                    controller: _search,
                    fields: _fields,
                    field: _field,
                    onField: (field) => setState(() => _field = field),
                    onFind: _find),
              TabBar(controller: _tabs, tabs: [
                for (final box in _boxes)
                  CountTab(box.$2, count: box.$1 == 'inbox' ? _unread : 0),
              ]),
            ]),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: '쪽지 쓰기',
          onPressed: _write,
          child: const Icon(Icons.edit),
        ),
        body: TabBarView(controller: _tabs, children: [
          for (final (i, box) in _boxes.indexed)
            PagedList<Map<String, dynamic>>(
              key: _keys[i],
              emptyText: '쪽지가 없습니다.',
              header: (_notes[box.$1] ?? '').isEmpty
                  ? null
                  : Container(
                      width: double.infinity,
                      color: theme.colorScheme.surfaceContainerLow,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      child: Text(_notes[box.$1]!,
                          style: theme.textTheme.bodySmall),
                    ),
              load: (page) => _load(box.$1, page),
              itemBuilder: (context, row) {
                final received = row['received'] == true;
                final unread = received && row['readAt'] == null;
                final id = (row['id'] as num).toInt();
                return ListTile(
                  selected: _picked?.contains(id) ?? false,
                  selectedTileColor: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.35),
                  onLongPress: () => _pick(id),
                  leading: _picked != null
                      ? Checkbox(
                          value: _picked!.contains(id),
                          onChanged: (_) => _pick(id))
                      : Icon(
                          received ? Icons.mail_outline : Icons.send_outlined,
                          color: unread
                              ? theme.colorScheme.primary
                              : theme.hintColor,
                          semanticLabel: received
                              ? (unread ? '받은 쪽지, 안 읽음' : '받은 쪽지')
                              : '보낸 쪽지',
                        ),
                  title: Text(
                    (row['title'] as String?) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight:
                            unread ? FontWeight.w600 : FontWeight.normal),
                  ),
                  subtitle: Text(
                    '${row['fromSite'] == true ? '[사이트] ' : ''}${row['counterpart'] ?? ''} · ${row['sentAt'] ?? ''}'
                    '${received ? '' : row['readAt'] == null ? ' · 안 읽음' : ' · 읽음 ${noSeconds(row['readAt'])}'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: row['kept'] == true
                      ? Icon(Icons.bookmark,
                          size: 18,
                          color: theme.hintColor,
                          semanticLabel: '보관함')
                      : null,
                  onTap: () async {
                    if (_picked != null) return _pick(id);
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => MessageScreen(
                          session: widget.session,
                          id: (row['id'] as num).toInt()),
                    ));
                    _renewAll();
                  },
                );
              },
            ),
        ]),
      ),
    );
  }
}
