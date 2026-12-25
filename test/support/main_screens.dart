import 'package:flutter/material.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/article_write_screen.dart';
import 'package:javaboard_app/screens/bio_screen.dart';
import 'package:javaboard_app/screens/blocks_screen.dart';
import 'package:javaboard_app/screens/home_shell.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/message_screen.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';
import 'package:javaboard_app/screens/messages_screen.dart';
import 'package:javaboard_app/screens/my_activity_screen.dart';
import 'package:javaboard_app/screens/my_profile_screen.dart';
import 'package:javaboard_app/screens/notifications_screen.dart';
import 'package:javaboard_app/screens/rankings_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';
import 'package:javaboard_app/screens/sign_in_history_screen.dart';

import 'fake_server.dart';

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
      board: const BoardInfo(canWrite: true, secretChoice: true)),
  '로그인': (s) => LoginScreen(session: s),
  '회원가입': (s) => RegisterScreen(session: s),
  '쪽지함': (s) => MessagesScreen(session: s),
  '쪽지 읽기': (s) => MessageScreen(session: s, id: 1),
  '쪽지 쓰기': (s) => MessageWriteScreen(session: s, toKey: 'key1'),
  '쪽지 답장': (s) =>
      MessageWriteScreen(session: s, to: FakeServer.longNickname, replyTo: 1),
  '알림': (s) => NotificationsScreen(session: s),
  '내 정보': (s) => MyProfileScreen(session: s),
  '내 활동': (s) => MyActivityScreen(session: s, initial: 2),
  '자기소개·아이콘': (s) => BioScreen(api: s.api, nickname: FakeServer.longNickname),
  '로그인 기록': (s) => SignInHistoryScreen(api: s.api),
  '차단한 회원': (s) => BlocksScreen(session: s),
  '회원 순위': (s) => RankingsScreen(session: s),
};
