import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';

/// 첫 화면과 게시판 탭이 함께 쓰는 서버 값: 첫 화면 글과 게시판 목록.
class HomeData {
  HomeData(this.session) {
    reload();
  }

  final Session session;

  /// 첫 화면 글. 불러오지 못했으면 null(다른 칸은 그대로 보이게).
  late Future<HomePosts?> home;
  late Future<List<BoardGroup>> boards;
  late final favorites = FavoritePosts(session);

  /// 다시 불러옵니다. 첫 화면 글이 오면 끝납니다.
  Future<void> reload() {
    favorites.forget();
    home = _home();
    // 게시판 탭을 열기 전에는 실패를 볼 곳이 없습니다(열면 그때 보임).
    boards = _boards()..ignore();
    return home;
  }

  Future<HomePosts?> _home() async {
    try {
      final home = await _ask('/api/v1/home') as Map<String, dynamic>;
      // 앱을 켤 때: 바로가기·글쓰기 버튼도 함께 나타나게 앱 설정·로그인까지 기다립니다.
      await session.started;
      return HomePosts(session.api, home);
    } catch (_) {
      return null;
    }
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
  HomePosts(ApiClient api, Map<String, dynamic> json)
      : popular = _rows(json['popular']),
        recent = RecentPosts(api, _rows(json['recent'])),
        newest = {
          for (final row in _rows(json['newest']))
            row['boardCode'] as String: row['article'] as Map<String, dynamic>
        };

  final List<Map<String, dynamic>> popular;
  final RecentPosts recent;

  /// 게시판 코드 → 그 게시판의 가장 새 글. 글이 없거나 내 글만 보이는 게시판은 없습니다.
  final Map<String, Map<String, dynamic>> newest;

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

  static Object? _id(Map<String, dynamic> row) => (row['article'] as Map)['id'];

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
