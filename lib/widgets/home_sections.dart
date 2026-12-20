import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../screens/article_screen.dart';

/// 첫 화면 위쪽: 최근 글과 인기글(웹 첫 화면과 같은 글, 읽을 수 있는 게시판만).
class HomeSections extends StatelessWidget {
  const HomeSections({super.key, required this.session, required this.home});

  final Session session;

  /// GET /api/v1/home의 응답. 못 불러왔으면 null(아무것도 그리지 않음).
  final Map<String, dynamic>? home;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final recent = _rows('recent');
    final popular = _rows('popular');
    if (recent.isEmpty && popular.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (popular.isNotEmpty) _Section('인기글', popular, session, _shown),
      if (recent.isNotEmpty) _Section('최근 글', recent, session, _shown),
      const Divider(height: 1),
    ]);
  }

  List<Map<String, dynamic>> _rows(String key) =>
      ((home?[key] as List?) ?? const []).cast<Map<String, dynamic>>();
}

class _Section extends StatefulWidget {
  const _Section(this.title, this.rows, this.session, this.shown);

  final String title;
  final List<Map<String, dynamic>> rows;
  final Session session;
  final int shown;

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final rows = _all ? widget.rows : widget.rows.take(widget.shown);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
        child: Row(children: [
          Expanded(
              child: Text(widget.title, style: theme.textTheme.titleMedium)),
          if (widget.rows.length > widget.shown)
            TextButton(
              onPressed: () => setState(() => _all = !_all),
              child: Text(_all ? '접기' : '더 보기'),
            ),
        ]),
      ),
      for (final row in rows)
        Builder(builder: (context) {
          final article = row['article'] as Map<String, dynamic>;
          final comments = (article['comments'] as num?)?.toInt() ?? 0;
          return ListTile(
            dense: true,
            title: Text(
              '${article['secret'] == true ? '🔒 ' : ''}${article['title']}'
              '${comments > 0 ? ' [$comments]' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge,
            ),
            subtitle: Text(
                '${row['boardName']} · ${article['author']} · ${article['date']}',
                style: small),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ArticleScreen(
                  session: widget.session,
                  boardCode: row['boardCode'] as String,
                  articleId: (article['id'] as num).toInt()),
            )),
          );
        }),
    ]);
  }
}
