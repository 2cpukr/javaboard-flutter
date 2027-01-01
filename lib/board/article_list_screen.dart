import 'dart:async';

import 'package:flutter/material.dart';

import '../analytics/screen_analytics.dart';
import '../api/request_key.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../editor/article_write_screen.dart';
import '../home/shell_bar.dart';
import '../home/site_banners.dart';
import '../member/consent_tiles.dart';
import '../member/member_models.dart';
import '../member/member_name.dart';
import '../widgets/confirm.dart';
import '../widgets/faint_color.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import '../widgets/pick_chips.dart';
import '../widgets/search_row.dart';
import '../widgets/slashed_icon.dart';
import '../widgets/toast.dart';
import '../widgets/write_icon.dart';
import 'article_models.dart';
import 'article_screen.dart';
import 'board_models.dart';
import 'feed_row.dart';
import 'gallery_card.dart';
import 'inquiry_screen.dart';
import 'list_checks.dart';
import 'read_mark.dart';
import 'reward_mark.dart';
import 'write_wait.dart';

/// 게시판의 글 목록. 아래로 스크롤하면 다음 페이지를 불러옵니다.
class ArticleListScreen extends StatefulWidget {
  const ArticleListScreen(
      {super.key,
      required this.session,
      required this.board,
      this.author,
      this.write = false,
      this.renewed});

  final Session session;
  final BoardItem board;

  /// 주면 이 회원이 이 게시판에 쓴 글만 보입니다(회원 메뉴의 "작성글 보기").
  final Author? author;

  /// 열자마자 글쓰기 화면을 엽니다(첫 화면의 글쓰기 버튼에서 게시판을 고른 때).
  final bool write;

  /// 첫 화면의 한 탭으로 둘 때: 울리면 처음부터 다시 받습니다. 위의 이름 줄과 아래 메뉴는 첫 화면의 것을 씁니다.
  final Listenable? renewed;

  @override
  State<ArticleListScreen> createState() => _ArticleListScreenState();
}

