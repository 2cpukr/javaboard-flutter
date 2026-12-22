import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../widgets/consent_tiles.dart';
import '../widgets/form_parts.dart';
import '../widgets/required_mark.dart';

/// 상담 문의 보내기(웹의 문의 폼과 같은 칸): 제목, 이름, 연락처, 내용, 개인정보 동의. 늘 비밀글로 저장되고 답변은
/// 내 문의에 달린 댓글로 봅니다. 보내면 true로 닫힙니다.
class InquiryScreen extends StatefulWidget {
  const InquiryScreen(
      {super.key, required this.api, required this.path, required this.form});

  final ApiClient api;

  /// `/api/v1/boards/<코드>/contact`.
  final String path;

  /// 처음 값과 동의서(`GET contact`: name, contact, content, consent).
  final Map<String, dynamic> form;

  /// 처음 값을 받아 화면을 엽니다. 보냈으면 true.
  static Future<bool> open(
      BuildContext context, ApiClient api, String boardCode) async {
    final path = '/api/v1/boards/$boardCode/contact';
    final form = await api.get(path) as Map<String, dynamic>;
    if (!context.mounted) return false;
    if (form['consent'] == null) {
      throw FormProblem('지금은 문의를 받을 수 없습니다.');
    }
    return await Navigator.of(context).push<Object?>(MaterialPageRoute(
            builder: (_) => InquiryScreen(api: api, path: path, form: form))) ==
        true;
  }

  @override
  State<InquiryScreen> createState() => _InquiryScreenState();
}

class _InquiryScreenState extends State<InquiryScreen> {
  late final String _template = '${widget.form['content'] ?? ''}';
  late final Map _consent = widget.form['consent'] as Map;
  final _title = TextEditingController();
  late final _name =
      TextEditingController(text: '${widget.form['name'] ?? ''}');
  late final _contact =
      TextEditingController(text: '${widget.form['contact'] ?? ''}');
  late final _content = TextEditingController(text: _template);
  final _once = RequestKey();
  bool _agreed = false;

  @override
  void dispose() {
    for (final each in [_title, _name, _contact, _content]) {
      each.dispose();
    }
    super.dispose();
  }

  Future<Object?> _send() async {
    if (!_agreed) throw FormProblem('개인정보 수집·이용에 동의해야 문의할 수 있습니다.');
    await widget.api.postOnce(_once, widget.path, {
      'title': _title.text.trim(),
      'name': _name.text.trim(),
      'contact': _contact.text.trim(),
      'content': _content.text,
      'agreeInquiry': true,
    });
    return true;
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: '문의하기',
        action: '보내기',
        changed: () =>
            _title.text.trim().isNotEmpty || _content.text != _template,
        send: _send,
        children: [
          TextField(
            controller: _title,
            maxLength: 200,
            decoration: const InputDecoration(
                label: RequiredLabel('제목'), counterText: ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            maxLength: 30,
            decoration: const InputDecoration(
                label: RequiredLabel('이름'), counterText: ''),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _contact,
            maxLength: 100,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
                label: RequiredLabel('연락처'),
                helperText: '010-1234-5678 또는 name@example.com',
                counterText: ''),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _content,
            minLines: 6,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            decoration: const InputDecoration(
                label: RequiredLabel('내용'),
                alignLabelWithHint: true,
                border: OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          ConsentCheck(
            title: '${_consent['title']}',
            sentence: '${_consent['title']}',
            required: true,
            value: _agreed,
            onChanged: (v) => setState(() => _agreed = v),
            onView: () => showDialog<void>(
              context: context,
              builder: (context) => AlertDialog(
                title: Text('${_consent['title']}'),
                content: SingleChildScrollView(
                    child: SelectableText('${_consent['content']}')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('닫기')),
                ],
              ),
            ),
          ),
          const RequiredNote(padding: EdgeInsets.only(top: 8)),
        ],
      );
}
