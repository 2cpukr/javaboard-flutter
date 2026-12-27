import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/device_value.dart';
import '../auth/session.dart';
import '../widgets/toast.dart';
import 'blocked_screen.dart' show storeUrl;

/// 새 버전 안내: 화면 맨 위(제목 줄보다 위)에서 내려오며 [child]를 그만큼 밀어 내립니다. "업데이트"는 이 폰의
/// 스토어를 열고, 닫으면 올라가 다음 새 버전이 나올 때까지 보이지 않습니다. 서버가 업데이트를 권하고([Session.updateAvailable]) 스토어 주소가 있을 때만 보입니다.
class NewVersionBar extends StatefulWidget {
  const NewVersionBar(
      {super.key,
      required this.session,
      required this.child,
      this.show = true});

  final Session session;
  final Widget child;

  /// 안내를 보여도 되는 때인지(홈 탭).
  final bool show;

  /// 마지막으로 닫은 안내의 버전. 이 기기에만 둡니다.
  static DeviceValue store = const StoredValue('closedNewVersion');

  @override
  State<NewVersionBar> createState() => _NewVersionBarState();
}

class _NewVersionBarState extends State<NewVersionBar> {
  /// 닫은 버전을 읽었는지. 읽기 전에는 닫은 안내가 잠깐 보이지 않게 비워 둡니다.
  bool _read = false;
  String? _closed;

  @override
  void initState() {
    super.initState();
    _readClosed();
  }

  Future<void> _readClosed() async {
    String? closed;
    try {
      closed = await NewVersionBar.store.read();
    } catch (_) {
      // 저장소를 못 읽으면 닫지 않은 것으로 봅니다.
    }
    if (mounted) {
      setState(() {
        _read = true;
        _closed = closed;
      });
    }
  }

  Future<void> _close(String version) async {
    setState(() => _closed = version);
    try {
      await NewVersionBar.store.write(version);
    } catch (_) {
      // 기억하지 못하면 앱을 다시 켤 때 한 번 더 보입니다.
    }
  }

  Future<void> _update(Uri store) async {
    var opened = false;
    try {
      opened = await launchUrl(store, mode: LaunchMode.externalApplication);
    } catch (_) {
      // 아래에서 알립니다.
    }
    if (!opened && mounted) toast(context, '스토어를 열지 못했습니다.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.session,
        child: widget.child,
        builder: (context, child) {
          final update = widget.session.updateAvailable;
          final store =
              update == null ? null : storeUrl(update.android, update.ios);
          final shown = widget.show &&
              _read &&
              store != null &&
              update!.version != _closed;
          final colors = Theme.of(context).colorScheme;
          return Column(children: [
            AnnotatedRegion<SystemUiOverlayStyle>(
              value: _statusBar(colors.brightness),
              child: Material(
                color: colors.secondaryContainer,
                child: Column(children: [
                  // 화면이 상태 표시줄만큼 비워 두던 자리를 안내가 대신 차지해, 내려올 때 화면이 튀지 않습니다.
                  SizedBox(
                      width: double.infinity,
                      height: shown ? MediaQuery.paddingOf(context).top : 0),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOut,
                    alignment: Alignment.bottomCenter,
                    child: shown
                        ? _line(colors, store, update.version)
                        : const SizedBox(width: double.infinity),
                  ),
                ]),
              ),
            ),
            Expanded(
              child: MediaQuery.removePadding(
                  context: context, removeTop: shown, child: child!),
            ),
          ]);
        },
      );

  /// 시계와 배터리가 배너 색 위에서 보이게.
  static SystemUiOverlayStyle _statusBar(Brightness theme) =>
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: theme,
        statusBarIconBrightness:
            theme == Brightness.dark ? Brightness.light : Brightness.dark,
      );

  Widget _line(ColorScheme colors, Uri store, String version) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(children: [
          Icon(Icons.system_update_outlined,
              size: 20, color: colors.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text('새 버전이 나왔어요',
                style: TextStyle(color: colors.onSecondaryContainer)),
          ),
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: colors.onSecondaryContainer),
            onPressed: () => _update(store),
            child: const Text('업데이트'),
          ),
          IconButton(
            tooltip: '새 버전 안내 닫기',
            iconSize: 20,
            color: colors.onSecondaryContainer,
            icon: const Icon(Icons.close),
            onPressed: () => _close(version),
          ),
        ]),
      );
}
