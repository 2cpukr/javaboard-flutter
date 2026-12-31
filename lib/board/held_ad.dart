import 'package:flutter/material.dart';

import '../widgets/word_text.dart';

/// 사이트의 AI가 광고로 보고 비밀글로 바꾼 내 글이나 댓글([comment])의 안내(웹과 같은 말). [state]는 서버의 `heldAd`이고,
/// 아직 알리지 않았을 때만 "광고가 아닙니다"([onNotAd])가 있습니다.
class HeldAdBox extends StatelessWidget {
  const HeldAdBox(this.state, {super.key, this.onNotAd, this.comment = false});

  final String state;
  final VoidCallback? onNotAd;
  final bool comment;

  static const _says = {
    'CLOSED': 'AI가 광고로 보고 이 글을 비밀글로 바꿨습니다. 지금은 나와 관리자만 봅니다.\n'
        'AI의 평가라 틀릴 수 있습니다. 광고가 아니면 알려 주세요. '
        '잘못 봤으면 다시 공개하고 AI를 고치겠습니다.',
    'OBJECTED': '광고가 아니라고 관리자에게 알렸습니다. 확인하고, AI가 잘못 봤으면 다시 공개하고 AI를 고치겠습니다.\n'
        '그동안은 나와 관리자만 봅니다.',
    'CONFIRMED': '관리자가 광고로 확인해 비밀글로 둔 글입니다. 나와 관리자만 봅니다.',
  };

  static const _saysOfComment = {
    'CLOSED': 'AI가 광고로 보고 이 댓글을 비밀 댓글로 바꿨습니다. 지금은 나와 관리자만 봅니다.\n'
        'AI의 평가라 틀릴 수 있습니다. 광고가 아니면 알려 주세요.',
    'OBJECTED': '광고가 아니라고 관리자에게 알렸습니다. 확인하고, AI가 잘못 봤으면 다시 공개하겠습니다.\n'
        '그동안은 나와 관리자만 봅니다.',
    'CONFIRMED': '관리자가 광고로 확인해 비밀 댓글로 둔 댓글입니다. 나와 관리자만 봅니다.',
  };

  @override
  Widget build(BuildContext context) {
    final says = (comment ? _saysOfComment : _says)[state];
    if (says == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      margin: comment
          ? const EdgeInsets.only(top: 8)
          : const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
      decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(8)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WordText(says,
            style: theme.textTheme.bodyMedium
                ?.copyWith(height: 1.5, color: colors.onSurfaceVariant)),
        if (state == 'CLOSED') ...[
          const SizedBox(height: 4),
          OutlinedButton(onPressed: onNotAd, child: const Text('광고가 아닙니다')),
        ],
      ]),
    );
  }
}
