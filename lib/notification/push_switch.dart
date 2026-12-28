import 'package:flutter/material.dart';

import '../widgets/toast.dart';
import 'push_alerts.dart';

/// 알림 설정의 "푸시 알림" 켜기·끄기(회원의 모든 기기). 서버가 푸시를 보내지 않으면 보이지 않습니다.
class PushSwitch extends StatefulWidget {
  const PushSwitch({super.key, required this.push});

  final PushAlerts push;

  @override
  State<PushSwitch> createState() => _PushSwitchState();
}

class _PushSwitchState extends State<PushSwitch> {
  bool _busy = false;

  Future<void> _turn(bool on) async {
    setState(() => _busy = true);
    try {
      await widget.push.enable(on);
    } catch (e) {
      if (mounted) {
        toast(context, '$e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.push,
        builder: (context, _) {
          final push = widget.push;
          if (!push.available) return const SizedBox.shrink();
          return SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('푸시 알림'),
            subtitle: push.enabled && !push.allowed
                ? const Text('폰 설정에서 이 앱의 알림이 꺼져 있습니다. 폰 설정에서 켜 주세요.')
                : null,
            value: push.enabled,
            onChanged: _busy ? null : _turn,
          );
        },
      );
}
