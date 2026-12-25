import 'package:flutter/material.dart';

import '../api/models.dart';
import '../api/request_key.dart';
import '../auth/session.dart';
import '../favorite_boards.dart';
import '../widgets/consent_tiles.dart';
import '../widgets/feed_row.dart';
import '../widgets/gallery_card.dart';
import '../widgets/member_name.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import '../widgets/read_mark.dart';
import '../widgets/site_banners.dart';
import 'article_screen.dart';
import 'article_write_screen.dart';
import 'inquiry_screen.dart';
import 'login_screen.dart';

/// 게시판의 글 목록. 아래로 스크롤하면 다음 페이지를 불러옵니다.
class ArticleListScreen extends StatefulWidget {
  const ArticleListScreen(
      {super.key,
      required this.session,
      required this.board,
      this.author,
      this.write = false});

  final Session session;
  final BoardItem board;

  /// 주면 이 회원이 이 게시판에 쓴 글만 보입니다(회원 메뉴의 "쓴 글 보기").
  final Author? author;

  /// 열자마자 글쓰기 화면을 엽니다(첫 화면의 글쓰기 버튼에서 게시판을 고른 때).
  final bool write;

  @override
  State<ArticleListScreen> createState() => _ArticleListScreenState();
}

class _ArticleListScreenState extends State<ArticleListScreen> {
  final _rows = <ArticleRow>[];
  int _page = 0;
  int _totalPages = 1;
  bool _loading = false;

  /// 처음부터 다시 불러올 때마다 1씩 늘립니다. 그 전에 물은 답은 버립니다.
  int _turn = 0;
  Object? _error;
  BoardInfo _info = const BoardInfo();

  /// 검색: 검색 칸을 열었는지, 지금 찾는 말과 찾는 곳.
  final _search = TextEditingController();
  bool _searching = false;
  String _q = '';
  String _field = 'TITLE_CONTENT';
  static const _fields = [
    ('TITLE_CONTENT', '제목+내용'),
    ('TITLE', '제목'),
    ('CONTENT', '내용'),
    ('COMMENT', '댓글'),
    ('AUTHOR', '글쓴이'),
  ];

  /// 고른 분류. null이면 전체.
  int? _category;

  /// 사진이 있는 글만 보는지.
  bool _photos = false;

  void _pick(int? category) {
    if (_category == category) return;
    _category = category;
    _refresh();
  }

  void _togglePhotos() {
    _photos = !_photos;
    _refresh();
  }

  void _find() {
    final q = _search.text.trim();
    final min = widget.session.minSearchWordLength;
    if (q.isNotEmpty && q.split(RegExp(r'\s+')).any((w) => w.length < min)) {
      setState(() => _error = '검색어는 낱말마다 $min글자 이상 입력해 주세요.');
      return;
    }
    _q = q;
    _refresh();
  }

