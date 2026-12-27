import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../widgets/linked_text.dart';

/// "OOO 프로필" 팝업(웹의 프로필 보기와 같음).
/// 비공개·빈 프로필, 프로필 기능이 꺼진 경우(404)는 오류 대신 빈 칸으로 둡니다.
Future<void> showProfileDialog(
    BuildContext context, ApiClient api, Author author) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('${author.name} 프로필'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, maxWidth: 384),
        child: FutureBuilder<List<TextPart>>(
          future: _load(api, author.key!),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            return SingleChildScrollView(
              child: LinkedText(snap.data ?? const [],
                  style: Theme.of(context).textTheme.bodyMedium),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('닫기'),
        ),
      ],
    ),
  );
}

Future<List<TextPart>> _load(ApiClient api, String key) async {
  try {
    final json =
        await api.get('/api/v1/members/${Uri.encodeComponent(key)}/profile')
            as Map<String, dynamic>;
    return TextPart.listFrom(json['parts']);
  } catch (_) {
    return const [];
  }
}
