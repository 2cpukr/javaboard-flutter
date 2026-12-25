import 'package:flutter/material.dart';

import '../auth/session.dart';
import 'article_body.dart';
import 'auth_image.dart';
import 'site_popups.dart' show firstTodayOnDevice;

/// 웹 관리자가 올린 이미지 배너를 한 위치([slot]: HOME_TOP, BOARD_TOP, COMMENTS_BOTTOM)에 보입니다.
/// 배너가 없거나 불러오지 못하면 아무것도 그리지 않습니다. 보인 배너는 서버에 알려
/// 웹과 같은 통계에 세고, 누르면 서버를 거쳐(클릭 수) 배너의 링크를 바깥 브라우저로 엽니다.
/// 노출도 클릭도 웹의 브라우저처럼 이 기기에서 하루에 한 번만 셉니다.
class SiteBanners extends StatefulWidget {
  const SiteBanners(
      {super.key,
      required this.session,
      required this.slot,
      this.now,
      this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final Session session;
  final String slot;
  final EdgeInsets padding;

  /// 테스트에서 정하는 지금 시각.
  final DateTime? now;

  @override
  State<SiteBanners> createState() => _SiteBannersState();
}

class _SiteBannersState extends State<SiteBanners> {
  List<Map<String, dynamic>> _banners = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = widget.session.api;
    try {
      final json = await api.get('/api/v1/banners?slot=${widget.slot}')
          as Map<String, dynamic>;
      final banners =
          ((json['banners'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (!mounted || banners.isEmpty) return;
      setState(() => _banners = banners);
      final seen = json['seenPath'] as String?;
      if (seen == null) return;
      final first = <Object?>[];
      for (final banner in banners) {
        if (await _first(banner, 'seen')) first.add(banner['id']);
      }
      if (first.isNotEmpty) await api.post('$seen?i=${first.join(',')}');
    } catch (_) {
      // 배너는 없어도 되는 것이라 실패해도 화면을 막지 않습니다.
    }
  }

  Future<bool> _first(Map<String, dynamic> banner, String what) =>
      firstTodayOnDevice(
          'banner.${banner['id']}.$what', widget.now ?? DateTime.now());

  /// 배너의 링크를 엽니다. 오늘 두 번째부터는 세지 말라고 붙입니다.
  Future<void> _follow(Map<String, dynamic> banner) async {
    final first = await _first(banner, 'click');
    await openLink(widget.session.api,
        '${banner['clickUrl']}${first ? '' : '?again=true'}');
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
                  onTap:
                      banner['clickUrl'] == null ? null : () => _follow(banner),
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
