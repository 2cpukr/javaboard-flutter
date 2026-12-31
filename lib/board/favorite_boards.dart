import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../api/device_value.dart';
import 'board_models.dart';

/// 내 게시판에 넣을 수 있는 것: 게시판([code])이거나 출석체크 같은 바로가기([code]가 null).
class MenuPick {
  const MenuPick(this.name, {this.key, this.code});

  MenuPick.of(BoardItem board) : this(board.name, code: board.code);

  final String name;

  /// 서버가 부르는 이름. 방문자가 기기에서 고른 게시판에는 없습니다.
  final String? key;
  final String? code;

  bool same(MenuPick other) => code != null
      ? code == other.code
      : key == other.key && other.code == null;
}

/// 메뉴의 한 묶음과 그 안에서 고를 수 있는 것.
typedef MenuPickGroup = (String?, List<MenuPick>);

/// 내 게시판(글 목록 위의 별, 마이페이지의 스위치). 첫 화면의 탭과 마이페이지의 "내 게시판"이 함께 씁니다. 로그인하면 계정의 것이라
/// 웹과 같고(GET /api/v1/me/menu), 방문자의 것은 이 기기에 둡니다.
class FavoriteBoards extends ChangeNotifier {
  FavoriteBoards(this._api);

  /// 테스트에서 바꿔 끼울 수 있는 기본 저장소(방문자의 것).
  static DeviceValue store = const StoredValue('favoriteBoards');

  /// 넣을 수 있는 수. 서버가 알려 주기 전과 방문자에게 씁니다(서버와 같음).
  static const max = 20;
  int _most = max;

  final ApiClient _api;
  final _store = store;
  List<MenuPick> _picks = const [];

  /// 고를 수 있는 모든 것. 방문자이거나 서버가 모르면(javaboard 0.7.76 전) null이고 별로만 고릅니다.
  List<MenuPickGroup>? get groups => _groups;
  List<MenuPickGroup>? _groups;

  /// 지금 목록이 어느 로그인의 것인지. 방문자의 것이면 null.
  Object? _login;

  List<MenuPick> get picks => _picks;

  List<BoardItem> get boards => [
        for (final pick in _picks)
          if (pick.code case final code?) BoardItem(code, pick.name)
      ];

  bool contains(String code) => _picks.any((pick) => pick.code == code);

  bool has(MenuPick pick) => _picks.any(pick.same);

  /// 계정의 목록을 받지 못한 까닭. 받았으면 null.
  Object? get error => _error;
  Object? _error;

  /// 목록을 받는 중이면 끝나는 때.
  Future<void> get loaded => _loaded;
  Future<void> _loaded = Future.value();

  static const _path = '/api/v1/me/boards';
  static const _menu = '/api/v1/me/menu';
  static const _name = 'myBoards';

