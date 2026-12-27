import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// 서버에서 받은 것을 앱을 껐다 켜도 남게 기기에 두는 칸 하나(다시 받을 수 있는 것만 둡니다).
///
/// 칸마다 따로 지웁니다. 회원만 보는 것은 로그인이 바뀔 때 지우는 칸에 두어야 합니다.
abstract class KeptFiles {
  /// [space] 칸. 테스트에서 [open]을 바꿔 끼웁니다.
  factory KeptFiles(String space) => open(space);

  static KeptFiles Function(String space) open = DeviceFiles.new;

  /// 없으면 null.
  Future<Uint8List?> read(String name);
  Future<void> write(String name, List<int> bytes);
  Future<void> delete(String name);

  /// 이 칸에 둔 것을 모두 지웁니다.
  Future<void> clear();

  /// 이 칸이 [maxBytes]를 넘으면 그 안에 들 때까지 오래전에 둔 것부터 지웁니다.
  Future<void> trim(int maxBytes);
}

/// 앱의 캐시 폴더. 이 앱만 읽고, 클라우드 백업에 들어가지 않으며, 저장 공간이 모자라면 폰이 지울 수 있습니다.
class DeviceFiles implements KeptFiles {
  DeviceFiles(this._space, [this._folder = getApplicationCacheDirectory]);

  final String _space;
  final Future<Directory> Function() _folder;

  /// 읽기·쓰기·지우기를 부른 차례대로(지운 뒤에 앞의 쓰기가 남지 않게).
  Future<void> _turn = Future.value();

  Future<T> _next<T>(Future<T> Function(Directory space) work) {
    final result = _turn.then(
        (_) async => work(Directory('${(await _folder()).path}/kept/$_space')));
    _turn = result.then((_) {}, onError: (_) {});
    return result;
  }

  static File _file(Directory space, String name) =>
      File('${space.path}/${Uri.encodeComponent(name)}');

  @override
  Future<Uint8List?> read(String name) => _next((space) async {
        final file = _file(space, name);
        return await file.exists() ? file.readAsBytes() : null;
      });

  @override
  Future<void> write(String name, List<int> bytes) => _next((space) async {
        await space.create(recursive: true);
        // 쓰다가 앱이 꺼져도 잘린 파일이 남지 않게 다 쓴 뒤에 바꿉니다.
        final fresh = File('${_file(space, name).path}.new');
        await fresh.writeAsBytes(bytes);
        await fresh.rename(_file(space, name).path);
      });

  @override
  Future<void> delete(String name) => _next((space) async {
        final file = _file(space, name);
        if (await file.exists()) await file.delete();
      });

  @override
  Future<void> clear() => _next((space) async {
        if (await space.exists()) await space.delete(recursive: true);
      });

  @override
  Future<void> trim(int maxBytes) => _next((space) async {
        if (!await space.exists()) return;
        final files = [
          await for (final file in space.list())
            if (file is File) (file, await file.stat())
        ]..sort((a, b) => b.$2.modified.compareTo(a.$2.modified));
        var bytes = 0;
        for (final (file, stat) in files) {
          bytes += stat.size;
          if (bytes > maxBytes) await file.delete();
        }
      });
}

/// 테스트용: 메모리에만 둡니다.
class MemoryFiles implements KeptFiles {
  final files = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String name) async => files[name];

  @override
  Future<void> write(String name, List<int> bytes) async {
    files.remove(name);
    files[name] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<void> clear() async => files.clear();

  @override
  Future<void> trim(int maxBytes) async {
    var bytes = files.values.fold(0, (sum, file) => sum + file.length);
    while (bytes > maxBytes) {
      bytes -= files.remove(files.keys.first)!.length;
    }
  }
}
