import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/device_value.dart';
import 'board_models.dart';

/// 내 게시판(글 목록 위의 별). 첫 화면의 탭과 마이페이지의 "내 게시판"이 함께 씁니다. 로그인하면 계정의 것이라
/// 웹과 같고(GET /api/v1/me/boards), 방문자의 것은 이 기기에 둡니다.
class FavoriteBoards extends ChangeNotifier {
  FavoriteBoards(this._api);

  /// 테스트에서 바꿔 끼울 수 있는 기본 저장소(방문자의 것).
  static DeviceValue store = const StoredValue('favoriteBoards');

  /// 넣을 수 있는 게시판 수(서버와 같음).
  static const max = 10;

  final ApiClient _api;
  final _store = store;
  List<BoardItem> _boards = const [];

  /// 지금 목록이 어느 로그인의 것인지. 방문자의 것이면 null.
  Object? _login;

  List<BoardItem> get boards => _boards;

  bool contains(String code) => _boards.any((b) => b.code == code);

  /// 계정의 목록을 받지 못한 까닭. 받았으면 null.
  Object? get error => _error;
  Object? _error;

  /// 목록을 받는 중이면 끝나는 때.
  Future<void> get loaded => _loaded;
  Future<void> _loaded = Future.value();

  static const _path = '/api/v1/me/boards';
  static const _name = 'myBoards';

  /// 로그인 상태가 바뀌면 그 회원이나 이 기기의 목록으로 바꿉니다.
  void follow({required bool signedIn}) {
    if (signedIn ? _login == _api.login : _login == null && _asked) return;
    _asked = true;
    _login = signedIn ? _api.login : null;
    _waiting = false;
    _error = null;
    _boards = const []; // 앞 로그인의 것을 보이지 않게
    _loaded = signedIn ? _loadMine(_api.login) : _loadDevice();
  }

  bool _asked = false;

  /// 계정의 목록을 묻고 답을 기다리는 중.
  bool get waiting => _waiting;
  bool _waiting = false;

  /// 별이나 순서를 바꾼 횟수. 받는 사이에 바꿨으면 먼저 물은 답으로 덮지 않습니다.
  int _changes = 0;

  /// 계정의 목록을 다시 받습니다(그사이 웹에서 바꾼 것도). 받는 중이면 그것을 기다립니다.
  Future<void> renew() {
    final login = _login;
    if (login == null || _waiting) return _loaded;
    return _loaded = _loadMine(login);
  }

  Future<void> _loadDevice() async {
    // 토큰만 지워졌으면 앞 회원의 목록이 남아 있습니다.
    unawaited(_api.keptMine.drop(_name));
    final boards = await _device();
    if (_login == null) _show(boards);
  }

  Future<List<BoardItem>> _device() async {
    try {
      final raw = await _store.read();
      if (raw == null || raw.isEmpty) return const [];
      return _from(jsonDecode(raw));
    } catch (_) {
      // 저장소를 못 읽으면 내 게시판 없이 씁니다.
      return const [];
    }
  }

  Future<void> _loadMine(Object login) async {
    _waiting = true;
    final changes = _changes;
    try {
      if (_boards.isEmpty) {
        final kept = await _api.keptMine.read(_name);
        if (_login == login && kept != null) _show(_from(kept['boards']));
      }
      final mine = _from(await _api.get(_path));
      if (_login != login) return;
      _error = null;
      _waiting = false;
      _changes == changes ? _keep(login, mine) : notifyListeners();
    } catch (e) {
      // 받지 못하면 지난번 것으로 둡니다. 첫 화면을 당기거나 "내 게시판"을 열면 다시 받습니다.
      if (_login != login) return;
      _error = e;
      _waiting = false;
      notifyListeners();
      return;
    }
    await _moveDevice(login);
  }

  /// 로그인하기 전에 이 기기에서 고른 것을 계정으로 옮깁니다.
  Future<void> _moveDevice(Object login) async {
    final before = await _device();
    if (before.isEmpty) return;
    try {
      for (final board in before) {
        if (_login != login) return;
        if (_boards.length >= max || contains(board.code)) continue;
        try {
          _keep(login, _from(await _api.put('$_path/${board.code}')));
        } on ApiException catch (e) {
          if (e.temporary) rethrow; // 이 회원이 볼 수 없는 게시판은 건너뜁니다.
        }
      }
      await _store.write('');
    } catch (_) {
      // 다음에 받을 때 마저 옮깁니다.
    }
  }

  void _keep(Object login, List<BoardItem> mine) {
    if (_login != login || _api.login != login) return;
    unawaited(_api.keptMine.keep(_name, {'boards': _json(mine)}));
    _show(mine);
  }

  /// 별을 켜거나 끕니다. 한도가 찼거나 서버에 닿지 못했으면 그 까닭, 됐으면 null.
  Future<String?> toggle(BoardItem board) => contains(board.code)
      ? _change([
          for (final b in _boards)
            if (b.code != board.code) b
        ], () => _api.delete('$_path/${board.code}'))
      : _boards.length >= max
          ? Future.value('내 게시판은 $max개까지 넣을 수 있습니다.')
          : _change(
              [..._boards, board], () => _api.put('$_path/${board.code}'));

  /// 순서를 바꿉니다. 안 됐으면 그 까닭, 됐으면 null.
  Future<String?> arrange(List<BoardItem> order) => _change(
      order, () => _api.put(_path, [for (final board in order) board.code]));

  /// 먼저 보이고, 계정의 것이면 서버에 저장합니다. 서버가 받지 않으면 되돌립니다.
  Future<String?> _change(
      List<BoardItem> boards, Future<dynamic> Function() send) async {
    final before = _boards, login = _login;
    _changes++;
    _show(boards);
    if (login == null) {
      try {
        await _store.write(jsonEncode(_json(boards)));
      } catch (_) {}
      return null;
    }
    // 잇달아 누른 것은 누른 차례대로 보냅니다.
    final sent = _sending.then((_) => send());
    _sending = sent.then((_) {}, onError: (_) {});
    try {
      final mine = _from(await sent);
      if (identical(_boards, boards)) _keep(login, mine);
      return null;
    } catch (e) {
      if (_login == login && identical(_boards, boards)) _show(before);
      return '$e';
    }
  }

  Future<void> _sending = Future.value();

  void _show(List<BoardItem> boards) {
    _boards = boards;
    notifyListeners();
  }

  static List<BoardItem> _from(Object? json) =>
      [for (final b in json as List) BoardItem('${b['code']}', '${b['name']}')];

  static List<Map<String, String>> _json(List<BoardItem> boards) => [
        for (final b in boards) {'code': b.code, 'name': b.name}
      ];
}