  void _closeSearch() {
    _search.clear();
    setState(() => _searching = false);
    if (_q.isNotEmpty) {
      _q = '';
      _refresh();
    }
  }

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
    _search.dispose();
    _line.dispose();
    super.dispose();
  }

  /// 내 권한(글쓰기 버튼을 보일지). 로그인 상태가 바뀌면 다시 불러옵니다.
  Future<void> _loadInfo() async {
    final info = await BoardInfo.load(widget.session.api, widget.board.code);
    if (!mounted) return;
    setState(() => _info = info);
    if (widget.write && !_wrote) {
      _wrote = true;
      if (info.canWrite) {
        await _write();
      } else {
        toast(context, '이 게시판에는 글을 쓸 수 없습니다.');
      }
    }
  }

  /// [ArticleListScreen.write]로 글쓰기 화면을 이미 열었는지.
  bool _wrote = false;

  Future<void> _open(int id, [String? boardCode]) async {
    final deleted = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ArticleScreen(
          session: widget.session,
          boardCode: boardCode ?? widget.board.code,
          // 다른 게시판의 공지는 그 게시판 정보와 이름을 글 화면이 불러옵니다.
          boardName: boardCode == null ? widget.board.name : '',
          fromList: boardCode == null && widget.author == null,
          articleId: id,
          board: boardCode == null ? _info : null),
    ));
    if (deleted == true && mounted) await _refresh();
  }

  final _line = TextEditingController();
  final _once = RequestKey();

  String get _lines => '/api/v1/boards/${widget.board.code}/lines';

  /// 한줄 게시판: 아래 입력 칸의 한 줄을 씁니다.
  Future<void> _writeLine() async {
    final text = _line.text.trim();
    if (text.isEmpty) return;
    try {
      await widget.session.api.postOnce(_once, _lines, {'text': text});
      _line.clear();
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _editLine(ArticleRow row) async {
    final input = TextEditingController(text: row.title);
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('한 줄 고치기'),
        content: TextField(controller: input, maxLength: 100, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(input.text.trim()),
              child: const Text('저장')),
        ],
      ),
    );
    if (text == null || text.isEmpty || !mounted) return;
    try {
      await widget.session.api.put('$_lines/${row.id}', {'text': text});
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _deleteLine(ArticleRow row) async {
    if (!await confirm(context, '이 글을 지울까요?')) return;
    try {
      await widget.session.api
          .delete('/api/v1/boards/${widget.board.code}/articles/${row.id}');
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _write() async {
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => ArticleWriteScreen(
          session: widget.session, boardCode: widget.board.code, board: _info),
    ));
    if (id == null || !mounted) return;
    await _refresh();
    if (mounted) await _open(id);
  }

  /// 상담 문의 게시판: 문의 폼을 엽니다.
  Future<void> _ask() async {
    try {
      final sent = await InquiryScreen.open(
          context, widget.session.api, widget.board.code);
      if (!sent || !mounted) return;
      toast(context, '문의가 접수되었습니다. 답변은 이 목록에서 볼 수 있습니다.');
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _logIn() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LoginScreen(session: widget.session)));
    if (mounted && widget.session.signedIn) await _refresh();
  }

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    final turn = _turn;
    bool current() => mounted && turn == _turn;
    setState(() => _loading = true);
    try {
      final json = await widget.session.api.get(Uri(
          path: '/api/v1/boards/${widget.board.code}/articles',
          queryParameters: {
            'page': '${_page + 1}',
            if (widget.author?.key != null) 'author': widget.author!.key!,
            if (_category != null) 'category': '$_category',
            if (_photos) 'photos': 'true',
            if (_q.isNotEmpty) ...{'field': _field, 'q': _q},
          }).toString()) as Map<String, dynamic>;
      if (!current()) return;
      setState(() {
        if (_page == 0) {
          // 전체·그룹 공지(다른 게시판의 글)를 맨 위에.
          _rows.addAll(((json['globalNotices'] as List?) ?? const []).map((n) =>
              ArticleRow.from((n as Map)['article'] as Map<String, dynamic>,
                  notice: true, boardCode: n['boardCode'] as String?)));
          _rows.addAll(((json['notices'] as List?) ?? const []).map(
              (r) => ArticleRow.from(r as Map<String, dynamic>, notice: true)));
        }
        _rows.addAll(((json['rows'] as List?) ?? const []).map((r) =>
            ArticleRow.from(r as Map<String, dynamic>,
                badges: json['badges'], pictures: json['pictures'])));
        _page = (json['page'] as num?)?.toInt() ?? _page + 1;
        _totalPages = (json['totalPages'] as num?)?.toInt() ?? _page;
        _error = null;
      });
    } catch (e) {
      if (current()) setState(() => _error = e);
    } finally {
      if (current()) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _turn++;
      _loading = false;
      _error = null;
      _rows.clear();
      _page = 0;
      _totalPages = 1;
    });
    await _more();
  }

  /// 글 한 줄(갤러리 게시판에서는 공지만).
  Widget _tile(BuildContext context, ArticleRow row) {
    final api = widget.session.api;
    final small = ArticleTile.metaStyle(context);
    final oneLine = _info.oneLine && row.boardCode == null;
    return ReadBuilder(
        reads: widget.session.reads,
        post: row.id,
        builder: (context, read) => ArticleTile(
              read: read,
              title: row.title,
              whole: oneLine,
              mark: row.badge == null ? null : '${row.badge!['text']}',
              comments: row.comments,
              secret: row.secret,
              notice: row.notice,
              // 다른 게시판의 공지는 분류가 다릅니다.
              category: row.boardCode == null
                  ? _info.categoryName(row.categoryId)
                  : null,
              depth: row.depth,
              meta: Row(children: [
                Flexible(
                    child: MemberName(row.author,
                        api: api,
                        // 글이 열리는 줄에서는 닉네임도 글을 엽니다(회원 메뉴는 글
                        // 안에서). 글 화면이 없는 한줄 게시판에서만 메뉴를 엽니다.
                        signedIn: oneLine && widget.session.signedIn,
                        session: widget.session,
                        board: widget.board,
                        style: small)),
                Text(
                    '  ${row.date}'
                    '${_info.oneLine ? '' : '  조회 ${row.views}'}',
                    style: small),
                if (row.recommends > 0) MetaCount.recommends(row.recommends),
              ]),
              trailing: oneLine && row.mine
                  ? PopupMenuButton<String>(
                      tooltip: '내 글',
                      onSelected: (v) =>
                          v == 'edit' ? _editLine(row) : _deleteLine(row),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('수정')),
                        PopupMenuItem(value: 'delete', child: Text('삭제')),
                      ],
                    )
                  : null,
              // 한줄 게시판은 글 화면이 없습니다(다른 게시판의 공지는 엶).
              onTap: oneLine ? null : () => _open(row.id, row.boardCode),
            ));
  }

  /// 갤러리 게시판의 사진 카드 한 줄: [start]번째 글부터 [columns]개.
  Widget _cards(List<ArticleRow> posts, int start, int columns) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = start; i < start + columns; i++) ...[
            if (i > start) const SizedBox(width: 12),
            Expanded(
              child: i < posts.length
                  ? ReadBuilder(
                      reads: widget.session.reads,
                      post: posts[i].id,
                      builder: (context, read) => GalleryCard(
                          read: read,
                          row: posts[i],
                          api: widget.session.api,
                          category: _info.categoryName(posts[i].categoryId),
                          onTap: () => _open(posts[i].id)))
                  : const SizedBox.shrink(),
            ),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.author == null
            ? widget.board.name
            : '${widget.author!.name}님의 글'),
        actions: [
          // 내 게시판에 넣고 빼는 별.
          if (widget.author == null)
            ListenableBuilder(
              listenable: widget.session.favorites,
              builder: (context, _) {
                final favorites = widget.session.favorites;
                final on = favorites.contains(widget.board.code);
                return IconButton(
                  tooltip: on ? '내 게시판에서 빼기' : '내 게시판에 넣기',
                  icon: Icon(on ? Icons.star : Icons.star_border,
                      color: on ? Theme.of(context).colorScheme.primary : null),
                  onPressed: () async {
                    if (!await favorites.toggle(widget.board) &&
                        context.mounted) {
                      toast(
                          context, '내 게시판은 ${FavoriteBoards.max}개까지 넣을 수 있어요.');
                    }
                  },
                );
              },
            ),
          if (widget.author == null)
            IconButton(
              tooltip: _searching ? '검색 닫기' : '검색',
              icon: Icon(_searching ? Icons.search_off : Icons.search),
              onPressed: () => _searching
                  ? _closeSearch()
                  : setState(() => _searching = true),
            ),
        ],
        bottom: !_searching
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
                  child: Row(children: [
                    DropdownButton<String>(
                      value: _field,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final field in _fields)
                          DropdownMenuItem(
                              value: field.$1, child: Text(field.$2)),
                      ],
                      onChanged: (v) => setState(() => _field = v ?? _field),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _search,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        decoration: const InputDecoration(
                            hintText: '검색어', isDense: true),
                        onSubmitted: (_) => _find(),
                      ),
                    ),
                    IconButton(
                        tooltip: '찾기',
                        icon: const Icon(Icons.search),
                        onPressed: _find),
                  ]),
                ),
              ),
      ),
      floatingActionButton: widget.session.signedIn &&
              _info.canWrite &&
              !_info.oneLine &&
              widget.author == null
          ? FloatingActionButton(
              tooltip: '글쓰기',
              onPressed: _write,
              child: const Icon(Icons.edit),
            )
          : widget.session.signedIn && _info.canAsk && widget.author == null
              ? FloatingActionButton.extended(
                  onPressed: _ask,
                  icon: const Icon(Icons.edit),
                  label: const Text('문의하기'),
                )
              : null,
      bottomNavigationBar:
          widget.session.signedIn && _info.canWriteLine && widget.author == null
              ? SafeArea(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                        16, 8, 8, 8 + MediaQuery.viewInsetsOf(context).bottom),
                    child: Row(children: [
                      Expanded(
                        child: TextField(
                          controller: _line,
                          maxLength: 100,
                          textInputAction: TextInputAction.send,
                          decoration: const InputDecoration(
                              hintText: '한 줄 쓰기',
                              counterText: '',
                              isDense: true,
                              border: OutlineInputBorder()),
                          onSubmitted: (_) => _writeLine(),
                        ),
                      ),
                      IconButton(
                          tooltip: '쓰기',
                          icon: const Icon(Icons.send),
                          onPressed: _writeLine),
                    ]),
                  ),
                )
              : null,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 400) _more();
            return false;
          },
          child: ListenableBuilder(
              listenable: widget.session.hiddenNotices,
              builder: (context, _) => _list(context)),
        ),
      ),
    );
  }

  Widget _list(BuildContext context) {
    final hidden = widget.session.hiddenNotices;
    final notices = [
      for (final row in _rows)
        if (row.notice) row.id
    ];
    final noticesHidden = notices.every(hidden.contains);
    final rows = [
      for (final row in _rows)
        if (!row.notice || !hidden.contains(row.id)) row
    ];
    // 갤러리는 공지만 줄로, 글은 사진 카드로 보입니다(폭에 따라 2~4칸).
    final gallery = _info.gallery || _rows.any((row) => row.picture != null);
    final tiles = gallery ? rows.where((row) => row.notice).toList() : rows;
    final posts =
        gallery ? rows.where((row) => !row.notice).toList() : <ArticleRow>[];
    final columns = (MediaQuery.sizeOf(context).width ~/ 190).clamp(2, 4);
    final lines = tiles.length + (posts.length / columns).ceil();
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: lines + 2,
      itemBuilder: (context, i) {
        // 맨 위는 게시판 상단 배너와 단추 줄(없으면 빈 칸).
        if (i == 0) {
          return Column(children: [
            SiteBanners(
                session: widget.session,
                slot: 'BOARD_TOP',
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4)),
            _Filters(
                categories: widget.author == null ? _info.categories : const [],
                picked: _category,
                onPick: _pick,
                photos:
                    _info.photoFilter && widget.author == null ? _photos : null,
                onPhotos: _togglePhotos,
                noticesHidden: notices.isEmpty ? null : noticesHidden,
                onNotices: () => hidden.hide(notices, hidden: !noticesHidden)),
          ]);
        }
        i -= 1;
        if (i == lines) {
          if (_info.canAsk && !widget.session.signedIn) {
            return _AskSignedOut(
                onLogIn: _logIn,
                onWeb: () => openPolicy(widget.session.api,
                    '/boards/${widget.board.code}/contact'));
          }
          if (_error != null) {
            return OpenFailure(_error!,
                onLogIn: widget.session.signedIn ? null : _logIn);
          }
          if (_loading) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return rows.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('글이 없습니다.', textAlign: TextAlign.center),
                )
              : const SizedBox(height: 24);
        }
        return i < tiles.length
            ? _tile(context, tiles[i])
            : _cards(posts, (i - tiles.length) * columns, columns);
      },
    );
  }
}

