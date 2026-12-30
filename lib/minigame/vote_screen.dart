import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../board/write_wait.dart';
import '../widgets/confirm.dart';
import '../widgets/faint_color.dart';
import '../widgets/note_button.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'vote_candidate_row.dart';
import 'vote_form.dart';
import 'vote_models.dart';
import 'vote_today.dart';

/// A vs B(웹 /games/vote와 같은 규칙): 지금 걸린 둘 중 하나를 고르고, 다음에 걸릴 vs를 올리고 추천합니다.
/// 무엇을 누르든 서버가 바뀐 화면을 함께 돌려줍니다.
class VoteScreen extends StatefulWidget {
  const VoteScreen({super.key, required this.session, this.pickPhoto});

  final Session session;

  /// 사진 고르기(테스트에서 바꿈).
  final Future<UploadFile?> Function()? pickPhoto;

  @override
  State<VoteScreen> createState() => _VoteScreenState();
}

class _VoteScreenState extends State<VoteScreen> {
  static const _path = '/api/v1/games/vote';

  VoteView? _view;
  Object? _failed;

  /// 받아 둔 vs의 쪽. 더보기를 누르면 이어 붙입니다.
  final _pages = <int, List<VoteCandidate>>{};
  bool _missed = false;
  bool _allPast = false;
  bool _busy = false;

  /// 고치고 있는 내 vs.
  int? _editing;

  /// 화면을 바꿔 물을 때마다 1씩 늘립니다. 그 전에 물은 답은 버립니다.
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _at(int page) =>
      '?page=$page${_missed ? '&missed=true' : ''}${_allPast ? '&past=all' : ''}';

  Future<void> _load() async {
    final turn = ++_turn;
    if (_failed != null) setState(() => _failed = null);
    try {
      final view = VoteView.from(await widget.session.api.get('$_path${_at(1)}')
          as Map<String, dynamic>);
      if (!mounted || turn != _turn) return;
      setState(() {
        _pages.clear();
        _show(view);
      });
    } catch (e) {
      if (!mounted || turn != _turn) return;
      _view == null ? setState(() => _failed = e) : toast(context, '$e');
    }
  }

  void _show(VoteView view) {
    _view = view;
    _pages[view.page] = view.candidates;
    _pages.removeWhere((page, _) => page > view.pages);
  }

  /// 받아 둔 vs를 차례로. 추천으로 순서가 바뀌어 두 쪽에 걸친 것은 한 번만.
  List<VoteCandidate> get _rows {
    final seen = <int>{};
    return [
      for (final page in _pages.keys.toList()..sort())
        for (final row in _pages[page]!)
          if (seen.add(row.id)) row,
    ];
  }

  Future<void> _more() => _run(() async {
        final page = _pages.keys.reduce((a, b) => a > b ? a : b) + 1;
        final view = VoteView.from(await widget.session.api
            .get('$_path${_at(page)}') as Map<String, dynamic>);
        return (null, view);
      });

  Future<void> _morePast() async {
    _allPast = true;
    await _run(() async => (
          null,
          VoteView.from(await widget.session.api.get('$_path${_at(1)}')
              as Map<String, dynamic>)
        ));
  }

  void _tab(bool missed) {
    if (missed == _missed) return;
    setState(() {
      _missed = missed;
      _editing = null;
    });
    _load();
  }

  /// 서버에 보내고 돌려받은 화면을 보입니다. 거절되면 까닭을 알리고(그사이 바뀐 것일 수 있어) 화면을 다시 받습니다.
  Future<void> _run(Future<(String?, VoteView)> Function() call) async {
    if (_busy) return;
    final turn = _turn;
    setState(() => _busy = true);
    try {
      final (message, view) = await call();
      if (!mounted) return;
      if (message != null) toast(context, message);
      if (turn == _turn) setState(() => _show(view));
    } catch (e) {
      if (!mounted) return;
      toast(context, '$e');
      if (e is ApiException && !e.temporary) _load();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static (String?, VoteView) _done(Object? json) => (
        (json as Map)['message'] as String?,
        VoteView.from(json['state'] as Map<String, dynamic>)
      );

  /// [id]가 있는 쪽. 누른 뒤에도 그 쪽을 다시 받습니다.
  int _pageOf(int id) => _pages.entries
      .firstWhere((e) => e.value.any((row) => row.id == id),
          orElse: () => _pages.entries.first)
      .key;

  /// 로그인하지 않았으면 로그인 화면을 열고 false.
  Future<bool> _signedIn() async {
    if (widget.session.signedIn) return true;
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => LoginScreen(session: widget.session)));
    if (ok == true) _load();
    return false;
  }

  Future<void> _vote(String side) async {
    if (!await _signedIn()) return;
    final id = _view!.today.id;
    await _run(() async => _done(await widget.session.api
        .post('$_path${_at(1)}', {'vote': id, 'choice': side})));
  }

  Future<void> _recommend(VoteCandidate row) async {
    if (!await _signedIn()) return;
    await _run(() async => _done(await widget.session.api.post(
        '$_path/candidates/${row.id}/recommend${_at(_pageOf(row.id))}',
        {'on': !row.recommended, 'seen': row.edits})));
  }

  Future<void> _report(int id, int seen, String question) async {
    if (!await confirm(context, question, action: '신고')) return;
    await _run(() async => _done(await widget.session.api.post(
        '$_path/candidates/$id/report${_at(_pageOf(id))}', {'seen': seen})));
  }

  Future<void> _delete(VoteCandidate row) async {
    if (!await confirm(context, '이 vs를 삭제할까요?')) return;
    await _run(() async => _done(await widget.session.api
        .delete('$_path/candidates/${row.id}${_at(_pageOf(row.id))}')));
  }

