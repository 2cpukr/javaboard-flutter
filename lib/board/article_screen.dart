import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../analytics/screen_analytics.dart';
import '../api/request_key.dart';
import '../auth/email_awaited.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../editor/article_write_screen.dart';
import '../giveaway/giveaway_form_screen.dart';
import '../giveaway/giveaway_line.dart';
import '../giveaway/giveaway_panel.dart';
import '../home/site_banners.dart';
import '../member/member_name.dart';
import '../photo/auth_image.dart';
import '../poll/poll_form_screen.dart';
import '../poll/poll_panel.dart';
import '../report/report_dialog.dart';
import '../widgets/confirm.dart';
import '../widgets/faint_color.dart';
import '../widgets/linked_text.dart';
import '../widgets/open_failure.dart';
import '../widgets/shown_values.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'article_body.dart';
import 'article_list_screen.dart';
import 'article_models.dart';
import 'link_summary.dart';
import 'attachment_list.dart';
import 'board_models.dart';
import 'chosen_answer.dart';
import 'comment_box.dart';
import 'comment_row.dart';
import 'feed_row.dart';
import 'held_ad.dart';
import 'read_posts.dart';
import 'relist.dart';
import 'reward_mark.dart';
import 'row_finder.dart';
import 'skin_panel.dart';
import 'vote_buttons.dart';
import 'word_box.dart';
import 'write_wait.dart';
import 'written_at.dart';

/// 글 보기: 위에 게시판 이름(누르면 그 게시판), 본문(서식·사진), 첨부 파일, 추천·비추천(게시판이
/// 쓸 때), 글쓴이 공개 프로필(있을 때만), 댓글(스크롤하면 더 불러오기)과 댓글 쓰기. 수정·삭제·답글·신고처럼
/// 글에 하는 것은 글 아래 한 줄의 아이콘입니다. 로그인하지 않았으면 로그인해야 되는 것을 그 자리에 알립니다. 글을 지우면 true를 돌려줍니다.
class ArticleScreen extends StatefulWidget {
  const ArticleScreen({
    super.key,
    required this.session,
    required this.boardCode,
    required this.articleId,
    this.boardName = '',
    this.board,
    this.fromList = false,
    this.commentId,
  });

  /// 게시판 정보(글 목록에서 올 때). 없으면 이 화면이 불러옵니다.
  final BoardInfo? board;

  final Session session;
  final String boardCode;

  /// 게시판 이름. 모르면 빈 문자열(게시판 정보에서 읽음).
  final String boardName;
  final int articleId;

  /// 이 게시판의 글 목록에서 열었는지(게시판 이름을 누르면 그 목록으로 돌아감).
  final bool fromList;

  /// 이 댓글의 자리를 바로 보입니다(알림이나 내 댓글에서 올 때).
  final int? commentId;

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  ArticleDetail? _article;
  final _comments = <Comment>[];
  int _commentPage = 1;
  int _commentPages = 1;
  bool _loadingComments = false;
  Object? _error;
  late BoardInfo? _board = widget.board;

  /// 답글을 달 댓글, 고칠 댓글(댓글 칸 위에 표시).
  Comment? _replyTo;
  Comment? _editing;

  String get _path =>
      '/api/v1/boards/${widget.boardCode}/articles/${widget.articleId}';

  BoardItem get _boardItem => BoardItem(widget.boardCode,
      widget.boardName.isEmpty ? _board?.name ?? '' : widget.boardName);

  @override
  void initState() {
    super.initState();
    _load(find: widget.commentId);
    if (_board == null) _loadBoard();
    _emailAwaited = widget.session.emailAwaited != null;
    widget.session.addListener(_sessionChanged);
  }

  /// 이메일 인증이 남아 댓글을 쓸 수 없는 회원인지.
  late bool _emailAwaited;

  /// 메일의 링크를 누르고 돌아오면 바로 댓글을 쓸 수 있게 내 권한을 다시 받습니다.
  void _sessionChanged() {
    final awaited = widget.session.emailAwaited != null;
    if (awaited == _emailAwaited) return;
    setState(() => _emailAwaited = awaited);
    if (!awaited && widget.session.signedIn) _reopen();
  }

  Future<void> _loadBoard() async {
    final board = await BoardInfo.load(widget.session.api, widget.boardCode);
    if (mounted) setState(() => _board = board);
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    _finder.dispose();
    _commentFocus.dispose();
    _pulled.dispose();
    super.dispose();
  }

  void _toast(String text) => toast(context, text);