/// 로그인하지 않고 연 상담 문의 게시판: 로그인하거나 웹의 비회원 문의 폼(사람 확인이 있음)을 엽니다.
class _AskSignedOut extends StatelessWidget {
  const _AskSignedOut({required this.onLogIn, required this.onWeb});

  final VoidCallback onLogIn;
  final VoidCallback onWeb;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const Text('로그인하면 앱에서 문의하고 답변을 볼 수 있습니다.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton(onPressed: onLogIn, child: const Text('로그인')),
          const SizedBox(height: 8),
          TextButton(
              onPressed: onWeb, child: const Text('로그인 없이 문의하기(웹으로 열림)')),
        ]),
      );
}

/// 글 목록 위의 단추 줄: "사진 글만", "공지 숨기기", 분류(전체와 분류마다 하나). 많으면 옆으로 밀고,
/// 둘 것이 없으면 빈 칸입니다.
class _Filters extends StatelessWidget {
  const _Filters(
      {required this.categories,
      required this.picked,
      required this.onPick,
      required this.photos,
      required this.onPhotos,
      required this.noticesHidden,
      required this.onNotices});

  final List<({int id, String name})> categories;
  final int? picked;
  final ValueChanged<int?> onPick;

  /// 사진 글만 보는 중인지. null이면 단추를 두지 않는 게시판.
  final bool? photos;
  final VoidCallback onPhotos;