  /// 올리거나(새 vs) 고칩니다. 거절되면 까닭은 칸 아래에 보이게 그대로 던집니다.
  Future<void> _send(VoteWords words, {int? editing}) async {
    final (message, view) = _done(await words.send(
        widget.session.api,
        editing == null ? 'POST' : 'PUT',
        editing == null
            ? '$_path/candidates${_at(1)}'
            : '$_path/candidates/$editing${_at(_pageOf(editing))}'));
    if (!mounted) return;
    if (message != null) toast(context, message);
    setState(() {
      _editing = null;
      _show(view);
    });
  }

  @override
  Widget build(BuildContext context) {
    final view = _view;
    return Scaffold(
      appBar: AppBar(title: const Text('A vs B'), actions: [
        if (view != null && view.rules.isNotEmpty)
          NoteButton(about: 'A vs B', note: view.rules.join('\n')),
        const SizedBox(width: 4),
      ]),
      body: view == null
          ? LoadingBody(error: _failed, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    VoteTodayBox(view.today,
                        api: widget.session.api,
                        onVote: _busy ? null : _vote,
                        onReport: view.today.candidateId != null &&
                                widget.session.signedIn &&
                                !_busy
                            ? () => _report(view.today.candidateId!, 0,
                                view.today.askReport ?? '지금 걸린 vs를 신고할까요?')
                            : null),
                    const SizedBox(height: 22),
                    _tabs(context),
                    ..._candidates(view),
                    if (view.past.isNotEmpty) ..._past(context, view),
                  ]),
            ),
    );
  }

  Widget _tabs(BuildContext context) {
    final theme = Theme.of(context);
    Widget tab(String name, bool missed) => Semantics(
          button: true,
          selected: _missed == missed,
          child: InkWell(
            onTap: () => _tab(missed),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.only(right: 16),
              child: Text(name,
                  style: _missed == missed
                      ? theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600)
                      : theme.textTheme.bodyLarge
                          ?.copyWith(color: faintTextColor(context))),
            ),
          ),
        );
    // 큰 글자에서는 순서 안내를 다음 줄로.
    return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            IntrinsicWidth(child: tab('다음 vs', false)),
            IntrinsicWidth(child: tab('미진행', true)),
          ]),
          Text(_missed ? '최근 순' : '추천 많은 순', style: _faint(context)),
        ]);
  }

  static TextStyle? _faint(BuildContext context) => Theme.of(context)
      .textTheme
      .bodySmall
      ?.copyWith(color: faintTextColor(context));

  List<Widget> _candidates(VoteView view) {
    final signedIn = widget.session.signedIn;
    final rows = _rows;
    final last = _pages.keys.reduce((a, b) => a > b ? a : b);
    return [
      if (rows.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Text(_missed ? '미진행 vs가 없습니다.' : '아직 vs가 없습니다.',
              textAlign: TextAlign.center),
        ),
      for (final row in rows)
        if (row.id == _editing)
          VoteForm(
            key: ValueKey('edit ${row.id}'),
            session: widget.session,
            editing: row,
            maxBytes: view.photoMaxBytes,
            pickPhoto: widget.pickPhoto,
            onSend: (words) => _send(words, editing: row.id),
            onCancel: () => setState(() => _editing = null),
          )
        else
          VoteCandidateRow(
            row,
            key: ValueKey(row.id),
            api: widget.session.api,
            missed: _missed,
            onRecommend: _busy ? null : () => _recommend(row),
            onEdit: row.editable && signedIn
                ? () => setState(() => _editing = row.id)
                : null,
            onDelete: row.mine && signedIn ? () => _delete(row) : null,
            onReport: signedIn && !row.mine && !_missed
                ? () => _report(row.id, row.edits, view.askReport)
                : null,
          ),
      if (last < view.pages)
        TextButton(onPressed: _busy ? null : _more, child: const Text('더보기')),
      if (signedIn && !_missed && _editing == null)
        if (view.putUpWait case final wait?)
          WriteWaitBox(wait, inline: true, onOver: _load)
        else
          VoteForm(
            session: widget.session,
            maxBytes: view.photoMaxBytes,
            pickPhoto: widget.pickPhoto,
            onSend: _send,
          ),
    ];
  }

  List<Widget> _past(BuildContext context, VoteView view) {
    final theme = Theme.of(context);
    TextStyle? side(VotePast row, String name) => row.winner == name
        ? const TextStyle(fontWeight: FontWeight.w700)
        : null;
    return [
      const SizedBox(height: 18),
      Text('지난 vs',
          style: theme.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      for (final row in view.past)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 48),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4, right: 8),
                  child: Text(row.day, style: _faint(context)),
                ),
              ),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (row.a == null)
                        const Text('비밀로 닫힌 vs')
                      else
                        Text.rich(TextSpan(
                            style: theme.textTheme.bodyLarge,
                            children: [
                              TextSpan(
                                  text: keepWords(row.a!),
                                  semanticsLabel: row.a,
                                  style: side(row, 'A')),
                              const TextSpan(text: ' vs '),
                              TextSpan(
                                  text: keepWords(row.b!),
                                  semanticsLabel: row.b,
                                  style: side(row, 'B')),
                            ])),
                      if (row.author != null)
                        Text(row.author!, style: _faint(context)),
                    ]),
              ),
              if (row.percent != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 2),
                  child: Text('${row.percent}%'),
                ),
            ]),
          ),
        ),
      if (view.morePast)
        TextButton(
            onPressed: _busy ? null : _morePast,
            child: const Text('지난 vs 더보기')),
    ];
  }
}
