import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import 'article_body.dart';
import 'auth_image.dart';
import 'rich_body.dart' show SizedPhoto;

/// "보지 않기"를 고른 팝업과 오늘 이미 센 팝업·배너를 기기에 기억합니다(key → 언제까지, 밀리초).
abstract class HiddenPopups {
  Future<int?> until(String key);
  Future<void> hide(String key, int until);
}

/// 기기의 저장소에 둡니다(서버에는 수만 알리고, 누가 숨겼는지는 보내지 않습니다).
class DeviceHiddenPopups implements HiddenPopups {
  static const _storage = FlutterSecureStorage();

  @override
  Future<int?> until(String key) async =>
      int.tryParse(await _storage.read(key: 'popupHidden.$key') ?? '');

  @override
  Future<void> hide(String key, int until) =>
      _storage.write(key: 'popupHidden.$key', value: '$until');
}

/// 이 기기에서 오늘 처음 하는 일([name])이면 true로 답하고 그날 자정까지 기억합니다.
/// 하루에 한 번만 세는 배너·팝업 통계에 씁니다. 저장소를 못 쓰면 처음으로 봅니다.
Future<bool> firstTodayOnDevice(String name, DateTime today) async {
  final store = SitePopups.store;
  try {
    final until = await store.until(name);
    if (until != null && today.millisecondsSinceEpoch < until) return false;
    await store.hide(
        name,
        DateTime(today.year, today.month, today.day + 1)
            .millisecondsSinceEpoch);
  } catch (_) {
    // 기억하지 못하면 다음에 한 번 더 셉니다.
  }
  return true;
}

/// 웹 관리자가 만든 팝업 공지를 차례로 띄웁니다([home]이면 첫 화면 팝업도).
/// "오늘 하루 보지 않기"를 고르면 그 날짜까지 이 기기에서 다시 띄우지 않습니다
/// (key는 팝업 번호라 내용을 고쳐도 같음). 통계에는 웹의 브라우저처럼 이 기기에서
/// 하루에 한 번만 알립니다(노출·클릭·보지 않기마다). 불러오지 못하면 아무것도 하지 않습니다.
class SitePopups {
  SitePopups._();

  /// 테스트에서 바꿔 끼울 수 있는 저장소.
  static HiddenPopups store = DeviceHiddenPopups();

  static Future<void> show(BuildContext context, Session session,
      {bool home = false, DateTime? now}) async {
    final api = session.api;
    final List<Map<String, dynamic>> popups;
    try {
      final json =
          await api.get('/api/v1/popups?home=$home') as Map<String, dynamic>;
      popups =
          ((json['popups'] as List?) ?? const []).cast<Map<String, dynamic>>();
    } catch (_) {
      return;
    }
    for (final popup in popups) {
      final key = '${popup['key']}';
      final today = now ?? DateTime.now();
      int? until;
      try {
        until = await store.until(key);
      } catch (_) {
        // 저장소를 못 읽으면 숨기지 않은 것으로 봅니다.
      }
      if (until != null && today.millisecondsSinceEpoch < until) continue;
      if (!context.mounted) return;
      final report = popup['reportPath'] as String?;
      if (report != null &&
          await firstTodayOnDevice(_counted(popup, 'seen'), today)) {
        api.post('$report/seen').ignore();
      }
      if (!context.mounted) return;
      final hide = await showDialog<bool>(
          context: context,
          builder: (_) =>
              _PopupDialog(session: session, popup: popup, today: today));
      if (hide == true) {
        final days = (popup['hideDays'] as num?)?.toInt() ?? 1;
        final end = DateTime(today.year, today.month, today.day + days);
        try {
          await store.hide(key, end.millisecondsSinceEpoch);
        } catch (_) {
          // 기억하지 못해도 팝업은 닫습니다.
        }
        if (report != null &&
            await firstTodayOnDevice(_counted(popup, 'hidden'), today)) {
          api.post('$report/hidden').ignore();
        }
      }
    }
  }

  static String _counted(Map<String, dynamic> popup, String what) =>
      'counted.${popup['id']}.$what';

  /// 팝업의 링크를 엽니다. 오늘 두 번째부터는 세지 말라고 붙입니다.
  static Future<void> _follow(
      ApiClient api, Map<String, dynamic> popup, DateTime today) async {
    final first = await firstTodayOnDevice(_counted(popup, 'click'), today);
    await openLink(api, '${popup['clickUrl']}${first ? '' : '?again=true'}');
  }
}

class _PopupDialog extends StatefulWidget {
  const _PopupDialog(
      {required this.session, required this.popup, required this.today});

  final Session session;
  final Map<String, dynamic> popup;
  final DateTime today;

  @override
  State<_PopupDialog> createState() => _PopupDialogState();
}

class _PopupDialogState extends State<_PopupDialog> {
  bool _hide = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final popup = widget.popup;
    final api = widget.session.api;
    final html = popup['html'] as String?;
    final hideLabel = popup['hideLabel'] as String?;
    final background = popup['backgroundUrl'] as String?;
    return AlertDialog(
      semanticLabel: '${popup['name'] ?? '공지'}',
      contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (background != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AuthImage(background, api: api, label: ''),
              ),
            if (html != null)
              HtmlWidget(
                html,
                textStyle: theme.textTheme.bodyLarge,
                customWidgetBuilder: (element) {
                  final src = element.attributes['src'];
                  if (element.localName != 'img' || src == null) return null;
                  return SizedPhoto(element.classes,
                      child: AuthImage(src,
                          api: api, label: element.attributes['alt']));
                },
                onTapUrl: (url) => openLink(api, url),
              )
            else
              Text('${popup['text'] ?? ''}', style: theme.textTheme.bodyLarge),
            if (popup['clickUrl'] != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => SitePopups._follow(api, popup, widget.today),
                  child: const Text('자세히 보기'),
                ),
              ),
          ],
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actions: [
        if (hideLabel != null)
          InkWell(
            onTap: () => setState(() => _hide = !_hide),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Checkbox(
                  value: _hide,
                  onChanged: (v) => setState(() => _hide = v == true)),
              Text(hideLabel),
              const SizedBox(width: 8),
            ]),
          )
        else
          const SizedBox.shrink(),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_hide),
          child: const Text('닫기'),
        ),
      ],
    );
  }
}
