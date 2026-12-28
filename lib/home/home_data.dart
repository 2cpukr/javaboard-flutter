import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import '../board/article_models.dart';
import '../board/board_models.dart';
import 'slot_banners.dart';

/// 첫 화면과 게시판 탭이 함께 쓰는 서버 값: 첫 화면 글과 게시판 목록.
class HomeData {
  HomeData(this.session, {this.onRenewed}) : _posts = session.edited.posts {
    _start();
  }

  final Session session;

  /// 앱을 켤 때 지난번 글을 먼저 보였으면, 새 글이 와서 바뀌었거나([reached]) 받지 못했을 때 부릅니다.
  final void Function({required bool reached})? onRenewed;

  /// 첫 화면 글. 불러오지 못했으면 null(다른 칸은 그대로 보이게).
  late Future<HomePosts?> home;
  late Future<List<BoardGroup>> boards;
  late final favorites = FavoritePosts(session);

  /// 첫 화면 위의 배너. 글과 함께 묻습니다.
  late final banners = SlotBanners(session, 'HOME_TOP', keep: true);

  /// 받은 지 이만큼 지난 글은 탭을 다시 열거나 앱으로 돌아왔을 때 새로 받습니다(테스트에서 바꿈).
  static var keepFor = const Duration(minutes: 10);

  /// 첫 화면 글을 받은 때. 이번에 받은 것이 아직 없으면 오래된 것으로 봅니다.
  DateTime _at = DateTime.fromMillisecondsSinceEpoch(0);
  bool _renewing = false;

  /// 앱을 켤 때: 기기에 둔 지난번 글이 있으면 먼저 보이고, 함께 물은 새 글이 오면 바꿉니다.
  void _start() {
    final login = session.api.login;
    _renewing = true;
    final asked = _home();
    boards = _boards()..ignore();
    banners.load();
    final last = _last(), whole = _whole(asked);
    // 기기에서 읽는 것이 늦거나 멈춰도 새 글은 보입니다.
    final shown = home = Future.any([
      last.then((posts) => posts ?? whole),
      whole.then((posts) => posts ?? last),
    ]);
    unawaited(shown.then((posts) async {
      final fresh = await asked;
      _renewing = false;
      if (posts == null || !posts.last || home != shown) return;
      if (session.api.login != login) {
        // 저장된 로그인이 끝나 있었습니다. 그 회원이 보던 글은 하나도 남기지 않습니다.
        home = Future.value(fresh);
      } else if (fresh != null) {
        posts.renew(fresh);
      }
      onRenewed?.call(reached: fresh != null);
    }));
  }

  static const _name = 'home';

  Future<HomePosts?> _last() async {
    final api = session.api;
    try {
      await Future.wait([session.recalled, banners.recall()]);
      final json = await api.keptMine.read(_name, owner: await _owner());
      if (json == null) return null;
      return HomePosts(api, json, last: true);
    } catch (_) {
      return null;
    }
  }

  /// 이 기기에 저장된 로그인으로 물으면 회원의 글이 옵니다.
  Future<String> _owner() async =>
      await session.api.tokens.refreshToken() == null ? 'visitor' : 'member';

  /// 다시 불러옵니다. 첫 화면 글이 오면 끝납니다.
  Future<void> reload() {
    session.restartIfFailed();
    favorites.forget();
    home = _whole(_home());
    // 게시판 탭을 열기 전에는 실패를 볼 곳이 없습니다(열면 그때 보임).
    boards = _boards()..ignore();
    banners.load(fresh: true);
    return home;
  }

  /// 받은 뒤에 이 앱에서 글을 올리거나 지웠는지. 오래되지 않았어도 새로 받습니다.
  bool get outdated => session.edited.posts != _posts;
  int _posts;

  /// 받은 지 [keepFor]가 지났거나 [outdated]인 첫 화면 글을 보던 자리 그대로 새것으로 바꿉니다. 받지 못하면 보던 글을
  /// 그대로 두고, 처음부터 못 받았던 것이면 다시 불러옵니다. 화면을 다시 그려야 하면 true.
  Future<bool> renew() async {
    final asked = home;
    final posts = await asked;
    if (_renewing || home != asked) return false;
    if (posts == null) {
      reload();
      return true;
    }
    if (!outdated && DateTime.now().difference(_at) < keepFor) return false;
    _renewing = true;
    final fresh = await _home();
    _renewing = false;
    if (fresh == null || home != asked) return false;
    posts.renew(fresh);
    favorites.forget();
    return true;
  }

