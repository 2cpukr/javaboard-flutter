import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/board/favorite_boards.dart';
import 'package:javaboard_app/board/hidden_notices.dart';
import 'package:javaboard_app/javaboard_app.dart';

/// 기기에 저장하는 것: 로그인 토큰, 내 게시판, 숨긴 공지.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('로그인 토큰: 앱을 다시 켜도 남고, 지우면 둘 다 없어진다', () async {
    FlutterSecureStorage.setMockInitialValues({});
    await SecureTokenStore()
        .save({'accessToken': 'a1', 'refreshToken': 'r1', 'tokenType': 'x'});
    expect(await SecureTokenStore().accessToken(), 'a1');
    expect(await SecureTokenStore().refreshToken(), 'r1');
    expect((await const FlutterSecureStorage().readAll()).keys,
        unorderedEquals(['accessToken', 'refreshToken']),
        reason: '필요한 것만 저장');
    await SecureTokenStore().clear();
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  /// 방문자의 내 게시판(앱을 켤 때처럼 기기에서 읽음).
  Future<FavoriteBoards> visitorBoards() async {
    final boards = FavoriteBoards(ApiClient(baseUrl: 'http://server'))
      ..follow(signedIn: false);
    await boards.loaded;
    return boards;
  }

  test('방문자의 내 게시판: 넣은 순서대로 남고, 빼면 없어지고, 20개까지만', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final boards = await visitorBoards();
    for (var i = 1; i <= FavoriteBoards.max; i++) {
      expect(await boards.toggle(BoardItem('b$i', '게시판 "$i"')), isNull);
    }
    expect(await boards.toggle(const BoardItem('b21', '스물한째')),
        '내 게시판은 20개까지 넣을 수 있습니다.');
    await boards.toggle(const BoardItem('b1', ''));

    final again = await visitorBoards();
    expect(again.boards.map((b) => b.code),
        [for (var i = 2; i <= FavoriteBoards.max; i++) 'b$i']);
    expect(again.boards.first.name, '게시판 "2"');
  });

  test('방문자의 내 게시판: 저장된 값이 깨졌으면 빈 목록으로 시작하고 다시 넣을 수 있다', () async {
    for (final broken in ['', '{', '"글자"', '{"code":"a"}', '[1]']) {
      FlutterSecureStorage.setMockInitialValues({'favoriteBoards': broken});
      final boards = await visitorBoards();
      expect(boards.boards, isEmpty, reason: broken);
      expect(await boards.toggle(const BoardItem('a', '가')), isNull);
    }
  });

  test('숨긴 공지: 앱을 다시 켜도 남고, 다시 보이게 한 것은 잊고, 200개를 넘으면 먼저 숨긴 것부터 잊는다', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final notices = HiddenNotices();
    await notices.hide([for (var id = 1; id <= 200; id++) id]);
    await notices.hide([201, 202]);
    await notices.hide([100], hidden: false);

    final again = HiddenNotices();
    await again.load();
    expect([
      for (var id = 1; id <= 202; id++)
        if (!again.contains(id)) id
    ], [
      1,
      2,
      100
    ]);
  });

  test('숨긴 공지: 저장된 값이 깨졌으면 읽을 수 있는 번호만 쓴다', () async {
    for (final (kept, hidden) in [
      ('', false),
      ('{"a":1}', false),
      ('x 7', true)
    ]) {
      FlutterSecureStorage.setMockInitialValues({'hiddenNotices': kept});
      final notices = HiddenNotices();
      await notices.load();
      expect(notices.contains(7), hidden, reason: kept);
    }
  });
}