  /// 로그인 상태가 바뀌면 그 회원이나 이 기기의 목록으로 바꿉니다.
  void follow({required bool signedIn}) {
    if (signedIn ? _login == _api.login : _login == null && _asked) return;
    _asked = true;
    _login = signedIn ? _api.login : null;
    _waiting = false;
    _error = null;
    _groups = null;
    _most = max;
    _picks = const []; // 앞 로그인의 것을 보이지 않게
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

  Future<List<MenuPick>> _device() async {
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
      if (_picks.isEmpty) {
        final kept = await _api.keptMine.read(_name);
        if (_login == login && kept != null) _show(_from(kept['boards']));
      }
      final mine = await _mine(login);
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

  /// 계정의 것과 고를 수 있는 것. 메뉴를 모르는 서버이면 게시판만.
  Future<List<MenuPick>> _mine(Object login) async {
    final dynamic json;
    try {
      json = await _api.get(_menu);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      return _from(await _api.get(_path));
    }
    if (_login == login) {
      _most = (json['most'] as num).toInt();
      _groups = [
        for (final group in json['groups'] as List)
          (group['name'] as String?, _from(group['items']))
      ];
    }
    return _from(json['picked']);
  }

  /// 로그인하기 전에 이 기기에서 고른 것을 계정으로 옮깁니다.
  Future<void> _moveDevice(Object login) async {
    final before = await _device();
    if (before.isEmpty) return;
    try {
      for (final board in before) {
        if (_login != login) return;
        if (_picks.length >= _most || has(board)) continue;
        try {
          _keep(login, await _send(login, board, true));
        } on ApiException catch (e) {
          if (e.temporary) rethrow; // 이 회원이 볼 수 없는 게시판은 건너뜁니다.
        }
      }
      await _store.write('');
    } catch (_) {
      // 다음에 받을 때 마저 옮깁니다.
    }
  }

  void _keep(Object login, List<MenuPick> mine) {
    if (_login != login || _api.login != login) return;
    unawaited(_api.keptMine.keep(_name, {'boards': _json(mine)}));
    _show(mine);
  }

  /// 별을 켜거나 끕니다. 한도가 찼거나 서버에 닿지 못했으면 그 까닭, 됐으면 null.
  Future<String?> toggle(BoardItem board) => turn(MenuPick.of(board));

  /// [toggle]과 같고, 바로가기도 됩니다.
  Future<String?> turn(MenuPick pick) => has(pick)
      ? _change([
          for (final p in _picks)
            if (!pick.same(p)) p
        ], (login) => _send(login, pick, false))
      : _picks.length >= _most
          ? Future.value('내 게시판은 $_most개까지 넣을 수 있습니다.')
          : _change([..._picks, pick], (login) => _send(login, pick, true));

  /// 하나를 계정에 넣거나 빼고, 바뀐 목록을 받습니다.
  Future<List<MenuPick>> _send(Object login, MenuPick pick, bool on) async {
    final groups = _groups;
    if (groups == null) {
      final path = '$_path/${pick.code}';
      return _from(await (on ? _api.put(path) : _api.delete(path)));
    }
    final key = pick.key ??
        [for (final group in groups) ...group.$2, ..._picks]
            .where((p) => p.key != null && pick.same(p))
            .firstOrNull
            ?.key;
    if (key == null) {
      // 관리자가 메뉴에서 뺀 게시판도 별은 있습니다.
      final path = '$_path/${pick.code}';
      await (on ? _api.put(path) : _api.delete(path));
      return _mine(login);
    }
    final path = '$_menu/$key';
    final json = await (on ? _api.put(path) : _api.delete(path));
    return _from(json['picked']);
  }

  /// 순서를 바꿉니다. 안 됐으면 그 까닭, 됐으면 null.
  Future<String?> arrange(List<MenuPick> order) => _change(
      order,
      (_) async => _groups == null
          ? _from(await _api.put(_path, [for (final pick in order) pick.code]))
          : _from((await _api.put(_menu, [
              for (final pick in order)
                if (pick.key case final key?) key
            ]))['picked']));

  /// 먼저 보이고, 계정의 것이면 서버에 저장합니다. 서버가 받지 않으면 되돌립니다.
  Future<String?> _change(List<MenuPick> picks,
      Future<List<MenuPick>> Function(Object login) send) async {
    final before = _picks, login = _login;
    _changes++;
    _show(picks);
    if (login == null) {
      try {
        await _store.write(jsonEncode(_json(picks)));
      } catch (_) {}
      return null;
    }
    // 잇달아 누른 것은 누른 차례대로 보냅니다.
    final sent = _sending.then((_) => send(login));
    _sending = sent.then((_) {}, onError: (_) {});
    try {
      final mine = await sent;
      if (identical(_picks, picks)) _keep(login, mine);
      return null;
    } catch (e) {
      if (_login == login && identical(_picks, picks)) _show(before);
      return '$e';
    }
  }

  Future<void> _sending = Future.value();

  void _show(List<MenuPick> picks) {
    _picks = picks;
    notifyListeners();
  }

  /// 서버의 메뉴(key, name, board), 게시판 목록(code, name)이나 이 기기에 둔 것.
  static List<MenuPick> _from(Object? json) => [
        for (final p in json as List)
          MenuPick('${p['name']}',
              key: p['key'] as String?,
              code: (p['board'] ?? p['code']) as String?)
      ];

  static List<Map<String, String>> _json(List<MenuPick> picks) => [
        for (final p in picks)
          {
            if (p.key case final key?) 'key': key,
            if (p.code case final code?) 'code': code,
            'name': p.name
          }
      ];
}
