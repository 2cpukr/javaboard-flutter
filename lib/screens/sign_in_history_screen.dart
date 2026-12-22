import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/paged_list.dart';

/// 로그인 기록 한 줄(GET /api/v1/me/sign-ins의 rows).
class SignInEntry {
  const SignInEntry(this.time, this.success, this.method, this.result,
      this.ipAddress, this.browser);

  factory SignInEntry.from(Map<String, dynamic> json) => SignInEntry(
        (json['time'] as String?) ?? '',
        json['success'] == true,
        (json['method'] as String?) ?? '',
        (json['result'] as String?) ?? '',
        (json['ipAddress'] as String?) ?? '',
        (json['browser'] as String?) ?? '',
      );

  final String time;
  final bool success;
  final String method;
  final String result;
  final String ipAddress;
  final String browser;
}

class SignInPage {
  const SignInPage(this.rows, this.total, this.page, this.totalPages);

  factory SignInPage.from(Map<String, dynamic> json) => SignInPage(
        ((json['rows'] as List?) ?? const [])
            .map((r) => SignInEntry.from(r as Map<String, dynamic>))
            .toList(),
        (json['total'] as num?)?.toInt() ?? 0,
        (json['page'] as num?)?.toInt() ?? 1,
        (json['totalPages'] as num?)?.toInt() ?? 1,
      );

  final List<SignInEntry> rows;
  final int total;
  final int page;
  final int totalPages;
}

Future<SignInPage> loadSignIns(ApiClient api, int page) async =>
    SignInPage.from(await api.get('/api/v1/me/sign-ins?page=$page')
        as Map<String, dynamic>);

/// 로그인 기록 한 줄 화면.
class SignInTile extends StatelessWidget {
  const SignInTile(this.entry, {super.key});

  final SignInEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = entry.success ? null : theme.colorScheme.error;
    final details = [entry.method, entry.ipAddress, entry.browser]
        .where((s) => s.isNotEmpty)
        .join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(
        entry.success ? Icons.check_circle_outline : Icons.error_outline,
        color: color,
      ),
      title: Text('${entry.time}  ${entry.result}',
          style: TextStyle(color: color)),
      subtitle: details.isEmpty ? null : Text(details),
    );
  }
}

/// 내 정보에 넣는 "최근 로그인 기록" 칸: 최근 10개와 "전체 보기".
class RecentSignIns extends StatefulWidget {
  const RecentSignIns({super.key, required this.api});

  static const shown = 10;

  final ApiClient api;

  @override
  State<RecentSignIns> createState() => _RecentSignInsState();
}

class _RecentSignInsState extends State<RecentSignIns> {
  late final Future<SignInPage> _first = loadSignIns(widget.api, 1);

  Future<void> _endOthers() async {
    final sure = await confirm(
        context, '지금 쓰는 이 기기만 남기고 다른 컴퓨터·휴대폰·앱의 로그인을 모두 끊을까요? 연결한 AI 앱도 끊깁니다.',
        action: '모두 로그아웃');
    if (!sure) return;
    try {
      await widget.api.post('/api/v1/me/sign-ins/end-others');
      if (mounted) toast(context, '다른 기기를 모두 로그아웃했습니다.');
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<SignInPage>(
      future: _first,
      builder: (context, snap) {
        if (snap.hasError) return const SizedBox.shrink();
        final page = snap.data;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 40),
            Row(children: [
              Expanded(
                child: Text('최근 로그인 기록', style: theme.textTheme.titleMedium),
              ),
              if (page != null && page.total > RecentSignIns.shown)
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => SignInHistoryScreen(api: widget.api)),
                  ),
                  child: const Text('전체 보기'),
                ),
            ]),
            Text('최근 90일 기록입니다. 모르는 로그인이 있으면 비밀번호를 바꿔 주세요.',
                style: theme.textTheme.bodySmall),
            if (page == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (page.rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('기록이 없습니다.'),
              )
            else
              for (final e in page.rows.take(RecentSignIns.shown))
                SignInTile(e),
            if (page != null)
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton(
                    onPressed: _endOthers, child: const Text('다른 기기 모두 로그아웃')),
              ),
          ],
        );
      },
    );
  }
}

/// 로그인 기록 전체 보기(최근 90일). 스크롤하면 다음 페이지를 불러옵니다.
class SignInHistoryScreen extends StatefulWidget {
  const SignInHistoryScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<SignInHistoryScreen> createState() => _SignInHistoryScreenState();
}

class _SignInHistoryScreenState extends State<SignInHistoryScreen> {
  final _rows = <SignInEntry>[];
  int _page = 0;
  int _totalPages = 1;
  int _total = 0;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    setState(() => _loading = true);
    try {
      final page = await loadSignIns(widget.api, _page + 1);
      if (!mounted) return;
      setState(() {
        _rows.addAll(page.rows);
        _page = page.page;
        _totalPages = page.totalPages;
        _total = page.total;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_total > 0 ? '로그인 기록 ($_total)' : '로그인 기록')),
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 400) _more();
          return false;
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('최근 90일 동안의 로그인과 내 계정으로 실패한 시도입니다.'),
            ),
            for (final e in _rows) SignInTile(e),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text('$_error', textAlign: TextAlign.center),
              )
            else if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_page < _totalPages)
              TextButton(onPressed: _more, child: const Text('더 보기'))
            else if (_rows.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('기록이 없습니다.', textAlign: TextAlign.center),
              ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
