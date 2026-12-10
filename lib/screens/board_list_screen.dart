import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// 첫 화면: 게시판 목록. 서버에 회원용 API가 생기면 실제 목록을 불러옵니다.
class BoardListScreen extends StatelessWidget {
  const BoardListScreen({super.key, required this.api});

  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('javaboard')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '게시판 목록이 여기에 나옵니다.\n서버: ${api.baseUrl}',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
