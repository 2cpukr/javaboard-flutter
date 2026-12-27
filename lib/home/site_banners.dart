import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_body.dart';
import '../photo/auth_image.dart';
import 'site_popups.dart' show firstTodayOnDevice;

/// 웹 관리자가 올린 이미지 배너를 한 위치([slot]: HOME_TOP, BOARD_TOP, COMMENTS_BOTTOM)에 보입니다.
/// 배너가 없거나 불러오지 못하면 아무것도 그리지 않습니다. 앱으로 돌아오거나 [reload]가 울리면
/// 보던 배너를 둔 채 새로 받아, 웹에서 바꾼 것이 앱을 다시 켜지 않아도 보입니다. 보인 배너는 서버에 알려
/// 웹과 같은 통계에 세고, 누르면 서버를 거쳐(클릭 수) 배너의 링크를 바깥 브라우저로 엽니다.
/// 노출도 클릭도 위치마다 하루에 한 번만 세는데, 그것은 서버가 확인합니다([ApiClient.report],
/// 클릭은 링크를 여는 브라우저).
class SiteBanners extends StatefulWidget {
  const SiteBanners(
      {super.key,
      required this.session,
      required this.slot,
      this.reload,
      this.now,
      this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final Session session;
  final String slot;
  final EdgeInsets padding;

  /// 이 화면을 당겨 새로고침할 때 울리는 것.
  final Listenable? reload;

  /// 테스트에서 정하는 지금 시각.
  final DateTime? now;

  @override
  State<SiteBanners> createState() => _SiteBannersState();
}

class _SiteBannersState extends State<SiteBanners> {
  List<Map<String, dynamic>> _banners = const [];
  late final AppLifecycleListener _life;

  /// 몇 번째로 물은 것인지. 늦게 온 앞의 답이 새 답을 덮지 않게 합니다.
  int _asked = 0;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onShow: _load);
    widget.reload?.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(SiteBanners before) {
    super.didUpdateWidget(before);
    if (before.reload != widget.reload) {
      before.reload?.removeListener(_load);
      widget.reload?.addListener(_load);
    }
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_load);
    _life.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final turn = ++_asked;
    final api = widget.session.api;
    try {
      final json = await api.get('/api/v1/banners?slot=${widget.slot}')
          as Map<String, dynamic>;
      final banners =
          ((json['banners'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (!mounted || turn != _asked) return;
      if (banners.isNotEmpty || _banners.isNotEmpty) {
        setState(() => _banners = banners);
      }
      final seen = json['seenPath'] as String?;
      if (seen == null) return;
      final first = <String>[];
      for (final banner in banners) {
        final place = '${banner['id']}-${widget.slot}';
        if (await firstTodayOnDevice(
            'banner.$place.seen', widget.now ?? DateTime.now())) {
          first.add(place);
        }
      }
      if (first.isNotEmpty) await api.report('$seen?i=${first.join(',')}');
    } catch (_) {
      // 배너는 없어도 되는 것이라 실패해도 화면을 막지 않습니다.
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_banners.isEmpty) return const SizedBox.shrink();
    final api = widget.session.api;
    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final banner in _banners)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: InkWell(
                  onTap: banner['clickUrl'] == null
                      ? null
                      : () => openLink(api, '${banner['clickUrl']}'),
                  child: AuthImage('${banner['imageUrl']}',
                      api: api, label: '${banner['alt'] ?? ''}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