  /// 이 앱에서 방금 고친 글의 제목을 받아 둔 글에서도 바꿉니다.
  Future<void> renewEdited() async {
    session.edited.renewJson((await home)?.articles ?? const []);
    await favorites.renewEdited();
  }

  Future<HomePosts?> _home() async {
    final api = session.api;
    final login = api.login;
    final owner = _owner();
    final edits = session.edited.posts;
    try {
      final home = await _ask('/api/v1/home') as Map<String, dynamic>;
      _at = DateTime.now();
      _posts = edits;
      final posts = HomePosts(api, home);
      final whose = await owner;
      if (api.login == login) {
        unawaited(api.keptMine.keep(_name, home, owner: whose));
      }
      return posts;
    } catch (_) {
      return null;
    }
  }

  /// 처음 보일 글: 바로가기·배너·글쓰기 버튼도 함께 나타나게 그 답까지 기다립니다. 글이 왔는데 다른 답이 늦으면
  /// 오래 기다리지 않습니다.
  Future<HomePosts?> _whole(Future<HomePosts?> asked) async {
    final posts = await asked;
    if (posts == null) return null;
    try {
      await Future.wait([session.started, banners.loaded])
          .timeout(const Duration(seconds: 1));
    } catch (_) {
      // 늦거나 못 받은 것은 나중에 나타납니다.
    }
    return posts;
  }

  /// 앱을 켤 때 로그인을 확인하는 동안 먼저 묻습니다. 그사이 저장된 로그인이 끝난 것으로
  /// 밝혀지면(401) 방문자로 한 번 더 묻습니다.
  Future<dynamic> _ask(String path) async {
    final starting = session.restoring;
    try {
      return await session.api.get(path);
    } on ApiException catch (e) {
      if (!starting || e.statusCode != 401) rethrow;
      await session.started;
      return session.api.get(path);
    }
  }

  Future<List<BoardGroup>> _boards() async {
    final json = await _ask('/api/v1/boards') as List;
    return json.map((g) => BoardGroup.from(g as Map<String, dynamic>)).toList();
  }
}

/// 첫 화면 글(GET /api/v1/home). 글마다 {boardCode, boardName, article}입니다.
class HomePosts {
  HomePosts(ApiClient api, Map<String, dynamic> json, {this.last = false})
      : popular = _rows(json['popular']),
        recent = RecentPosts(api, _rows(json['recent'])),
        newest = {
          for (final row in _rows(json['newest']))
            row['boardCode'] as String: row['article'] as Map<String, dynamic>
        };

  /// 앱을 껐다 켜기 전에 받은 것이면 true. 새 글이 오면 false가 됩니다.
  bool last;

  final List<Map<String, dynamic>> popular;
  RecentPosts recent;

  /// 게시판 코드 → 그 게시판의 가장 새 글. 글이 없거나 내 글만 보이는 게시판은 없습니다.
  final Map<String, Map<String, dynamic>> newest;

  /// 받아 둔 모든 글.
  Iterable<Map<String, dynamic>> get articles => [
        for (final row in popular.followedBy(recent.rows))
          row['article'] as Map<String, dynamic>,
        ...newest.values,
      ];

  /// [fresh]의 글로 바꿉니다. 같은 목록에 담아 보던 자리가 그대로입니다. 그사이 올라온 글이 많아 보던 글과 이어지지
  /// 않으면 최근 글은 맨 위부터입니다.
  void renew(HomePosts fresh) {
    popular
      ..clear()
      ..addAll(fresh.popular);
    newest
      ..clear()
      ..addAll(fresh.newest);
    // 지난번 글은 그사이 지워지거나 가려졌을 수 있어, 새로 온 글보다 오래된 것도 남기지 않습니다.
    if (!recent.renew(fresh.recent.rows, keepOlder: !last)) {
      recent = fresh.recent;
    }
    last = false;
  }

  static List<Map<String, dynamic>> _rows(Object? json) =>
      [...((json as List?) ?? const []).cast<Map<String, dynamic>>()];
}

/// "최근" 탭의 글: 첫 화면에 온 글 뒤로, 내리는 만큼 한 쪽씩 이어 받습니다(GET /api/v1/recent).
/// 탭을 옮겨도 받은 글이 남게 첫 화면 글과 함께 둡니다.
class RecentPosts extends ChangeNotifier {
  RecentPosts(this._api, this.rows);

