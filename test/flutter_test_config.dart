import 'dart:async';

import 'package:javaboard_app/api/kept_files.dart';
import 'package:javaboard_app/board/read_posts.dart';

/// 모든 테스트 앞에: 읽은 글과 받아 둔 답을 컴퓨터의 파일에 남기지 않습니다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ReadPosts.store = MemoryReadPostStore();
  KeptFiles.open = (_) => MemoryFiles();
  await testMain();
}
