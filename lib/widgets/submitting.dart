import 'package:flutter/material.dart';

/// 서버에 보내는 화면: 보내는 동안 [busy](버튼을 잠금), 거절되면 그 까닭이 [error]([ErrorText]로 보임).
mixin Submitting<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  Future<void> submit(Future<void> Function() request) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await request();
    } catch (e) {
      error = '$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

/// 보내는 버튼 위의 빨간 까닭.
class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key, this.top = 12, this.align});

  final String text;

  /// 위 칸과의 사이.
  final double top;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: top),
        child: Text(text,
            textAlign: align,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      );
}
