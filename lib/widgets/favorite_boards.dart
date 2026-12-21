import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/models.dart';

/// 별을 누른 게시판을 기기에 기억하는 곳(서버에는 보내지 않습니다).
abstract class FavoriteStore {
  Future<String?> read();
  Future<void> write(String value);
}

class DeviceFavoriteStore implements FavoriteStore {
  static const _storage = FlutterSecureStorage();
  static const _key = 'favoriteBoards';

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}

/// 내 게시판(즐겨찾기). 첫 화면의 "내 게시판" 탭과 게시판 탭의 별이 함께 씁니다.
class FavoriteBoards extends ChangeNotifier {
  FavoriteBoards([FavoriteStore? store])
      : _store = store ?? FavoriteBoards.store;

  /// 테스트에서 바꿔 끼울 수 있는 기본 저장소.
  static FavoriteStore store = DeviceFavoriteStore();

  /// 한 번에 모아 보는 게시판 수의 한도(요청이 너무 많아지지 않게).
  static const max = 10;

  final FavoriteStore _store;
  List<BoardItem> _boards = const [];

  List<BoardItem> get boards => _boards;

  bool contains(String code) => _boards.any((b) => b.code == code);

  Future<void> load() async {
    try {
      final raw = await _store.read();
      if (raw == null || raw.isEmpty) return;
      _boards = [
        for (final b in jsonDecode(raw) as List)
          BoardItem('${b['code']}', '${b['name']}')
      ];
      notifyListeners();
    } catch (_) {
      // 저장소를 못 읽으면 즐겨찾기 없이 씁니다.
    }
  }

  /// 별을 켜거나 끕니다. 한도가 차서 켜지 못하면 false.
  Future<bool> toggle(BoardItem board) async {
    if (contains(board.code)) {
      _boards = [
        for (final b in _boards)
          if (b.code != board.code) b
      ];
    } else {
      if (_boards.length >= max) return false;
      _boards = [..._boards, board];
    }
    notifyListeners();
    try {
      await _store.write(jsonEncode([
        for (final b in _boards) {'code': b.code, 'name': b.name}
      ]));
    } catch (_) {}
    return true;
  }
}