  /// 이 목록의 공지를 모두 숨겼는지. null이면 공지가 없는 목록.
  final bool? noticesHidden;
  final VoidCallback onNotices;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    if (photos == null && noticesHidden == null && categories.isEmpty) {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      decoration: noticesHidden == null
          ? null
          : BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: colors.surfaceContainerHigh))),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          if (photos != null)
            _chip(colors,
                label: '사진 글만',
                icon: Icons.photo_outlined,
                on: photos!,
                onTap: onPhotos),
          if (noticesHidden != null) _hideNotices(context),
          if ((photos != null || noticesHidden != null) &&
              categories.isNotEmpty)
            Container(
                width: 1,
                height: 20,
                margin: const EdgeInsets.only(right: 8),
                color: colors.outlineVariant),
          if (categories.isNotEmpty)
            for (final (int? id, String name) in [
              (null, '전체'),
              for (final each in categories) (each.id, each.name),
            ])
              _chip(colors,
                  label: name, on: picked == id, onTap: () => onPick(id)),
        ]),
      ),
    );
  }

  /// 작은 체크 칸과 흐린 글자.
  Widget _hideNotices(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: InkWell(
        onTap: onNotices,
        child: SizedBox(
          height: kMinInteractiveDimension,
          child: Row(children: [
            SizedBox.square(
              dimension: 18,
              child: Checkbox(
                  value: noticesHidden,
                  side: BorderSide(color: colors.outline, width: 1.5),
                  onChanged: (_) => onNotices()),
            ),
            const SizedBox(width: 8),
            Text('공지 숨기기',
                style: ArticleTile.metaStyle(context)?.copyWith(fontSize: 13)),
            const SizedBox(width: 12),
          ]),
        ),
      ),
    );
  }

  Widget _chip(ColorScheme colors,
      {required String label,
      required bool on,
      required VoidCallback onTap,
      IconData? icon}) {
    final color = on ? colors.onSecondaryContainer : colors.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        avatar: icon == null ? null : Icon(icon, size: 18, color: color),
        label: Text(label),
        selected: on,
        showCheckmark: false,
        shape: const StadiumBorder(),
        side: BorderSide(
            color: on ? colors.secondaryContainer : colors.outlineVariant),
        selectedColor: colors.secondaryContainer,
        labelStyle: TextStyle(color: color),
        onSelected: (_) => onTap(),
      ),
    );
  }
}
