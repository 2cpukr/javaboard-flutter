import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'giveaway_member.dart';
import 'numbered_seat.dart';

/// 선착순의 번호 자리: 신청한 순서대로 닉네임이 바로 들어갑니다(웹 `fragments/giveaway`와 같음). 한 줄에 다섯,
/// 스무 자리까지 보이고 나머지는 눌러서 봅니다.
class FirstComePlaces extends StatefulWidget {
  const FirstComePlaces(
      {super.key,
      required this.count,
      required this.places,
      required this.api,
      this.namesOnly = false});

  static const _perLine = 5, _shown = 20;

  final int count;

  final ApiClient api;

  /// 아이콘 없이 닉네임만(닉네임도 함께 보여야 하는 게시판은 자리가 좁아서).
  final bool namesOnly;

  /// 신청한 회원(`name`, `icon`, `mine`), 신청한 순서대로.
  final List<Map<String, dynamic>> places;

  @override
  State<FirstComePlaces> createState() => _FirstComePlacesState();
}

class _FirstComePlacesState extends State<FirstComePlaces> {
  bool _all = false;

  Widget _seat(int index) {
    if (index >= widget.count) return const SizedBox.shrink();
    final place = widget.places.elementAtOrNull(index);
    return NumberedSeat(index,
        name: place == null ? null : '${place['name']}',
        icon: place?['icon'] == null || widget.namesOnly
            ? null
            : GiveawayMember(place!, api: widget.api),
        mine: place?['mine'] == true);
  }

  @override
  Widget build(BuildContext context) {
    const perLine = FirstComePlaces._perLine, first = FirstComePlaces._shown;
    final colors = Theme.of(context).colorScheme;
    final folded = !_all && widget.count > first;
    final shown = folded ? first : widget.count;
    final more = widget.places.length - first;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(children: [
        for (var row = 0; row < shown; row += perLine)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 8),
            child: Row(children: [
              for (var i = row; i < row + perLine; i++)
                Expanded(
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: _seat(i))),
            ]),
          ),
        if (folded)
          TextButton(
              onPressed: () => setState(() => _all = true),
              child: Text(
                  '나머지 ${widget.count - first}자리 보기 (신청 ${more > 0 ? more : 0}명)')),
      ]),
    );
  }
}
