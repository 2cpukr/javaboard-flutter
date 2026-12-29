import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import '../auth/session.dart';
import '../board/board_models.dart';
import 'member_menu.dart';
import 'member_models.dart';
import 'profile_dialog.dart';
import 'site_rules.dart';

/// 글쓴이 이름. 닉네임 아이콘이 있으면 이름 대신 아이콘을, 중고장터([besideIcon])에서는 아이콘과 이름을
/// 함께 보여 줍니다(웹과 같음).
/// 아이콘 그림은 2배 크기로 오므로 높이 20으로 그립니다.
/// 로그인한 사람이 프로필을 볼 수 있는 글쓴이를 누르면 프로필 팝업이 뜹니다.
/// 로그인하지 않은 방문자에게는 누를 것이 없습니다(웹과 같음, 사용자 결정 2026-12-19).
/// 댓글 봇의 이름은 누구나 눌러 동작 원칙을 봅니다.
class MemberName extends StatelessWidget {
  const MemberName(this.author,
      {super.key,
      required this.api,
      required this.signedIn,
      this.style,
      this.session,
      this.board,
      this.about,
      this.roomy = false,
      this.besideIcon = false,
      this.writerMark = false});

  static const iconHeight = 20.0;

  /// 이름과 함께 보이는 아이콘의 너비 한도(웹과 같음). 긴 아이콘이 이름을 밀어내지 않게 합니다.
  static const iconWidthBesideName = 80.0;

  /// 아이콘 옆에 닉네임도 보입니다([BoardItem.namesBesideIcons]).
  final bool besideIcon;

  /// 로그인한 사람에게 누르는 곳을 48 이상으로 둡니다(글자 크기는 그대로, 뒤에 6 띄움).
  final bool roomy;

  /// 이름 바로 뒤 위쪽에 작고 옅은 점: 그 글을 쓴 사람의 댓글(웹과 같음). 자세히 봐야 보이게
  /// 일부러 흐립니다(사용자 결정 2026-12-22).
  final bool writerMark;

  final Author author;
  final ApiClient api;
  final bool signedIn;
  final TextStyle? style;

  /// 주면 누를 때 회원 메뉴(프로필 보기, 쪽지 쓰기, 작성글 보기, 차단)가 뜹니다.
  /// 없으면 프로필 팝업만 뜹니다.
  final Session? session;

  /// 지금 보는 게시판(회원 메뉴의 "작성글 보기"가 이 게시판에서 찾음).
  final BoardItem? board;

  /// 이 글을 보고 쓰는 쪽지의 제목으로 넣을 글 제목(중고장터). 없으면 null.
  final String? about;

  @override
  Widget build(BuildContext context) {
    // 30자 닉네임도 한 줄: 넘치면 …(웹과 같음, 사용자 요청 2026-12-19).
    final text = Text(author.name,
        style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    final Widget shown = author.icon == null
        ? text
        : besideIcon
            ? _iconAndName(text)
            : Tooltip(
                message: author.name,
                child: Semantics(
                  label: author.name,
                  image: true,
                  child: _icon((_, __, ___) => text),
                ),
              );
    final name = !writerMark
        ? shown
        : Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Flexible(child: shown), const _WriterDot()],
          );
    final label = !roomy || !(signedIn || author.bySite)
        ? name
        : ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: 1,
              heightFactor: 1,
              child: Padding(
                  padding: const EdgeInsets.only(right: 6), child: name),
            ),
          );
    if (author.bySite) {
      return InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => showSiteRules(context, author),
        child: Semantics(button: true, hint: '동작 원칙', child: label),
      );
    }
    if (!signedIn || author.key == null) return label;
    final session = this.session;
    if (session != null) {
      return InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () => showMemberMenu(context, session, author,
            board: board, about: about),
        child: Semantics(button: true, hint: '회원 메뉴', child: label),
      );
    }
    if (!author.profile) return label;
    return InkWell(
      borderRadius: BorderRadius.circular(4),
      onTap: () => showProfileDialog(context, api, author),
      child: Semantics(button: true, hint: '프로필 보기', child: label),
    );
  }

  Widget _icon(ImageErrorWidgetBuilder onError) => Image(
        image: ServerPicture(api, author.icon!),
        height: iconHeight,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: onError,
      );

  /// 아이콘과 이름. 이름을 글자로 읽어 주므로 그림은 읽지 않습니다. 못 받은 그림은 자리도 없앱니다.
  Widget _iconAndName(Widget text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: iconWidthBesideName),
              child: _icon((_, __, ___) => const SizedBox.shrink()),
            ),
          ),
          const SizedBox(width: 6),
          Flexible(child: text),
        ],
      );
}

class _WriterDot extends StatelessWidget {
  const _WriterDot();

  @override
  Widget build(BuildContext context) => Semantics(
        label: '글쓴이',
        child: Container(
          width: 4,
          height: 4,
          margin: const EdgeInsets.only(left: 1, top: 2),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.outlineVariant,
            shape: BoxShape.circle,
          ),
        ),
      );
}
