import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/word_box.dart';

/// 글 아래나 댓글의 네모 칸 버튼을 이름으로 찾습니다("댓글 닫기"는 화면에 두 줄이라 글자로는 못 찾음).
Finder wordBox(String name) =>
    find.byWidgetPredicate((widget) => widget is WordBox && widget.word == name,
        description: '네모 칸 버튼 "$name"');
