import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';

/// 약관을 브라우저로 엽니다(웹 /policies/<id>와 같은 글).
Future<void> openPolicy(ApiClient api, String url) =>
    launchUrl(Uri.parse(api.resolve(url)),
        mode: LaunchMode.externalApplication);

/// 동의 체크 한 줄: "(필수) 이용약관에 동의합니다  [보기]". 가입·내 정보에서 같이 씁니다.
class ConsentCheck extends StatelessWidget {
  const ConsentCheck({
    super.key,
    required this.title,
    required this.required,
    required this.value,
    required this.onChanged,
    this.onView,
    this.sentence,
  });

  final String title;

  /// 문장을 바꿀 때(기본 "<title>에 동의합니다").
  final String? sentence;
  final bool required;
  final bool value;
  final ValueChanged<bool> onChanged;

  /// "보기"를 눌렀을 때(없으면 버튼 없음).
  final VoidCallback? onView;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Expanded(
        child: CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          value: value,
          onChanged: (v) => onChanged(v ?? false),
          title: Text.rich(TextSpan(children: [
            TextSpan(
              text: required ? '(필수) ' : '(선택) ',
              style: TextStyle(
                  color: required
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant),
            ),
            TextSpan(text: sentence ?? '$title에 동의합니다'),
          ])),
        ),
      ),
      if (onView != null)
        TextButton(onPressed: onView, child: const Text('보기')),
    ]);
  }
}

/// 마케팅 정보를 받을 방법 고르기(동의할 때 하나 이상). 동의하지 않으면 고를 수 없습니다.
class ChannelChoices extends StatelessWidget {
  const ChannelChoices({
    super.key,
    required this.channels,
    required this.chosen,
    required this.enabled,
    required this.onChanged,
  });

  final List<MarketingChannel> channels;
  final Set<String> chosen;
  final bool enabled;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 48, bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('받을 방법 (동의할 때 하나 이상)',
            style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 4),
        Wrap(spacing: 8, children: [
          for (final channel in channels)
            FilterChip(
              label: Text(channel.label),
              selected: chosen.contains(channel.id),
              onSelected: enabled
                  ? (on) => onChanged(on
                      ? {...chosen, channel.id}
                      : ({...chosen}..remove(channel.id)))
                  : null,
            ),
        ]),
      ]),
    );
  }
}