class _ArticleListScreenState extends State<ArticleListScreen>
    with AutomaticKeepAliveClientMixin {
  /// 첫 화면의 다른 탭을 보고 와도 보던 자리에.
  @override
  bool get wantKeepAlive => _tab;
  bool get _tab => widget.renewed != null;

  final _rows = <ArticleRow>[];

  /// 이 목록 위에 붙는 공지의 글 번호(숨긴 것도). 다시 받는 동안에는 그대로 둡니다.
  List<int> _notices = const [];
  int _page = 0;
  int _totalPages = 1;

  /// 검색이 사이트가 정한 최대 수에서 멈췄으면 그 수, 아니면 0.
  int _stoppedAt = 0;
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

  /// 판매중인 글만 보는지(중고장터).
  bool _openOnly = false;

  /// 일반판매: 판매자 그룹이 아닌 회원의 글만 보는지(중고장터).
  bool _general = false;

  /// 켜 둔 체크 버튼을 받아 온 로그인 상태. 아직 받지 않았으면 null.
  bool? _choiceTaken;

  /// 누른 순서대로 저장합니다.
  Future<void> _keeping = Future.value();

  /// 당겨서 새로 고칠 때 울립니다(배너도 새로 받게).
  final _pulled = ValueNotifier(0);

  void _pick(int? category) {
    if (_category == category) return;
    _category = category;
    _refresh();
  }

  void _togglePhotos() {
    _photos = !_photos;
    _refresh();
  }

  void _toggleOpen() {
    _openOnly = !_openOnly;
    _checked();
  }

  void _toggleGeneral() {
    _general = !_general;
    _checked(general: true);
  }

  /// 체크 버튼을 누르면 목록을 다시 받고, 로그인했으면 다음에도(웹에서도) 켜져 있게 저장합니다.
  void _checked({bool general = false}) {
    _refresh();
    if (!widget.session.signedIn || _info.listChoice == null) return;
    final choice = ListChoice(
        state: _openOnly ? _info.openState?.key : null, general: _general);
    _keeping = _keeping.then((_) async {
      try {
        await widget.session.api.put(
            '/api/v1/boards/${widget.board.code}/list-choice', choice.toJson());
        if (general) widget.session.edited.chosen();
      } catch (e) {
        if (mounted) toast(context, '$e');
      }
    });
  }

  /// 처음 열거나 로그인 상태가 바뀌면 회원이 켜 둔 체크 버튼으로 맞춥니다.
  void _takeChoice(BoardInfo info) {
    final signedIn = widget.session.signedIn;
    if (widget.author != null ||
        info.listChoice == null ||
        _choiceTaken == signedIn) {
      return;
    }
    _choiceTaken = signedIn;
    final choice = info.listChoice!;
    final openOnly =
        info.openState != null && choice.state == info.openState!.key;
    if (openOnly == _openOnly && choice.general == _general) return;
    _openOnly = openOnly;
    _general = choice.general;
    _refresh();
  }

  void _find() {
    final q = _search.text.trim();
    final min = widget.session.minSearchWordLength;
    // 닉네임은 짧아도 찾습니다(서버와 같은 규칙).
    if (q.isNotEmpty &&
        _field != 'AUTHOR' &&
        !q.split(RegExp(r'\s+')).any((w) => w.runes.length >= min)) {
      setState(() => _error = '$min글자 이상인 낱말을 하나는 넣어 주세요.');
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
    widget.session.hiddenNotices.addListener(_noticesChanged);
    widget.session.edited.addListener(_edited);
    widget.renewed?.addListener(_refresh);
  }

  void _noticesChanged() => setState(() {});

  void _edited() => setState(() => widget.session.edited.renew(_rows));

  @override
  void dispose() {
    widget.session.removeListener(_loadInfo);
    widget.session.hiddenNotices.removeListener(_noticesChanged);
    widget.session.edited.removeListener(_edited);
    widget.renewed?.removeListener(_refresh);
    _search.dispose();
    _line.dispose();
    _pulled.dispose();
    super.dispose();
  }

  /// 내 권한(글쓰기 버튼을 보일지). 로그인 상태가 바뀌면 다시 불러옵니다.
  Future<void> _loadInfo() async {
    final info = await BoardInfo.load(widget.session.api, widget.board.code);
    if (!mounted) return;
    setState(() => _info = info);
    _takeChoice(info);
    unawaited(_askLineWait());
    if (widget.write && !_wrote) {
      _wrote = true;
      if (info.canWrite) {
        await _openOnce(_write);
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

  /// 한줄 게시판: 아직 쓸 수 없으면 까닭과 언제부터인지. 그동안 입력 칸 대신 보입니다.
  WriteWait? _lineWait;

  Future<void> _askLineWait() async {
    if (!widget.session.signedIn || !_info.canWriteLine) return;
    final wait = await postWait(widget.session.api, widget.board.code);
    // 묻는 사이 쓰기 시작한 줄은 가리지 않습니다.
    if (mounted && _line.text.isEmpty) setState(() => _lineWait = wait);
  }

  final _once = RequestKey();

  String get _lines => '/api/v1/boards/${widget.board.code}/lines';

  /// 한줄 게시판: 아래 입력 칸의 한 줄을 씁니다.
  Future<void> _writeLine() async {
    final text = _line.text.trim();
    if (text.isEmpty) return;
    try {
      await widget.session.api.postOnce(_once, _lines, {'text': text});
      widget.session.edited.posted();
      _line.clear();
      unawaited(_askLineWait());
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  bool _opening = false;

  /// 서버에 물어본 뒤에 여는 화면을 엽니다. 그동안 또 누른 것은 넘겨, 같은 화면이 두 개 열리지 않습니다.
  Future<void> _openOnce(Future<void> Function() open) async {
    if (_opening) return;
    _opening = true;
    try {
      await open();
    } finally {
      _opening = false;
    }
  }

  /// 내 한 줄을 고칩니다. PC에서 그사이 고친 것을 되돌리지 않게 지금 글을 다시 받아 엽니다.
  Future<void> _editLine(ArticleRow row) async {
    final TextEditingController input;
    try {
      final now = ArticleDetail.from(await widget.session.api
              .get('/api/v1/boards/${widget.board.code}/articles/${row.id}')
          as Map<String, dynamic>);
      if (now.editRefusal case final refusal?) {
        if (mounted) toast(context, refusal);
        return;
      }
      input = TextEditingController(text: now.title);
    } catch (e) {
      if (mounted) toast(context, '$e');
      return;
    }
    if (!mounted) return;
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
      widget.session.edited.article(row.id, text, secret: row.secret);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _deleteLine(ArticleRow row) async {
    if (!await confirm(context, '이 글을 삭제할까요?')) return;
    try {
      await widget.session.api
          .delete('/api/v1/boards/${widget.board.code}/articles/${row.id}');
      widget.session.edited.posted();
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  Future<void> _write() async {
    if (!await mayWrite(context, widget.session.api, widget.board.code) ||
        !mounted) {
      return;
    }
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

  /// 비회원의 글쓰기: 로그인하면 바로 글쓰기 화면을 엽니다(한줄 게시판은 목록 아래에 쓰는 칸이 생김).
  Future<void> _logInToWrite() async {
    await _logIn();
    if (!mounted || !widget.session.signedIn) return;
    final info = await BoardInfo.load(widget.session.api, widget.board.code);
    if (!mounted) return;
    setState(() => _info = info);
    if (info.canWrite && !info.oneLine) {
      await _write();
    } else if (!info.canWriteLine) {
      toast(context, '이 게시판에는 글을 쓸 수 없습니다.');
    }
  }

  bool _counted = false;

  /// 게시판을 연 것을 한 번 셉니다. 한 회원의 글만 모은 목록은 세지 않습니다.
  void _count() {
    if (_counted || widget.author != null) return;
    _counted = true;
    widget.session.screens?.show(CountedScreen.list,
        widget.board.name.isEmpty ? '글 목록' : widget.board.name);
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
            if (_openOnly && _info.openState != null)
              'state': _info.openState!.key,
            if (_general) 'general': 'true',
            if (_q.isNotEmpty) ...{'field': _field, 'q': _q},
          }).toString()) as Map<String, dynamic>;
      if (!current()) return;
      final page = (json['page'] as num?)?.toInt() ?? _page + 1;
      setState(() {
        // 더 있는 줄 알고 물었는데 앞의 쪽을 다시 주면 끝입니다.
        if (page <= _page) {
          _totalPages = _page;
          return;
        }
        if (_page == 0) {
          // 전체·그룹 공지(다른 게시판의 글)를 맨 위에.
          _rows.addAll(((json['globalNotices'] as List?) ?? const []).map((n) =>
              ArticleRow.from((n as Map)['article'] as Map<String, dynamic>,
                  notice: true, boardCode: n['boardCode'] as String?)));
          _rows.addAll(((json['notices'] as List?) ?? const []).map(
              (r) => ArticleRow.from(r as Map<String, dynamic>, notice: true)));
          _notices = [for (final row in _rows) row.id];
        }
        // 값을 내고 맨 위에 보이는 글은 공지 아래에(웹과 같이 글이 줄로 된 게시판만).
        if (_page == 0 && !_info.gallery && !_info.oneLine) {
          _rows.addAll(((json['top'] as List?) ?? const []).map((r) =>
              ArticleRow.from(r as Map<String, dynamic>,
                  paid: true, badges: json['badges'])));
        }
        _rows.addAll(((json['rows'] as List?) ?? const []).map((r) =>
            ArticleRow.from(r as Map<String, dynamic>,
                badges: json['badges'], pictures: json['pictures'])));
        _page = page;
        _totalPages = totalPagesOf(json);
        _stoppedAt = stoppedAt(json);
        _error = null;
      });
      _count();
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
      _stoppedAt = 0;
    });
    await _more();
  }

  /// 글 한 줄(갤러리 게시판에서는 공지만). 공지도 같은 모양이고 제목 앞의 표시만 다릅니다.
  Widget _tile(BuildContext context, ArticleRow row) {
    final api = widget.session.api;
    // 지나간 글(중고장터의 완료·보류·미판매, 서버 javaboard 0.7.60부터)은 제목 앞의 글자 상자로.
    final letter = row.badge?['letter'] as String?;
    final past =
        letter == null ? null : PastBox(letter, label: '${row.badge!['text']}');
    final small = past == null
        ? ArticleTile.metaStyle(context)
        : ArticleTile.metaStyle(context)?.copyWith(color: faintColor(context));
    final oneLine = _info.oneLine;
    return ReadBuilder(
        reads: widget.session.reads,
        post: row.id,
        builder: (context, read) => ArticleTile(
              read: read,
              title: row.title,
              whole: oneLine,
              past: past,
              mark: switch (row.badge) {
                null => null,
                _ when past != null => null,
                final badge when _info.skin == 'qna' =>
                  RewardMark('${badge['text']}', done: badge['done'] == true),
                final badge => SmallMark('${badge['text']}'),
              },
              comments: row.comments,
              // 끝난 글에서는 상자가 자물쇠를 대신합니다.
              secret:
                  row.secret && !(past != null && row.badge!['done'] == true),
              confirmedAd: row.confirmedAd,
              paid: row.paid,
              notice: row.notice,
              category: _info.categoryName(row.categoryId),
              depth: row.depth,
              meta: Row(children: [
                Flexible(
                    child: MemberName(row.author,
                        api: api,
                        // 글이 열리는 줄에서는 닉네임도 글을 엽니다(회원 메뉴는 글
                        // 안에서). 글 화면이 없는 한줄 게시판에서만 메뉴를 엽니다.
                        signedIn:
                            oneLine && !row.notice && widget.session.signedIn,
                        session: widget.session,
                        board: widget.board,
                        besideIcon: _info.namesBesideIcons,
                        style: small)),
                Text('  ${row.date}', style: small),
              ]),
              trailing: oneLine && row.mine && !row.notice
                  ? PopupMenuButton<String>(
                      tooltip: '내 글',
                      onSelected: (v) => v == 'edit'
                          ? _openOnce(() => _editLine(row))
                          : _deleteLine(row),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('수정')),
                        PopupMenuItem(value: 'delete', child: Text('삭제')),
                      ],
                    )
                  : null,
              // 한줄 게시판은 공지만 글 화면이 있습니다.
              onTap: oneLine && !row.notice
                  ? null
                  : () => _open(row.id, row.boardCode),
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

  /// 제목 줄의 아이콘: 사진 글만, 공지 숨기기, 내 게시판, 검색, 글쓰기(문의).
  List<Widget> _icons(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hidden = widget.session.hiddenNotices;
    final noticesHidden = _notices.every(hidden.contains);
    final favorites = widget.session.favorites;
    return [
      // 가끔 쓰는 것은 검색을 열었을 때만. 켜 둔 "사진 글만"은 끌 수 있게 늘 보입니다.
      if (_info.photoFilter && widget.author == null && (_searching || _photos))
        IconButton(
          tooltip: '사진 글만',
          isSelected: _photos,
          color: _photos ? colors.primary : faintColor(context),
          icon: const Icon(Icons.photo_outlined),
          onPressed: _togglePhotos,
        ),
      if (_notices.isNotEmpty && _searching)
        IconButton(
          tooltip: '공지 숨기기',
          isSelected: noticesHidden,
          color: noticesHidden ? colors.primary : faintColor(context),
          icon: const Icon(Icons.campaign_outlined),
          selectedIcon: const SlashedIcon(Icons.campaign_outlined),
          onPressed: () => hidden.hide(_notices, hidden: !noticesHidden),
        ),
      if (widget.author == null) ...[
        // 내 게시판에 넣고 빼는 별. 검색을 연 동안에는 위의 두 아이콘에 자리를 내줍니다(작은 폰에서도 이름이 보이게).
        if (!_searching)
          ListenableBuilder(
            listenable: favorites,
            builder: (context, _) {
              final on = favorites.contains(widget.board.code);
              return IconButton(
                tooltip: on ? '내 게시판에서 빼기' : '내 게시판에 넣기',
                icon: Icon(on ? Icons.star : Icons.star_border,
                    color: on ? colors.primary : null),
                onPressed: () async {
                  final refusal = await favorites.toggle(widget.board);
                  if (refusal != null && context.mounted) {
                    toast(context, refusal);
                  }
                },
              );
            },
          ),
        SearchToggle(
          open: _searching,
          onPressed: () =>
              _searching ? _closeSearch() : setState(() => _searching = true),
        ),
        if (!_searching && widget.session.signedIn)
          if (_info.canWrite && !_info.oneLine)
            WriteIcon('글쓰기', onPressed: () => _openOnce(_write))
          else if (_info.canAsk)
            WriteIcon('문의', onPressed: () => _openOnce(_ask)),
        if (!_searching && !widget.session.signedIn && _info.signInToWrite)
          WriteIcon('글쓰기', onPressed: () => _openOnce(_logInToWrite)),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final hidden = widget.session.hiddenNotices;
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
    return Scaffold(
      appBar: _tab
          ? null
          : AppBar(
              titleSpacing: 0,
              title: Text(widget.author == null
                  ? widget.board.name
                  : '${widget.author!.name}님의 글'),
              actionsPadding: const EdgeInsets.only(right: 4),
              actions: [
                // 아이콘 사이를 좁혀, 폭이 360인 폰에서도 게시판 이름이 잘리지 않게 합니다.
                for (final icon in _icons(context))
                  Align(
                      widthFactor: 40 / kMinInteractiveDimension, child: icon),
              ],
              bottom: !_searching
                  ? null
                  : PreferredSize(
                      preferredSize: const Size.fromHeight(SearchRow.height),
                      child: SearchRow(
                        controller: _search,
                        onFind: _find,
                        fields: _fields,
                        field: _field,
                        onField: (field) => setState(() => _field = field),
                      ),
                    ),
            ),
      bottomNavigationBar: widget.session.signedIn &&
              _info.canWriteLine &&
              widget.author == null
          ? _lineWait != null
              ? WriteWaitBox(_lineWait!,
                  onOver: () => setState(() => _lineWait = null))
              : SafeArea(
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
          : _tab
              ? null
              : ShellBar(session: widget.session),
      body: RefreshIndicator(
        onRefresh: () {
          _pulled.value++;
          return _refresh();
        },
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.extentAfter < 400) _more();
            return false;
          },
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: lines + 2,
            itemBuilder: (context, i) {
              // 맨 위는 게시판 상단 배너와 분류 단추, 체크 버튼(없으면 빈 칸).
              if (i == 0) {
                return Column(children: [
                  SiteBanners(
                      session: widget.session,
                      slot: 'BOARD_TOP',
                      reload: _pulled,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4)),
                  if (_info.categories.isNotEmpty && widget.author == null)
                    PickChips<int>(choices: [
                      (null, '전체'),
                      for (final each in _info.categories) (each.id, each.name),
                    ], picked: _category, onPick: _pick),
                  if (_info.openState != null && widget.author == null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(spacing: 8, children: [
                          if (_info.sellerFilter)
                            ListCheck('일반판매',
                                on: _general, onPressed: _toggleGeneral),
                          ListCheck('${_info.openState!.label}만',
                              on: _openOnly, onPressed: _toggleOpen),
                        ]),
                      ),
                    ),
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
                if (_loading) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (_error != null) {
                  return OpenFailure(_error!,
                      // 검색어가 짧다는 말에는 다시 받을 것이 없습니다.
                      onRetry: _error is String ? null : _more,
                      onLogIn: widget.session.signedIn ? null : _logIn);
                }
                return rows.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('글이 없습니다.', textAlign: TextAlign.center),
                      )
                    : _stoppedAt > 0 && _page >= _totalPages
                        ? SearchStopped(_stoppedAt)
                        : const SizedBox(height: 24);
              }
              return i < tiles.length
                  ? _tile(context, tiles[i])
                  : _cards(posts, (i - tiles.length) * columns, columns);
            },
          ),
        ),
      ),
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
          TextButton(onPressed: onWeb, child: const Text('로그인 없이 문의(웹으로 열림)')),
        ]),
      );
}
