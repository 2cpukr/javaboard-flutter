import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/no_seconds.dart';
import '../widgets/paged_list.dart';
import '../widgets/toast.dart';

/// 로그인 기록: 최근 90일의 로그인과 내 계정으로 실패한 시도(새것부터), 다른 기기 모두 로그아웃.
class SignInHistoryScreen extends StatelessWidget {
  const SignInHistoryScreen({super.key, required this.api});

  static const _path = '/api/v1/me/sign-ins';

  final ApiClient api;

  Future<void> _endOthers(BuildContext context) async {
    final sure = await confirm(
        context, '지금 쓰는 이 기기만 남기고 다른 컴퓨터·휴대폰·앱의 로그인을 모두 끊을까요? 연결한 AI 앱도 끊깁니다.',
        action: '모두 로그아웃');
    if (!sure) return;
    try {
      await api.post('$_path/end-others');
      if (context.mounted) toast(context, '다른 기기를 모두 로그아웃했습니다.');
    } catch (e) {
      if (context.mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('로그인 기록')),
        body: PagedList<Map<String, dynamic>>(
          emptyText: '기록이 없습니다.',
          header: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('최근 90일 기록입니다. 모르는 로그인이 있으면 비밀번호를 바꿔 주세요.'),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                      onPressed: () => _endOthers(context),
                      child: const Text('다른 기기 모두 로그아웃')),
                ),
              ],
            ),
          ),
          load: (page) async => pageOf(await api.get('$_path?page=$page')),
          itemBuilder: _row,
        ),
      );

  static Widget _row(BuildContext context, Map<String, dynamic> entry) {
    final success = entry['success'] == true;
    final color = success ? null : Theme.of(context).colorScheme.error;
    final details = [entry['method'], entry['ipAddress'], entry['browser']]
        .where((each) => '${each ?? ''}'.isNotEmpty)
        .join(' · ');
    return ListTile(
      dense: true,
      leading: Icon(success ? Icons.check_circle_outline : Icons.error_outline,
          color: color),
      title: Text('${noSeconds(entry['time'])}  ${entry['result'] ?? ''}',
          style: TextStyle(color: color)),
      subtitle: details.isEmpty ? null : Text(details),
    );
  }
}
