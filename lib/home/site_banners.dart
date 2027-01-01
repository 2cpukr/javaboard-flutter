import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_body.dart';
import '../photo/auth_image.dart';
import 'slot_banners.dart';

/// 웹 관리자가 올린 이미지 배너를 한 위치([slot]: HOME_TOP, BOARD_TOP, COMMENTS_BOTTOM)에 보입니다.
/// 배너가 없거나 불러오지 못하면 아무것도 그리지 않습니다. 그림이 오기 전에는 그 크기만큼 자리를 비워, 아래 글이
/// 움직이지 않습니다. [reload]가 울리거나 5분 넘게 지나 앱으로 돌아오면 보던 배너를 둔 채 새로 받아, 웹에서
/// 바꾼 것이 앱을 다시 켜지 않아도 보입니다. 보인 배너는 서버에 알려 웹과 같은 통계에 세고, 누르면 서버를 거쳐(클릭 수) 배너의 링크를
/// 바깥 브라우저로 엽니다. 노출도 클릭도 위치마다 하루에 한 번만 세는데, 그것은 서버가 확인합니다
/// ([ApiClient.report], 클릭은 링크를 여는 브라우저).
class SiteBanners extends StatefulWidget {
  const SiteBanners(
      {super.key,
      required this.session,
      required this.slot,
      this.banners,
      this.reload,
      this.now,
      this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 0)});

  final Session session;
  final String slot;
  final EdgeInsets padding;

  /// 화면보다 먼저 물어 둔 배너(첫 화면). 없으면 이 위젯이 뜰 때 묻습니다.
  final SlotBanners? banners;

  /// 이 화면을 당겨 새로고침할 때 울리는 것.
  final Listenable? reload;

  /// 테스트에서 정하는 지금 시각.
  final DateTime? now;

  @override
  State<SiteBanners> createState() => _SiteBannersState();
}

class _SiteBannersState extends State<SiteBanners> {
  late final SlotBanners _banners;
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _banners =
        widget.banners ?? (SlotBanners(widget.session, widget.slot)..load());
    _banners.addListener(_changed);
    _tellSeen();
    _life = AppLifecycleListener(onShow: _banners.load);
    widget.reload?.addListener(_reload);
  }

  @override
  void didUpdateWidget(SiteBanners before) {
    super.didUpdateWidget(before);
    if (before.reload != widget.reload) {
      before.reload?.removeListener(_reload);
      widget.reload?.addListener(_reload);
    }
  }

  @override
  void dispose() {
    widget.reload?.removeListener(_reload);
    _life.dispose();
    _banners.removeListener(_changed);
    if (widget.banners == null) _banners.dispose();
    super.dispose();
  }

  void _reload() => _banners.load(fresh: true);

  void _changed() {
    setState(() {});
    _tellSeen();
  }

  void _tellSeen() => _banners.tellSeen(widget.now ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    if (_banners.all.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final banner in _banners.all)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: _banners.recalled
                    ? _sized(
                        banner,
                        ColoredBox(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest))
                    : _banner(banner),
              ),
            ),
        ],
      ),
    );
  }

  Widget _banner(Map<String, dynamic> banner) {
    final api = widget.session.api;
    return InkWell(
      onTap: banner['clickUrl'] == null
          ? null
          : () => openLink(api, '${banner['clickUrl']}'),
      child: _sized(
          banner,
          Stack(fit: StackFit.passthrough, children: [
            AuthImage('${banner['imageUrl']}',
                api: api, label: '${banner['alt'] ?? ''}'),
            if (banner['paid'] == true)
              const Positioned(top: 4, right: 4, child: _PaidMark()),
          ])),
    );
  }

  /// 그림의 크기를 알면 그만큼 자리를 잡습니다.
  Widget _sized(Map<String, dynamic> banner, Widget child) =>
      switch (SlotBanners.ratio(banner)) {
        final ratio? => AspectRatio(aspectRatio: ratio, child: child),
        null => child,
      };
}

/// 돈을 받고 내는 배너의 오른쪽 위에 붙는 "광고"(웹과 같음).
class _PaidMark extends StatelessWidget {
  const _PaidMark();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
            color: const Color(0x8C0F172A),
            borderRadius: BorderRadius.circular(3)),
        child: const Text('광고',
            style: TextStyle(fontSize: 11, height: 1.3, color: Colors.white)),
      );
}
