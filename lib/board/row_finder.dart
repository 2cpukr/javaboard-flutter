import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'feed_row.dart';

/// 긴 목록에서 한 줄(알림이 알려 준 댓글, 방금 보낸 댓글)을 찾아 보이고 3초 동안 옅은 바탕을 깝니다.
/// 목록은 [scroll]로 스크롤하고, 찾을 수 있는 줄은 [mark]로 감쌉니다.
class RowFinder extends ChangeNotifier {
  final scroll = ScrollController();

  int? _id;

  /// 찾은 줄의 자리. 찾을 때마다 새로 만들어, 앞서 찾은 줄의 상태가 옮겨 가지 않게 합니다.
  var _key = GlobalKey();
  bool _lit = false;
  Timer? _hold;

  /// 보여 준 뒤의 스크롤 자리. 이것과 다르면 손으로 넘긴 것입니다.
  double _place = 0;

  /// 찾는 중에는 지나가는 자리라 목록을 더 불러오지 않습니다.
  bool get seeking => _seeking;
  bool _seeking = false;

  /// 목록에 있는 [id] 줄을 화면 위쪽에 보입니다.
  Future<void> show(int id) async {
    final key = _key = GlobalKey();
    _id = id;
    _lit = true;
    _hold?.cancel();
    notifyListeners();
    await WidgetsBinding.instance.endOfFrame;
    await _seek(key);
    if (_key != key) return;
    // 위의 사진이 늦게 와서 밀려나면 다시 보입니다.
    _hold = Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (timer.tick == 6) {
        timer.cancel();
        _lit = false;
        notifyListeners();
      } else if (!_seeking &&
          scroll.hasClients &&
          scroll.offset == _place &&
          !_inView) {
        _seek(key);
      }
    });
  }

  /// 목록은 보이는 곳만 그려 두므로, 맨 아래로 갔다가 한 화면씩 올라오며 찾습니다. 위에서 내려가면 본문의
  /// 사진을 지나가며 모두 받게 됩니다.
  Future<void> _seek(GlobalKey key) async {
    _seeking = true;
    var down = true;
    while (_key == key && scroll.hasClients && !_placed(key)) {
      final at = scroll.position;
      down = down && at.extentAfter > 0;
      if (!down && at.extentBefore == 0) break;
      at.jumpTo(
          down ? at.maxScrollExtent : max(0, at.pixels - at.viewportDimension));
      await WidgetsBinding.instance.endOfFrame;
    }
    if (_key != key) return;
    _seeking = false;
    final row = key.currentContext;
    if (row == null || !row.mounted || !_placed(key)) return;
    // 한 화면보다 긴 줄은 처음부터 보입니다.
    final tall = row.size!.height > scroll.position.viewportDimension;
    await Scrollable.ensureVisible(row, alignment: tall ? 0 : 0.3);
    _place = scroll.offset;
  }

  /// 목록에 자리를 잡은 줄인지. 만들기만 하고 자리를 정하지 않은 줄에 크기를 물으면 오류가 납니다.
  static bool _placed(GlobalKey key) =>
      switch (key.currentContext?.findRenderObject()) {
        final RenderBox row => row.hasSize,
        _ => false,
      };

  bool get _inView {
    final row = _key.currentContext?.findRenderObject();
    final viewport = RenderAbstractViewport.maybeOf(row);
    if (row is! RenderBox || !row.hasSize || viewport == null) return false;
    final top = row.localToGlobal(Offset.zero, ancestor: viewport).dy;
    final view = scroll.position.viewportDimension;
    return top >= 0 && top + min(row.size.height, view / 2) <= view;
  }

  /// 목록의 [id] 줄. 찾은 줄이면 잠깐 옅은 바탕을 깝니다.
  Widget mark(BuildContext context, int id, Widget row) {
    if (id != _id) return row;
    final tone = ArticleTile.faintTone(context);
    return AnimatedContainer(
      key: _key,
      duration: const Duration(milliseconds: 600),
      color: _lit ? tone : tone.withValues(alpha: 0),
      child: row,
    );
  }

  @override
  void dispose() {
    _key = GlobalKey();
    _hold?.cancel();
    scroll.dispose();
    super.dispose();
  }
}
