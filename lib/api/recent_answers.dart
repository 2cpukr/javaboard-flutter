/// 자주 묻지만 드물게 바뀌는 답(배너 목록, 게시판 설정)을 메모리에 잠깐 둡니다.
class RecentAnswers {
  /// 받은 지 이만큼 지나면 다시 묻습니다(테스트에서 바꿈).
  static var keepFor = const Duration(minutes: 5);

  final _answers = <String, (DateTime, Future<dynamic>)>{};

  /// [path]의 답. 없거나 오래됐으면 [ask]로 묻습니다. 같은 것을 묻는 중이면 그 답을 함께 기다립니다. [fresh]면 있어도
  /// 새로 묻습니다.
  Future<dynamic> of(String path, Future<dynamic> Function() ask,
      {bool fresh = false}) {
    final kept = _answers[path];
    if (!fresh &&
        kept != null &&
        DateTime.now().difference(kept.$1) < keepFor) {
      return kept.$2;
    }
    final asked = ask();
    final entry = _answers[path] = (DateTime.now(), asked);
    // 받지 못한 것은 두지 않습니다.
    asked.then((_) {}, onError: (_) {
      if (_answers[path] == entry) _answers.remove(path);
    });
    return asked;
  }
}
