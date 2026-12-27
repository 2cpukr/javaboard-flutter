import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../board/article_body.dart';
import '../widgets/toast.dart';

/// 글·댓글·쪽지 신고 창. [path]는 신고 주소(.../articles/12/report 등). 신고 항목은 서버가 주고, "기타"는 사유를 꼭 적습니다.
Future<void> showReportDialog(
    BuildContext context, ApiClient api, String path) async {
  final Map<String, dynamic> target;
  try {
    target = await api.get(path) as Map<String, dynamic>;
  } catch (e) {
    if (context.mounted) toast(context, '$e');
    return;
  }
  if (!context.mounted) return;
  if (target['reported'] == true) {
    toast(context, '이미 신고했습니다.');
    return;
  }
  if (target['refused'] == true) {
    toast(context, '지금은 신고할 수 없습니다.');
    return;
  }
  final done = await showDialog<bool>(
    context: context,
    builder: (_) => _ReportDialog(api: api, path: path, target: target),
  );
  if (done == true && context.mounted) toast(context, '신고했습니다.');
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog(
      {required this.api, required this.path, required this.target});

  final ApiClient api;
  final String path;
  final Map<String, dynamic> target;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  static const _other = '기타';
  final _detail = TextEditingController();
  String? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason == null) {
      setState(() => _error = '신고 항목을 골라 주세요.');
      return;
    }
    if (_reason == _other && _detail.text.trim().isEmpty) {
      setState(() => _error = '기타는 사유를 적어 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.post(widget.path, {
        'reason': _reason,
        if (_detail.text.trim().isNotEmpty) 'detail': _detail.text.trim(),
      });
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reasons = [
      ...((widget.target['reasons'] as List?) ?? const []).cast<String>(),
      _other,
    ];
    return AlertDialog(
      title: const Text('신고'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.target['summary'] ?? ''}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (value) => setState(() => _reason = value),
              child: Column(children: [
                for (final reason in reasons)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(reason),
                    value: reason,
                  ),
              ]),
            ),
            TextField(
              controller: _detail,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                  labelText: '사유 (기타는 꼭 적어 주세요)', border: OutlineInputBorder()),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: () => openLink(widget.api, '/report-policy'),
                child: const Text('신고 정책 보기'),
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('취소')),
        FilledButton(
            onPressed: _busy ? null : _send, child: const Text('신고하기')),
      ],
    );
  }
}
