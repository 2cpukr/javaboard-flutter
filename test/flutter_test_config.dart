import 'dart:async';

import 'package:javaboard_app/board/read_posts.dart';

/// 모든 테스트 앞에: 읽은 글을 컴퓨터의 파일에 남기지 않습니다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  ReadPosts.store = MemoryReadPostStore();
  await testMain();
}
