import 'package:flutter/material.dart';

import '../board/feed_row.dart';
import '../widgets/faint_color.dart';
import '../widgets/note_button.dart';
import '../widgets/shown_values.dart';

/// 글쓰기 화면의 맨 아래 한 줄: 붙이는 버튼([tools]: 그림, 이름, 하는 일. 하는 일이 없으면 못 누름), 붙인 파일 수,
/// 비밀글, 글자 수. 자판이 올라오면 그 바로 위에 있습니다.
class WriteFoot extends StatelessWidget {
  const WriteFoot({
    super.key,
    this.toolsKey,
    required this.tools,
    required this.attached,
    this.maxFiles,
    this.secret,
    this.onSecret,
    this.secretReaders,
    this.length,
    required this.maxLength,
  });

  /// 올리는 동안의 진행 표시를 붙일 자리.
  final Key? toolsKey;
  final List<(IconData, String, VoidCallback?)> tools;
  final int attached;

  /// 붙일 수 있는 파일 수. 0이면 파일을 붙이지 않는 게시판, null이면 서버가 알려 주지 않음.
  final int? maxFiles;

  /// 비밀글인지. 고를 수 없는 게시판이면 null.
  final bool? secret;
  final ValueChanged<bool>? onSecret;

  /// 비밀글로 하면 볼 사람(물음표로 보임). 알릴 것이 없으면 null.
  final String? secretReaders;

  /// 본문의 글자 수(모르면 null)와 한도(없으면 0).
  final int? length;
  final int maxLength;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = ArticleTile.metaStyle(context);
    final max = maxFiles;
    final long = (length ?? 0) > maxLength;
    return DecoratedBox(
      decoration: BoxDecoration(
          border:
              Border(top: BorderSide(color: theme.colorScheme.outlineVariant))),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            const SizedBox(width: 4),
            Row(key: toolsKey, mainAxisSize: MainAxisSize.min, children: [
              for (final (icon, label, onPressed) in tools)
                IconButton(
                    tooltip: label, icon: Icon(icon), onPressed: onPressed),
            ]),
            if (max == null ? attached > 0 : max > 0)
              Text(max == null ? '$attached' : '$attached/$max',
                  semanticsLabel:
                      '첨부 $attached개${max == null ? '' : ', $max개까지'}',
                  style: small),
            if (secret case final secret?)
              MergeSemantics(
                child: InkWell(
                  onTap: onSecret == null ? null : () => onSecret!(!secret),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Checkbox(
                        value: secret,
                        visualDensity: const VisualDensity(horizontal: -2),
                        onChanged:
                            onSecret == null ? null : (v) => onSecret!(v!)),
                    Text('비밀글', style: small),
                  ]),
                ),
              ),
            if (secret != null)
              if (secretReaders case final readers?)
                NoteButton(about: '비밀글', note: '비밀글로 하면 $readers.'),
            Expanded(
              child: maxLength == 0 || length == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(left: 8, right: 16),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text('${commas(length!)} / ${commas(maxLength)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: long
                                    ? theme.colorScheme.error
                                    : faintTextColor(context))),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
