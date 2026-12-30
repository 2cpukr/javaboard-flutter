import 'package:flutter/material.dart';
import 'package:javaboard_app/auth/login_screen.dart';
import 'package:javaboard_app/auth/register_screen.dart';
import 'package:javaboard_app/auth/social_link_screen.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/my_boards_screen.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/bio_screen.dart';
import 'package:javaboard_app/member/blocks_screen.dart';
import 'package:javaboard_app/member/my_activity_screen.dart';
import 'package:javaboard_app/member/my_profile_screen.dart';
import 'package:javaboard_app/member/sign_in_history_screen.dart';
import 'package:javaboard_app/message/message_screen.dart';
import 'package:javaboard_app/message/message_write_screen.dart';
import 'package:javaboard_app/message/messages_screen.dart';
import 'package:javaboard_app/minigame/vote_screen.dart';
import 'package:javaboard_app/notification/notifications_screen.dart';
import 'package:javaboard_app/point/rankings_screen.dart';

import 'fake_server.dart';

SocialSignup _social(Map<String, Object?>? account) => SocialSignup(const {
      'ticket': 't',
      'verifier': 'v'
    }, {
      'provider': '카카오',
      'nickname': FakeServer.longNickname,
      'email': 'me@a.com',
      'account': account,
    });

/// 자주 쓰는 화면들.
final mainScreens = <String, Widget Function(Session)>{
  '홈': (s) => HomeShell(session: s),
  '게시판 탭': (s) => HomeShell(session: s, initialTab: 1),
  '글 목록': (s) =>
      ArticleListScreen(session: s, board: const BoardItem('free', '자유게시판')),
  '글 보기': (s) => ArticleScreen(session: s, boardCode: 'free', articleId: 7),
  '글쓰기': (s) => ArticleWriteScreen(
      session: s,
      boardCode: 'free',
      board: const BoardInfo(
          canWrite: true,
          secretChoice: true,
          notice: PostNotice([
            TextPart('거래 전에 꼭 읽어 주세요. ', null),
            TextPart('https://a.kr', 'https://a.kr')
          ]))),
  '로그인': (s) => LoginScreen(session: s),
  '회원가입': (s) => RegisterScreen(session: s),
  'SNS로 회원가입': (s) => RegisterScreen(session: s, social: _social(null)),
  '계정 연동': (s) => SocialLinkScreen(
      session: s,
      social: _social({'username': 'ab${'*' * 48}', 'refusal': null})),
  '연동할 수 없는 계정': (s) => SocialLinkScreen(
      session: s,
      social: _social({
        'username': null,
        'refusal': '이 계정은 비밀번호가 없습니다. 연동된 SNS로 로그인한 뒤 마이페이지에서 연동하세요.'
      })),
  '쪽지함': (s) => MessagesScreen(session: s),
  '쪽지 읽기': (s) => MessageScreen(session: s, id: 1),
  '쪽지 쓰기': (s) => MessageWriteScreen(session: s, toKey: 'key1'),
  '쪽지 답장': (s) =>
      MessageWriteScreen(session: s, to: FakeServer.longNickname, replyTo: 1),
  '알림': (s) => NotificationsScreen(session: s),
  '마이페이지': (s) => MyProfileScreen(session: s),
  '이메일 인증이 남은 마이페이지': (s) => MyProfileScreen(
      session: s
        ..updateMember({
          'emailVerification': {
            'email': '${'long' * 12}@example.com',
            'cancelDate': '2027-01-24'
          }
        })),
  '내 게시판': (s) => MyBoardsScreen(session: s),
  '내 활동': (s) => MyActivityScreen(session: s, initial: 2),
  '자기소개·아이콘': (s) => BioScreen(api: s.api, nickname: FakeServer.longNickname),
  '로그인 기록': (s) => SignInHistoryScreen(api: s.api),
  '차단한 회원': (s) => BlocksScreen(session: s),
  'A vs B': (s) => VoteScreen(session: s),
  '회원순위': (s) => RankingsScreen(session: s),
};