  final ApiClient _api;
  final List<Map<String, dynamic>> rows;

  late final _shown = {for (final row in rows) _id(row)};
  int _page = 0;
  int _totalPages = 1;

  bool get loading => _loading;
  bool _loading = false;

  /// 이어 받지 못했는지. 다시 시도할 때까지 더 묻지 않습니다.
  bool get failed => _failed;
  bool _failed = false;

  /// [renew]가 알릴 때 맨 위에 더한 글 수. 그 밖에는 0.
  int get added => _added;
  int _added = 0;

  static Object? _id(Map<String, dynamic> row) => (row['article'] as Map)['id'];

  /// 앞쪽을 새로 받은 [fresh]로 바꾸고, 그보다 오래된 글은 [keepOlder]면 이어 받아 둔 그대로 둡니다. 이어지지 않으면
  /// false.
  bool renew(List<Map<String, dynamic>> fresh, {bool keepOlder = true}) {
    final end =
        fresh.isEmpty ? -1 : rows.indexWhere((r) => _id(r) == _id(fresh.last));
    if (end < 0) return false;
    if (!keepOlder) {
      rows.length = end + 1;
      _shown.clear();
      _page = 0;
      _totalPages = 1;
    }
    rows.replaceRange(0, end + 1, fresh);
    _shown.addAll(fresh.map(_id));
    _failed = false;
    _added = fresh.length - (end + 1);
    notifyListeners();
    _added = 0;
    return true;
  }

  /// 다음 쪽을 받습니다. 받는 중이거나, 실패했거나, 끝이면 그대로 둡니다.
  Future<void> more() async {
    if (_loading || _failed || _page >= _totalPages) return;
    _loading = true;
    notifyListeners();
    try {
      final json = await _api.get('/api/v1/recent?page=${_page + 1}')
          as Map<String, dynamic>;
      // 그사이 새 글이 올라오면 받은 글이 다음 쪽에 또 옵니다.
      rows.addAll(((json['rows'] as List?) ?? const [])
          .cast<Map<String, dynamic>>()
          .where((row) => _shown.add(_id(row))));
      _page = (json['page'] as num?)?.toInt() ?? _page + 1;
      _totalPages = (json['totalPages'] as num?)?.toInt() ?? _page;
    } catch (_) {
      _failed = true;
    }
    _loading = false;
    notifyListeners();
  }

  Future<void> retry() {
    _failed = false;
    return more();
  }
}

/// "내 게시판" 탭의 글: 별을 누른 게시판들의 첫 쪽을 모아 새 글부터(글 번호는 사이트 전체에서 늘어남).
class FavoritePosts {
  FavoritePosts(this._session);

  /// 한 번에 보이는 글 수.
  static const _shown = 30;

  final Session _session;
  late Future<List<(BoardItem, ArticleRow)>> _rows;
  String? _boards;

  /// 별을 누른 게시판이 그대로면 받아 둔 것을, 달라졌으면 다시 받아 줍니다.
  Future<List<(BoardItem, ArticleRow)>> get rows {
    final boards = _session.favorites.boards.map((b) => b.code).join(',');
    if (boards != _boards) {
      _boards = boards;
      _rows = _load();
    }
    return _rows;
  }

  /// 다음에 볼 때 다시 받게 합니다.
  void forget() => _boards = null;

  /// 이 앱에서 방금 고친 글의 제목을 받아 둔 글에서도 바꿉니다.
  Future<void> renewEdited() async {
    if (_boards == null) return;
    _session.edited.renew((await _rows).map((row) => row.$2));
  }

  Future<List<(BoardItem, ArticleRow)>> _load() async {
    final pages = await Future.wait([
      for (final board in _session.favorites.boards)
        _session.api
            .get('/api/v1/boards/${board.code}/articles')
            .then((json) => [
                  for (final r in ((json as Map)['rows'] as List?) ?? const [])
                    (board, ArticleRow.from(r as Map<String, dynamic>))
                ])
            .catchError((_) => <(BoardItem, ArticleRow)>[]),
    ]);
    final all = pages.expand((rows) => rows).toList()
      ..sort((a, b) => b.$2.id.compareTo(a.$2.id));
    return all.take(_shown).toList();
  }
}
