import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/favorite_boards.dart';

/// 기기에 저장하는 것: 로그인 토큰과 내 게시판.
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

  test('내 게시판: 넣은 순서대로 남고, 빼면 없어지고, 10개까지만', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final boards = FavoriteBoards(DeviceFavoriteStore());
    for (var i = 1; i <= FavoriteBoards.max; i++) {
      expect(await boards.toggle(BoardItem('b$i', '게시판 "$i"')), isTrue);
    }
    expect(await boards.toggle(const BoardItem('b11', '열한째')), isFalse);
    await boards.toggle(const BoardItem('b1', ''));

    final again = FavoriteBoards(DeviceFavoriteStore());
    await again.load();
    expect(
        again.boards.map((b) => b.code), [for (var i = 2; i <= 10; i++) 'b$i']);
    expect(again.boards.first.name, '게시판 "2"');
  });

  test('내 게시판: 저장된 값이 깨졌으면 빈 목록으로 시작하고 다시 넣을 수 있다', () async {
    for (final broken in ['', '{', '"글자"', '{"code":"a"}', '[1]']) {
      FlutterSecureStorage.setMockInitialValues({'favoriteBoards': broken});
      final boards = FavoriteBoards(DeviceFavoriteStore());
      await boards.load();
      expect(boards.boards, isEmpty, reason: broken);
      expect(await boards.toggle(const BoardItem('a', '가')), isTrue);
    }
  });
}
