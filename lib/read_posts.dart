import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// 읽은 글 하나: 마지막으로 볼 때의 댓글 수와 그때까지 본 마지막 댓글 번호(댓글을 볼 수 없던 글은 null).
typedef ReadPost = ({int comments, int? last});

/// 읽은 글을 기기에 기억하는 곳(서버에는 보내지 않습니다).
abstract class ReadPostStore {
  Future<Map<int, ReadPost>> read();
  Future<void> add(int post, ReadPost read);
}

/// 앱 폴더의 글자 파일 하나. 글을 열 때마다 끝에 한 줄("글 댓글수 마지막댓글")만 더하므로
/// 읽은 글이 아무리 많아도 쓰는 일은 늘 같습니다. 같은 글을 여러 번 읽어 줄이 많아지면 앱을 켤 때 줄입니다.
class FileReadPostStore implements ReadPostStore {
  FileReadPostStore([this._folder = getApplicationSupportDirectory]);

  final Future<Directory> Function() _folder;

  /// 읽기와 쓰기를 차례로.
  Future<void> _turn = Future.value();

  Future<File> _file() async =>
      File('${(await _folder()).path}/read-posts.txt');

  Future<T> _next<T>(Future<T> Function() work) {
    final result = _turn.then((_) => work());
    _turn = result.then((_) {}, onError: (_) {});
    return result;
  }

  static String _line(int post, ReadPost read) =>
      '$post ${read.comments} ${read.last ?? '-'}\n';

  @override
  Future<Map<int, ReadPost>> read() => _next(() async {
        final file = await _file();
        if (!await file.exists()) return {};
        final bytes = await file.readAsBytes();
        final lines = const LineSplitter()
            .convert(utf8.decode(bytes, allowMalformed: true));
        final posts = <int, ReadPost>{};
        for (final line in lines) {
          final parts = line.split(' ');
          if (parts.length != 3) continue; // 쓰다가 꺼져 잘린 줄
          final post = int.tryParse(parts[0]);
          final comments = int.tryParse(parts[1]);
          if (post == null || comments == null) continue;
          posts[post] = (comments: comments, last: int.tryParse(parts[2]));
        }
        // 잘린 줄로 끝났으면 다음 글이 그 줄에 이어 붙지 않게 다시 씁니다.
        final cut = bytes.isNotEmpty && bytes.last != 10;
        if (cut || lines.length > 2 * posts.length + 100) {
          final fresh = File('${file.path}.new');
          await fresh.writeAsString(
              posts.entries.map((e) => _line(e.key, e.value)).join(),
              flush: true);
          await fresh.rename(file.path);
        }
        return posts;
      });

  @override
  Future<void> add(int post, ReadPost read) => _next(() async =>
      (await _file()).writeAsString(_line(post, read), mode: FileMode.append));
}

/// 테스트용: 메모리에만 둡니다.
class MemoryReadPostStore implements ReadPostStore {
  MemoryReadPostStore([Map<int, ReadPost>? posts]) : posts = posts ?? {};

  final Map<int, ReadPost> posts;

  @override
  Future<Map<int, ReadPost>> read() async => {...posts};

  @override
  Future<void> add(int post, ReadPost read) async => posts[post] = read;
}

/// 이 기기에서 읽은 글. 목록이 읽은 글의 제목을 흐리게 하고, 읽은 뒤 늘어난 댓글 수를 보일 때 씁니다.
/// 개수 한도는 없습니다.
class ReadPosts extends ChangeNotifier {
  ReadPosts([ReadPostStore? store]) : _store = store ?? ReadPosts.store {
    _loaded = _load();
  }

  /// 테스트에서 바꿔 끼울 수 있는 기본 저장소.
  static ReadPostStore store = FileReadPostStore();

  final ReadPostStore _store;
  final _posts = <int, ReadPost>{};
  late final Future<void> _loaded;

  /// 기기에서 다 읽어 왔는지와, 다 읽어 왔을 때.
  bool get ready => _ready;
  bool _ready = false;
  Future<void> get loaded => _loaded;

  Future<void> _load() async {
    try {
      final kept = await _store.read();
      _posts.addAll(kept);
    } catch (_) {
      // 저장소를 못 읽으면 이번에 읽은 글만 압니다.
    }
    _ready = true;
    if (_posts.isNotEmpty) notifyListeners();
  }

  ReadPost? operator [](int post) => _posts[post];

  /// 글을 읽었습니다. 달라진 것이 없으면 다시 쓰지 않습니다.
  Future<void> add(int post, ReadPost read) async {
    if (_posts[post] == read) return;
    _posts[post] = read;
    notifyListeners();
    try {
      await _store.add(post, read);
    } catch (_) {}
  }
}
