import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/faint_color.dart';
import '../widgets/note_button.dart';

/// 중고장터 판매자의 판매 기록. 평소에는 i 아이콘만 두고, 누르면 그때 불러와 숫자를 보입니다(웹과 같음).
class SellerCounts extends StatefulWidget {
  const SellerCounts({super.key, required this.api, required this.articlePath});

  final ApiClient api;
  final String articlePath;

  @override
  State<SellerCounts> createState() => _SellerCountsState();
}

class _SellerCountsState extends State<SellerCounts> {
  static const _note =
      '이 게시판에 올린 판매 글 수입니다. 다시 올린 글은 한 번만 셉니다. 판매자가 직접 표시한 것이라 거래를 보증하지 않습니다.';

  Map<String, dynamic>? _counts;
  String? _error;

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final counts = await widget.api.get('${widget.articlePath}/seller-counts')
          as Map<String, dynamic>;
      if (mounted) setState(() => _counts = counts);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => PressBox(
        icon: Icons.info_outline,
        tooltip: '판매자의 판매 기록',
        onOpen: _load,
        atEnd: true,
        child: _error != null
            ? Text(_error!)
            : _counts == null
                ? const Text('불러오는 중')
                : _box(context, _counts!),
      );

  Widget _box(BuildContext context, Map<String, dynamic> counts) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Wrap(spacing: 12, children: [
              for (final (label, key) in const [
                ('판매', 'posted'),
                ('완료', 'sold'),
                ('보류', 'held'),
                ('미판매', 'unsold'),
              ])
                Text.rich(TextSpan(text: '$label ', children: [
                  TextSpan(
                      text: '${counts[key]}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ])),
            ]),
            Text(_note,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: faintTextColor(context))),
          ]);
}
