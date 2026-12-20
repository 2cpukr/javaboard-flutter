import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../api/api_client.dart';
import '../widgets/delete_menu.dart';
import '../widgets/linked_text.dart';
import '../widgets/member_name.dart';

/// 글 보기: 본문, 글쓴이 공개 프로필(있을 때만), 댓글(스크롤하면 더 불러오기).
class ArticleScreen extends StatefulWidget {
  const ArticleScreen({
    super.key,
    required this.session,
    required this.boardCode,
    required this.articleId,
  });

  final Session session;
  final String boardCode;
  final int articleId;

  @override
  State<ArticleScreen> createState() => _ArticleScreenState();
}

class _ArticleScreenState extends State<ArticleScreen> {
  ArticleDetail? _article;
  final _comments = <Comment>[];
  int _commentPage = 1;
  int _commentPages = 1;
  bool _loadingComments = false;
  Object? _error;

  String get _path =>
      '/api/v1/boards/${widget.boardCode}/articles/${widget.articleId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json = await widget.session.api.get(_path) as Map<String, dynamic>;
      final article = ArticleDetail.from(json);
      setState(() {
        _article = article;
        _comments
          ..clear()
          ..addAll(article.comments.items);
        _commentPage = article.comments.current;
        _commentPages = article.comments.total;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    }
  }

  Future<void> _moreComments() async {
    if (_loadingComments || _commentPage >= _commentPages) return;
    setState(() => _loadingComments = true);
    try {
      final json = await widget.session.api
              .get('$_path/comments?page=${_commentPage + 1}')
          as Map<String, dynamic>;
      final page = CommentPage.from(json);
      setState(() {
        _comments.addAll(page.items);
        _commentPage = page.current;
        _commentPages = page.total;
      });
    } catch (_) {
      // 다음 스크롤에 다시 시도합니다.
    } finally {
      setState(() => _loadingComments = false);
    }
  }

  /// 지우고 결과를 알립니다(답글이 있는 글 409 등은 서버 문구 그대로).
  Future<bool> _delete(String path, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.session.api.delete(path);
      messenger.showSnackBar(SnackBar(content: Text(done)));
      return true;
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('$e')));
    }
    return false;
  }

  Future<void> _deleteArticle() async {
    if (await _delete(_path, '글을 삭제했습니다.') && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _deleteComment(Comment c) async {
    if (await _delete('$_path/comments/${c.id}', '댓글을 삭제했습니다.')) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final article = _article;
    return Scaffold(
      appBar: AppBar(actions: [
        if (article != null && article.canDelete)
          DeleteMenu(
            what: '글',
            asManager: !article.mine,
            onDelete: _deleteArticle,
          ),
      ]),
      body: _error != null
          ? Center(
              child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('$_error', textAlign: TextAlign.center),
            ))
          : article == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _load,
                  child: NotificationListener<ScrollNotification>(
                    onNotification: (n) {
                      if (n.metrics.extentAfter < 400) _moreComments();
                      return false;
                    },
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        ..._header(context, article),
                        if (article.authorBio != null &&
                            article.authorBio!.isNotEmpty)
                          AuthorBio(
                              name: article.author.name,
                              parts: article.authorBio!),
                        const Divider(height: 32),
                        Text('댓글 ${article.comments.count}',
                            style: Theme.of(context).textTheme.titleSmall),
                        for (final c in _comments) _comment(context, c),
                        if (_loadingComments)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (_commentPage < _commentPages)
                          // 화면이 짧아 스크롤할 수 없을 때를 위한 버튼.
                          TextButton(
                            onPressed: _moreComments,
                            child: const Text('댓글 더 보기'),
                          ),
                      ],
                    ),
                  ),
                ),
    );
  }

  List<Widget> _header(BuildContext context, ArticleDetail article) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return [
      Text.rich(
          TextSpan(children: [
            if (article.secret)
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.lock_outline,
                      size: 20, semanticLabel: '비밀글', color: theme.hintColor),
                ),
              ),
            TextSpan(text: article.title),
          ]),
          style: theme.textTheme.titleLarge),
      const SizedBox(height: 8),
      Row(children: [
        Flexible(
            child: MemberName(article.author,
                api: widget.session.api,
                signedIn: widget.session.signedIn,
                style: small)),
        Text(' · ${article.writtenAt} · 조회 ${article.views}', style: small),
      ]),
      const Divider(height: 32),
      SelectableText(article.body, style: theme.textTheme.bodyLarge),
      const SizedBox(height: 24),
    ];
  }

  Widget _comment(BuildContext context, Comment c) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Padding(
      padding: EdgeInsets.only(left: c.reply ? 24 : 0, top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!c.deleted)
            Row(children: [
              Flexible(
                child: MemberName(c.author,
                    api: widget.session.api,
                    signedIn: widget.session.signedIn,
                    style: small?.copyWith(fontWeight: FontWeight.w600)),
              ),
              Text(' · ${c.writtenAt}', style: small),
              if (c.secret && !c.hidden)
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Icon(Icons.lock_outline,
                      size: 14, semanticLabel: '비밀 댓글', color: theme.hintColor),
                ),
              const Spacer(),
              if (c.canDelete)
                SizedBox(
                  height: 24,
                  child: DeleteMenu(
                    what: '댓글',
                    asManager: !c.mine,
                    small: true,
                    onDelete: () => _deleteComment(c),
                  ),
                ),
            ]),
          const SizedBox(height: 4),
          Text(
            c.deleted
                ? '삭제된 댓글입니다.'
                : c.hidden
                    ? '비밀 댓글입니다.'
                    : c.content,
            style: c.deleted || c.hidden
                ? theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.disabledColor)
                : theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// 글 아래 "OOO 프로필" 칸(웹과 같음). 빈 프로필이면 만들지 않습니다.
class AuthorBio extends StatelessWidget {
  const AuthorBio({super.key, required this.name, required this.parts});

  final String name;
  final List<TextPart> parts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$name 프로필',
              style: theme.textTheme.labelSmall
                  ?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          LinkedText(parts, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}
