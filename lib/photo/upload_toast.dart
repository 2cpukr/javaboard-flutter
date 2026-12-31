import 'package:flutter/material.dart';

import '../widgets/toast.dart';

/// 파일을 올리는 동안 화면 아래 가운데에 떠 있는 진행 표시입니다(웹의 토스트와 같은 모양).
/// [show]로 띄우고, [update]로 보낸 크기를 알리고, 끝나면 [close]로 지웁니다.
class UploadToast {
  UploadToast._(this._entry, this._progress);

  final OverlayEntry _entry;
  final ValueNotifier<(int, int)> _progress;

  /// [near](파일 추가 버튼)를 주면 그 바로 아래에(자리가 없으면 위에), 없으면 화면 아래에 띄웁니다.
  static UploadToast show(BuildContext context, {GlobalKey? near}) {
    final progress = ValueNotifier<(int, int)>((0, 0));
    final overlay = Overlay.of(context, rootOverlay: true);
    final entry = OverlayEntry(
      builder: (context) {
        final media = MediaQuery.of(context);
        final screen = media.size;
        final bottomEdge =
            screen.height - media.viewInsets.bottom - media.padding.bottom;
        const gap = 8.0;
        const room = 80.0;
        double? top;
        final box = near?.currentContext?.findRenderObject();
        if (box is RenderBox && box.attached) {
          final origin = box.localToGlobal(Offset.zero,
              ancestor: overlay.context.findRenderObject());
          final below = origin.dy + box.size.height + gap;
          top = below + room <= bottomEdge
              ? below
              : (origin.dy - room).clamp(media.padding.top + gap, bottomEdge);
        }
        return Positioned(
          left: 16,
          right: 16,
          top: top,
          bottom: top == null ? screen.height - bottomEdge + 24 : null,
          child: IgnorePointer(
            child: Align(
              alignment:
                  top == null ? Alignment.bottomCenter : Alignment.topLeft,
              child: ValueListenableBuilder<(int, int)>(
                valueListenable: progress,
                builder: (context, value, _) =>
                    _UploadToastBox(sent: value.$1, total: value.$2),
              ),
            ),
          ),
        );
      },
    );
    overlay.insert(entry);
    return UploadToast._(entry, progress);
  }

  void update(int sent, int total) => _progress.value = (sent, total);

  void close() {
    _entry.remove();
    _progress.dispose();
  }

  /// "파일 올리는 중 45% (5.4MB / 12.0MB)"
  static String label(int sent, int total) {
    if (total <= 0) return '파일 올리는 중';
    final percent = (sent * 100 / total).round().clamp(0, 100);
    return '파일 올리는 중 $percent% (${_mb(sent)} / ${_mb(total)})';
  }

  static String _mb(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
}

class _UploadToastBox extends StatelessWidget {
  const _UploadToastBox({required this.sent, required this.total});

  final int sent;
  final int total;

  @override
  Widget build(BuildContext context) {
    // 색과 모양은 짧은 알림(toast)과 같은 곳에서: 사이트 앱이 테마로 바꿉니다.
    final note = Theme.of(context).snackBarTheme;
    final ink = note.contentTextStyle?.color ?? Colors.white;
    return Material(
      color: note.backgroundColor ?? noticeColor,
      elevation: 6,
      shape: note.shape ??
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 320),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  UploadToast.label(sent, total),
                  style: TextStyle(color: ink, fontSize: 14),
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: total <= 0 ? null : (sent / total).clamp(0.0, 1.0),
                  minHeight: 3,
                  color: ink,
                  backgroundColor: ink.withValues(alpha: 0.24),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