  late final _finder = RowFinder()..addListener(() => setState(() {}));

  /// 로그인하고 돌아오면 이 글과 내 권한을 다시 받습니다.
  Future<void> _logIn() async {
    await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => LoginScreen(session: widget.session)));
    if (mounted && widget.session.signedIn) await _reopen();
  }

  Future<void> _reopen() async {
    setState(() => _error = null);
    await Future.wait([
      _load(find: _article == null ? widget.commentId : null),
      _loadBoard(),
    ]);
  }

  /// 이 게시판의 글 목록으로.
  void _openBoard() {
    final navigator = Navigator.of(context);
    if (widget.fromList) {
      navigator.maybePop();
      return;
    }
    navigator.push(MaterialPageRoute(
        builder: (_) =>
            ArticleListScreen(session: widget.session, board: _boardItem)));
  }

  bool? _scrapped;

  Future<void> _scrap() async {
    final on = _scrapped != true;
    try {
      final api = widget.session.api;
      await (on ? api.put('$_path/scrap') : api.delete('$_path/scrap'));
      if (!mounted) return;
      setState(() => _scrapped = on);
      _toast(on ? '스크랩했습니다.' : '스크랩을 지웠습니다.');
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  bool get _canReport => widget.session.signedIn && (_board?.reports ?? false);

  Future<void> _write({int? replyTo, ArticleDetail? editing}) async {
    if (editing == null &&
        !await mayWrite(context, widget.session.api, widget.boardCode)) {
      return;
    }
    if (!mounted) return;
    final id = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => ArticleWriteScreen(
        session: widget.session,
        boardCode: widget.boardCode,
        board: _board ?? const BoardInfo(),
        replyTo: replyTo,
        editing: editing,
      ),
    ));
    if (id == null || !mounted) return;
    if (editing != null) {
      await _load();
    } else {
      // 답글을 올리면 그 글을 엽니다.
      await _openArticle(id);
    }
  }

  Future<void> _openArticle(int id) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ArticleScreen(
            session: widget.session,
            boardCode: widget.boardCode,
            boardName: _boardItem.name,
            articleId: id,
            board: _board),
      ));

  /// 이 게시판에서 이름을 눌러 쓰는 쪽지에 넣을 글 제목(중고장터).
  String? get _about =>
      _board?.messagesNamePost ?? false ? _article?.title : null;

  bool _renewing = false;

  /// 수정을 누르면: PC에서 그사이 고친 것을 이 화면에 남은 옛 글로 되돌리지 않게 글과 댓글을 다시 받습니다.
  /// 받지 못하면 까닭을 알리고 false.
  Future<bool> _renewed({int? find}) async {
    if (_renewing) return false;
    _renewing = true;
    try {
      await _renew(find: find);
      return mounted;
    } catch (e) {
      if (mounted) _toast('$e');
      return false;
    } finally {
      _renewing = false;
    }
  }

  Future<void> _editArticle() async {
    if (_article?.editRefusal == null && !await _renewed()) return;
    final refusal = _article?.editRefusal;
    if (refusal != null) {
      _toast(refusal);
    } else {
      await _write(editing: _article);
    }
  }

  /// 수정할 수 없는 내 글을 비밀글로 바꾸거나 해제합니다.
  Future<void> _turnSecret(ArticleDetail article) async {
    if (!await confirm(context, article.secretAsk!,
        action: article.secret ? '비밀글 해제' : '비밀글로')) {
      return;
    }
    try {
      await widget.session.api
          .put('$_path/secret', {'secret': !article.secret});
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  /// 내 글의 댓글을 닫거나 다시 엽니다. 닫을 때만 묻습니다.
  Future<void> _turnComments() async {
    // 그 사이 댓글이 더 달려 이제는 닫을 수 있을지도 모릅니다.
    if (_article?.closeRefusal != null && !await _renewed()) return;
    final article = _article;
    if (article == null || !mounted) return;
    if (article.closeRefusal case final refusal?) return _toast(refusal);
    final closed = article.commentsClosed != null;
    if (!closed &&
        !await confirm(context, '댓글을 닫을까요? 다시 열 때까지 아무도 댓글과 답글을 쓰지 못합니다.',
            action: '댓글 닫기')) {
      return;
    }
    try {
      final path = '$_path/comments-closed';
      final api = widget.session.api;
      await (closed ? api.delete(path) : api.put(path));
      _typed = false;
      _replyTo = _editing = null;
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  Future<void> _editComment(Comment old) async {
    if (!await _renewed(find: old.id)) return;
    final now = _comments.where((c) => c.id == old.id).firstOrNull;
    if (now == null || now.deleted) {
      _toast('삭제된 댓글입니다.');
    } else if (now.reportedAd) {
      _toast('광고로 신고된 댓글은 수정할 수 없습니다.');
    } else {
      await _writeComment(editing: now);
    }
  }

  /// 투표나 추첨을 고치는 화면을 열고, 고쳤으면 알리고 글을 다시 불러옵니다.
  Future<void> _change(Future<Map<String, dynamic>?> Function() open) async {
    try {
      final done = await open();
      if (done == null || !mounted) return;
      _toast('${done['message'] ?? ''}');
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  Future<void> _editPoll() =>
      _change(() => PollFormScreen.edit(context, widget.session.api, _path));

  Future<void> _editGiveaway() => _change(() => GiveawayFormScreen.edit(context,
      widget.session.api, '/api/v1/boards/${widget.boardCode}', _path));

  Future<void> _deleteArticle() async {
    if (!await confirm(context, '이 글을 삭제할까요?')) {
      return;
    }
    try {
      await widget.session.api.delete(_path);
      widget.session.edited.posted();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  /// 내 글의 링크 요약을 지웁니다. 주소는 남습니다.
  Future<void> _removeSummary(LinkSummary summary) async {
    if (!await confirm(context, '요약을 지우고 주소만 보일까요?', action: '지우기')) return;
    try {
      await widget.session.api.delete(
          '$_path/link-summary?address=${Uri.encodeQueryComponent(summary.address)}');
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  /// 해외 링크의 자세한 내용. 처음 편 사람은 서버가 원문을 읽고 AI가 정리하는 동안 기다립니다.
  Future<LinkDetail> _openLink(LinkSummary summary) async =>
      LinkDetail.from(await widget.session.api.get(
          '$_path/link-detail?address=${Uri.encodeQueryComponent(summary.address)}',
          within: const Duration(seconds: 100)));

  Future<void> _deleteComment(Comment c) async {
    if (!await confirm(context, '이 댓글을 삭제할까요?')) return;
    try {
      await widget.session.api.delete('$_path/comments/${c.id}');
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  final _commentFocus = FocusNode();

  /// 지금 새 댓글을 쓸 수 없으면 까닭과 언제부터인지. 쓰던 것이 있으면 칸을 닫지 않습니다(보낼 때 서버가 알림).
  WriteWait? get _commentWait {
    final wait = _article?.commentWait;
    return wait == null || wait.over || _typed ? null : wait;
  }

  /// 댓글 칸에 쓰던 것이 있는지. 있으면 버리기 전에 묻습니다.
  bool _typed = false;

  Future<bool> _dropTyped() async =>
      !_typed ||
      await confirm(context, '쓰던 댓글을 버릴까요?', action: '버리기', keep: '계속 쓰기');

  /// 댓글 칸에서 [replyTo]에 답글을 쓰거나 [editing]을 고칩니다. 새 댓글로 쓰던 글은 답글로 이어지고,
  /// 고치던 글은 이어지지 않습니다.
  Future<void> _writeComment({Comment? replyTo, Comment? editing}) async {
    if (editing == null) {
      if (_commentWait case final wait?) return tellWait(context, wait);
    }
    final keeps = _editing == null && editing == null;
    if (!keeps && !await _dropTyped() || !mounted) return;
    setState(() {
      _typed = keeps && _typed;
      _replyTo = replyTo;
      _editing = editing;
    });
    _commentFocus.requestFocus();
    // 올라오는 자판이 답하거나 고칠 댓글을 가리지 않게, 댓글 칸 위에 보입니다.
    if (replyTo ?? editing case final about?) {
      unawaited(_finder.show(about.id));
    }
  }

  final _once = RequestKey();

  /// 댓글을 보냅니다(새 댓글, 답글, 수정). 실패하면 이유를 던집니다.
  Future<void> _sendComment(
      String content, bool secret, CommentMedia media) async {
    final api = widget.session.api;
    final editing = _editing;
    var id = editing?.id;
    if (editing != null) {
      final address = '$_path/comments/${editing.id}';
      final comment = {
        'content': content,
        'secret': secret,
        if (media.removePhoto) 'removePhoto': true,
        if (media.removeVideo) 'removeVideo': true,
        if (media.videoUrl != null) 'videoUrl': media.videoUrl,
      };
      final photo = media.photo;
      await (photo == null
          ? api.put(address, comment)
          : api.sendWithFiles('PUT', address, 'comment', comment, [photo],
              fileField: 'photo'));
      widget.session.edited.comment(editing.id, content);
    } else {
      final comment = {
        'content': content,
        'secret': secret,
        if (_replyTo != null) 'parentId': _replyTo!.id,
        if (media.videoUrl != null) 'videoUrl': media.videoUrl,
      };
      final photo = media.photo;
      final sent = await (photo == null
          ? api.postOnce(_once, '$_path/comments', comment)
          : api.sendWithFiles(
              'POST', '$_path/comments', 'comment', comment, [photo],
              fileField: 'photo', once: _once));
      id = ((sent as Map?)?['id'] as num?)?.toInt();
    }
    if (!mounted) return;
    _commentFocus.unfocus();
    setState(() {
      _typed = false;
      _replyTo = null;
      _editing = null;
    });
    // 댓글 칸은 바로 비우고, 보낸 댓글은 받는 대로 보입니다.
    unawaited(_load(find: id));
  }

  /// 지난번에 이 글을 읽었을 때의 기록. 이번에 들어와 있는 동안 그대로 두고, 그 뒤의 댓글에 "N"을 붙입니다.
  ReadPost? _before;
  bool _opened = false;

  /// 지금까지 본 댓글을 읽은 글 기록에 남깁니다. 더 불러온 댓글도 본 것이 됩니다.
  void _markRead(int count) {
    final reads = widget.session.reads;
    if (!reads.ready) {
      // 앱을 켜자마자(푸시 등) 연 글: 기기의 기록을 읽은 뒤에. 글은 기다리지 않고 보입니다.
      reads.loaded.then((_) {
        if (mounted) setState(() => _markRead(count));
      });
      return;
    }
    if (!_opened) {
      _opened = true;
      _before = reads[widget.articleId];
    }
    // 댓글이 있는데 하나도 안 보이면(회원에게만 보이는 댓글) 수만 압니다.
    var last = reads[widget.articleId]?.last ?? (count == 0 ? 0 : null);
    for (final c in _comments) {
      if (last == null || c.id > last) last = c.id;
    }
    reads.add(widget.articleId, (comments: count, last: last));
  }

  bool _isNew(Comment c) {
    final last = _before?.last;
    return last != null && c.id > last && !c.mine && !c.deleted;
  }

  /// 당겨서 새로 고칠 때 울립니다(배너도 새로 받게).
  final _pulled = ValueNotifier(0);

  /// 당겨서 새로 고침: 지금까지 보던 댓글은 모두 본 것입니다.
  Future<void> _refresh() {
    _pulled.value++;
    _opened = false;
    _commentPage = 1;
    return _load();
  }

  /// 글과 댓글을 받습니다. 댓글은 지금까지 연 쪽까지, [find]가 있으면 그 댓글이 나올 때까지 받아 한 번에
  /// 바꾸므로 보던 자리가 그대로입니다. [find]는 찾으면 그 자리를 보입니다.
  Future<void> _load({int? find}) async {
    try {
      await _renew(find: find);
      if (mounted && find != null && _comments.any((c) => c.id == find)) {
        unawaited(_finder.show(find));
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// 댓글을 한꺼번에 묻는 쪽 수.
  static const _pagesAtOnce = 6;

  /// [_load]가 받는 일. 받지 못하면 까닭을 던지고 보던 글은 그대로 둡니다.
  Future<void> _renew({int? find}) async {
    final json = await widget.session.api.get(_path) as Map<String, dynamic>;
    final article = ArticleDetail.from(json);
    var page = article.comments;
    final comments = [...page.items];
    final ids = {for (final c in comments) c.id};
    // 채택된 답변은 질문 아래에도 보이므로 함께 찾습니다.
    final chosen = SkinPanel.chosenId(article.skin);
    bool missing() => [find, chosen].nonNulls.any((id) => !ids.contains(id));
    // 보던 글에 막 쓴 댓글은 대개 맨 끝이라 처음부터 여러 쪽을 함께 묻고, 처음 여는 글(알림에서 온 댓글)은
    // 앞쪽일 수 있어 한 쪽부터 두 배씩 늘려 묻습니다.
    var ahead = _article == null ? 1 : _pagesAtOnce;
    while (
        mounted && page.hasMore && (page.current < _commentPage || missing())) {
      final from = page.current;
      final seen = _commentPage - from;
      final count = min(missing() ? max(ahead, seen) : seen,
          min(page.total - from, _pagesAtOnce));
      ahead *= 2;
      for (final next in await Future.wait(
          [for (var i = 1; i <= count; i++) _commentsOf(from + i)])) {
        // 그사이 댓글이 지워져 쪽이 줄었으면 서버가 마지막 쪽을 다시 줍니다.
        comments.addAll(next.items.where((c) => ids.add(c.id)));
        page = next;
      }
      if (page.current <= from) break;
    }
    if (!mounted) return;
    setState(() {
      _article = article;
      _scrapped = article.scrapped;
      _comments
        ..clear()
        ..addAll(comments);
      _commentPage = page.current;
      _commentPages = page.total;
      _error = null;
      _markRead(article.comments.count);
    });
    widget.session.edited.counted(article.id, article.comments.count);
    _count(article);
  }

  bool _counted = false;

  /// 글을 연 것을 한 번 셉니다. 서버가 보낼 이름을 주지 않는 글(비밀글 등)은 세지 않습니다.
  void _count(ArticleDetail article) {
    if (_counted) return;
    _counted = true;
    if (article.analyticsTitle case final title?) {
      widget.session.screens?.show(CountedScreen.post, title);
    }
  }

  Future<CommentPage> _commentsOf(int page) async => CommentPage.from(
      await widget.session.api.get('$_path/comments?page=$page')
          as Map<String, dynamic>);

  /// 질문답변: 이 댓글을 답변으로 채택합니다(한 번만).
  Future<void> _choose(Comment c) async {
    final question = _article?.skin['question'] as Map?;
    if (!await confirm(
        context,
        SkinPanel.asked(
            '이 답변을 채택할까요? 채택은 한 번만 할 수 있습니다.', question?['chooseNote']),
        action: '채택')) {
      return;
    }
    try {
      await widget.session.api.post('$_path/answer', {'commentId': c.id});
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  Future<void> _moreComments() async {
    if (_loadingComments || _commentPage >= _commentPages) return;
    setState(() => _loadingComments = true);
    try {
      final page = await _commentsOf(_commentPage + 1);
      // 그새 글을 다시 받아 이미 들어 있으면 두 번 넣지 않습니다.
      if (!mounted || page.current != _commentPage + 1) return;
      setState(() {
        _comments.addAll(page.items);
        _commentPage = page.current;
        _commentPages = page.total;
        _markRead(page.count);
      });
    } catch (_) {
      // 다음 스크롤에 다시 시도합니다.
    } finally {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_typed,
        onPopInvokedWithResult: (popped, _) async {
          if (!popped && await _dropTyped() && context.mounted) {
            Navigator.of(context).pop();
          }
        },
        child: _screen(context),
      );

  Widget _screen(BuildContext context) {
    final article = _article;
    final board = _boardItem;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: board.name.isEmpty
            ? null
            : InkWell(
                onTap: _openBoard,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                  child: Text(board.name),
                ),
              ),
        actions: [
          if (article != null && !article.secret)
            IconButton(
              tooltip: 'URL',
              icon: const Icon(Icons.link),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(
                    text: widget.session
                        .shareUrl(widget.boardCode, widget.articleId)));
                if (mounted) _toast('글 주소를 복사했습니다.');
              },
            ),
          // 내 글은 마이페이지 "내 글"에 모이므로 웹처럼 스크랩을 두지 않습니다.
          if (article != null &&
              widget.session.signedIn &&
              !article.mine &&
              _scrapped != null)
            IconButton(
              tooltip: _scrapped! ? '스크랩 취소' : '스크랩',
              icon: Icon(_scrapped! ? Icons.bookmark : Icons.bookmark_border),
              onPressed: _scrap,
            ),
        ],
      ),
      bottomNavigationBar: article == null
          ? null
          : !widget.session.signedIn
              ? null
              : article.canComment && _editing == null && _commentWait != null
                  ? WriteWaitBox(_commentWait!, onOver: () => setState(() {}))
                  : article.canComment
                      ? CommentBox(
                          key: ValueKey(_editing),
                          focusNode: _commentFocus,
                          replyTo: _replyTo,
                          editing: _editing,
                          editingPhoto: _editing?.imageId == null
                              ? null
                              : AuthImage(
                                  '$_path/comment-images/${_editing!.imageId}?size=small',
                                  api: widget.session.api,
                                  cover: true),
                          secretChoice: _board?.secretComments ?? false,
                          secretReplies: _board?.secretCommentsShared ?? false,
                          secretReaders: _editing != null
                              ? null
                              : _board?.secretReaders(
                                  ownPost: article.mine, to: _replyTo),
                          photos: _board?.commentPhotos ?? false,
                          videos: _board?.commentVideos ?? false,
                          maxLength: widget.session.maxCommentLength,
                          onCancel: () => setState(() {
                            _typed = _editing == null && _typed;
                            _replyTo = null;
                            _editing = null;
                          }),
                          onTyped: (typed) => setState(() => _typed = typed),
                          onSend: _sendComment,
                        )
                      : null,
      body: _error != null
          ? Center(
              child: OpenFailure(_error!,
                  onRetry: _reopen,
                  onLogIn: widget.session.signedIn ? null : _logIn))
          : article == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 400 && !_finder.seeking) {
                        _moreComments();
                      }
                      return false;
                    },
                    child: ListView(
                      controller: _finder.scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        ..._header(context, article),
                        if (_chosen case final chosen?)
                          ChosenAnswer(chosen,
                              onFind: () => _finder.show(chosen.id)),
                        if (article.files.isNotEmpty) ...[
                          AttachmentList(
                              files: article.files,
                              api: widget.session.api,
                              canDownload: article.canDownload),
                          const SizedBox(height: 16),
                        ],
                        if (_extras(article) case final extras
                            when extras.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Wrap(spacing: 16, runSpacing: 4, children: [
                              for (final extra in extras)
                                Text('${extra['label']}: ${extra['value']}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                            fontWeight: FontWeight.w600)),
                            ]),
                          ),
                        if (article.giveaway != null) ...[
                          const GiveawayLine(),
                          GiveawayPanel(
                              api: widget.session.api,
                              articlePath: _path,
                              giveaway: article.giveaway!,
                              besideIcon: _board?.namesBesideIcons ?? false,
                              onEdit: _editGiveaway,
                              onReload: _load),
                          const SizedBox(height: 16),
                        ],
                        if (article.signature.isNotEmpty) ...[
                          const Divider(height: 24),
                          LinkedText(article.signature,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                      color: Theme.of(context).hintColor)),
                          const SizedBox(height: 16),
                        ],
                        if (article.authorBio != null &&
                            article.authorBio!.isNotEmpty)
                          AuthorBio(
                              name: article.author.name,
                              parts: article.authorBio!),
                        _postEnd(article),
                        _commentsTitle(context, article.comments.count),
                        for (final c in _comments) _comment(context, c),
                        if (_loadingComments)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_commentPage < _commentPages)
                          // 화면이 짧아 스크롤할 수 없을 때를 위한 버튼.
                          TextButton(
                            onPressed: _moreComments,
                            child: const Text('댓글 더 보기'),
                          ),
                        if (!widget.session.signedIn &&
                            article.comments.membersOnly)
                          _SignInLine(
                              '', '하면 댓글 ${article.comments.count}개를 볼 수 있습니다.',
                              onTap: _logIn)
                        else if (article.commentsClosed case final closed?)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: Text(closed,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant)),
                          )
                        else if (!widget.session.signedIn)
                          _SignInLine('댓글을 쓰려면 ', '하세요.', onTap: _logIn)
                        else if (_emailAwaited && !article.canComment)
                          EmailAwaitedLine(session: widget.session),
                        SiteBanners(
                            session: widget.session,
                            slot: 'COMMENTS_BOTTOM',
                            reload: _pulled,
                            padding: const EdgeInsets.only(top: 16)),
                      ],
                    ),
                  ),
                ),
    );
  }

  /// 채택된 답변(질문 아래에 한 번 더 보임). 없으면 null.
  Comment? get _chosen {
    final id = SkinPanel.chosenId(_article?.skin ?? const {});
    return id == null
        ? null
        : _comments
            .where((c) => c.id == id && !c.deleted && !c.hidden)
            .firstOrNull;
  }

  /// 추천을 누른 뒤의 상태와 그 글(글을 다시 읽으면 새 글의 것이 이깁니다).
  (ArticleDetail, ArticleVotes)? _voted;

  ArticleVotes? _votesOf(ArticleDetail article) =>
      identical(_voted?.$1, article) ? _voted!.$2 : article.votes;

  /// 글 아래의 한 줄(웹과 같음): 왼쪽에 추천, 오른쪽 끝에 이 글에 할 수 있는 것을 네모 칸의 이름으로([WordBox]). 자리가
  /// 모자라면 다음 줄로 내려갑니다.
  Widget _postEnd(ArticleDetail article) {
    final actions = <(String, VoidCallback)>[
      if (article.mine) ('삭제', _deleteArticle),
      if (article.mine && article.canCloseComments)
        (article.commentsClosed == null ? '댓글 닫기' : '댓글 열기', _turnComments),
      if (article.mine && article.secretAsk != null)
        (article.secret ? '비밀글 해제' : '비밀글로', () => _turnSecret(article)),
      if (!article.mine && _canReport)
        (
          '신고',
          () => showReportDialog(context, widget.session.api, '$_path/report')
        ),
      if (article.canReply && (_board?.canReply ?? false))
        ('답글', () => _write(replyTo: article.id)),
      if (article.mine) ('수정', _editArticle),
    ];
    final votes = article.mine ? null : _votesOf(article);
    if (votes == null && actions.isEmpty) {
      return const SizedBox(height: 8);
    }
    return Column(children: [
      SizedBox(
        width: double.infinity,
        child: OverflowBar(
          alignment: MainAxisAlignment.spaceBetween,
          overflowAlignment: OverflowBarAlignment.end,
          children: [
            if (votes != null)
              VoteButtons(
                  api: widget.session.api,
                  articlePath: _path,
                  votes: votes,
                  onChanged: (now) => setState(() => _voted = (article, now)))
            else
              const SizedBox.shrink(),
            Wrap(alignment: WrapAlignment.end, children: [
              for (final (name, press) in actions) WordBox(name, onTap: press),
            ]),
          ],
        ),
      ),
      Divider(
          height: 16,
          color: Theme.of(context).colorScheme.surfaceContainerHigh),
    ]);
  }

  /// "댓글 6"과, 지난번에 읽은 뒤 달린 것이 있으면 "새 댓글 2"(누르면 그 가운데 첫 댓글로).
  Widget _commentsTitle(BuildContext context, int count) {
    final style = Theme.of(context)
        .textTheme
        .bodyMedium
        ?.copyWith(color: faintTextColor(context));
    final fresh = _comments.where(_isNew).toList();
    return SizedBox(
      height: 40,
      child: Row(children: [
        Text('댓글 $count', style: style),
        if (fresh.isNotEmpty)
          InkWell(
            onTap: () => _finder.show(fresh.first.id),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: Text('새 댓글 ${fresh.length}',
                  style: ArticleTile.metaStyle(context)
                      ?.copyWith(color: faintTextColor(context))),
            ),
          ),
      ]),
    );
  }

  /// 스킨 칸의 값. 제목 아래의 채택 포인트와 구인 줄의 마감일은 이미 보여서 뺍니다.
  static List<Map<String, dynamic>> _extras(ArticleDetail article) {
    final shown = {
      if (SkinPanel.reward(article.skin) > 0 ||
          SkinPanel.overReward(article.skin) > 0)
        '채택 포인트',
      if (article.skin['job'] != null) '마감일',
    };
    return [
      for (final extra in article.extras)
        if (!shown.contains(extra['label'])) extra,
    ];
  }

  /// AI가 광고로 보고 닫은 내 글이나 댓글: 광고가 아니라고 관리자에게 알립니다.
  Future<void> _notAd({Comment? comment}) async {
    final of = comment == null ? _path : '$_path/comments/${comment.id}';
    try {
      await widget.session.api.post('$of/not-ad');
      if (!mounted) return;
      _toast('관리자에게 알렸습니다.');
      await _load();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  List<Widget> _header(BuildContext context, ArticleDetail article) {
    final theme = Theme.of(context);
    final small = ArticleTile.metaStyle(context);
    final faint = small?.copyWith(color: faintTextColor(context));
    final over = SkinPanel.overReward(article.skin);
    final reward = over > 0 ? over : SkinPanel.reward(article.skin);
    final signedIn = widget.session.signedIn;
    final votes = _votesOf(article);
    return [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: WordText(
            article.title,
            lead: !article.secret
                ? null
                : Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: article.confirmedAd
                        ? const AdMark()
                        : Icon(Icons.lock_outline,
                            size: 20,
                            semanticLabel: '비밀글',
                            color: small?.color),
                  ),
            style: theme.textTheme.titleLarge?.copyWith(
                fontSize: 20, fontWeight: FontWeight.w500, height: 1.35),
          ),
        ),
      ]),
      // 제목이 좁아지지 않게 제 줄에.
      if (reward > 0)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: RewardLine(commas(reward),
              note: SkinPanel.rewardNote(article.skin),
              done: over > 0 || SkinPanel.chosenId(article.skin) != null),
        ),
      if (!signedIn) const SizedBox(height: 8),
      // 한 줄에 다 안 들어가면(작은 폰, 큰 글자) 다음 줄로 내립니다.
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        MemberName(article.author,
            api: widget.session.api,
            signedIn: signedIn,
            session: widget.session,
            board: _boardItem,
            about: _about,
            besideIcon: _board?.namesBesideIcons ?? false,
            roomy: true,
            style: small),
        Text(
            [
              '${signedIn ? '' : '  '}${withoutThisYear(article.writtenAt)}',
              '조회 ${article.views}',
              if (votes != null && votes.recommend) '추천 ${votes.recommends}',
              if (votes != null && votes.disrecommend)
                '비추천 ${votes.disrecommends}',
              if (article.edited) '수정됨',
            ].join('   '),
            style: faint),
      ]),
      Divider(
          height: signedIn ? 14 : 28,
          color: theme.colorScheme.surfaceContainerHigh),
      if (article.heldAd case final held?) HeldAdBox(held, onNotAd: _notAd),
      SkinPanel(
          api: widget.session.api,
          articlePath: _path,
          skin: article.skin,
          manage: article.manage,
          onChanged: _load,
          onRelist: () => openRelist(context, widget.session,
              boardCode: widget.boardCode,
              boardName: _boardItem.name,
              articleId: article.id),
          onOpen: (id) => _openArticle(id)),
      // 투표는 놓치지 않게 본문보다 먼저(웹과 같음).
      if (article.poll != null) ...[
        PollPanel(
            api: widget.session.api,
            articlePath: _path,
            poll: article.poll!,
            onEdit: _editPoll,
            onGone: _load),
        const SizedBox(height: 16),
      ],
      ArticleBody(
          article: article,
          api: widget.session.api,
          onRemoveSummary: _removeSummary,
          onOpenLink: _openLink),
      const SizedBox(height: 24),
    ];
  }

  Widget _comment(BuildContext context, Comment c) {
    final canReply = c.canReply &&
        !c.deleted &&
        !c.hidden &&
        widget.session.signedIn &&
        (_article?.canComment ?? false);
    final skin = _article?.skin ?? const <String, dynamic>{};
    // 답글 아이콘 말고는 ⋮ 메뉴 하나에(작은 화면에 글자 버튼이 늘어서지 않게).
    final menu = <(String, String, VoidCallback)>[
      if (c.mine && !c.hidden) ...[
        if (_article?.commentsClosed == null)
          ('edit', '수정', () => _editComment(c)),
        ('delete', '삭제', () => _deleteComment(c)),
      ],
      if (!c.mine && !c.hidden && !c.author.bySite && _canReport)
        (
          'report',
          '신고',
          () => showReportDialog(
              context, widget.session.api, '$_path/comments/${c.id}/report')
        ),
    ];
    final row = CommentRow(
      c,
      session: widget.session,
      board: _boardItem,
      photoPath: '/api/v1/boards/${widget.boardCode}/${widget.articleId}'
          '/comment-images/${c.imageId}',
      about: _about,
      besideIcon: _board?.namesBesideIcons ?? false,
      isNew: _isNew(c),
      chosen: SkinPanel.chosenId(skin) == c.id,
      onChoose: !c.mine && !c.hidden && !c.deleted && SkinPanel.canChoose(skin)
          ? () => _choose(c)
          : null,
      onReply: canReply ? () => _writeComment(replyTo: c) : null,
      menu: menu,
      onNotAd: () => _notAd(comment: c),
    );
    return Padding(
      padding: EdgeInsets.only(left: c.reply ? 20 : 0),
      child: _finder.mark(context, c.id, row),
    );
  }
}

/// 로그인하면 할 수 있는 것을 알리는 한 줄: [before] "로그인" [after]. 누르면 로그인 화면.
class _SignInLine extends StatelessWidget {
  const _SignInLine(this.before, this.after, {required this.onTap});

  final String before;
  final String after;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: TextButton(
        onPressed: onTap,
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: before),
            TextSpan(
                text: '로그인',
                style: TextStyle(color: theme.colorScheme.primary)),
            TextSpan(text: after),
          ]),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// 글 아래 "OOO 프로필" 칸(웹과 같음). 빈 프로필이면 만들지 않습니다.
class AuthorBio extends StatelessWidget {
  const AuthorBio({super.key, required this.name, required this.parts});

  final String name;
  final List<TextPart> parts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$name 프로필',
              style: theme.textTheme.labelSmall
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          LinkedText(parts, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
