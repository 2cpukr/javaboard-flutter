import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../board/rich_body.dart';
import '../widgets/linked_text.dart';
import 'member_models.dart';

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
        child: FutureBuilder<_Profile>(
          future: _load(api, author.key!),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final (:parts, :html) = snap.data!;
            final style = Theme.of(context).textTheme.bodyMedium;
            return SingleChildScrollView(
              child: html == null
                  ? LinkedText(parts, style: style)
                  // 창이 내용의 폭을 물을 때 꾸민 글은 답하지 못해, 폭을 정해 둡니다.
                  : SizedBox(
                      width: 384,
                      child: RichBody(html, api: api, style: style)),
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

/// [html]은 웹편집기로 쓴 글의 꾸민 모양, 텍스트로 썼으면 없습니다.
typedef _Profile = ({List<TextPart> parts, String? html});

Future<_Profile> _load(ApiClient api, String key) async {
  try {
    final json =
        await api.get('/api/v1/members/${Uri.encodeComponent(key)}/profile')
            as Map<String, dynamic>;
    return (
      parts: TextPart.listFrom(json['parts']),
      html: json['html'] as String?
    );
  } catch (_) {
    return (parts: const <TextPart>[], html: null);
  }
}
