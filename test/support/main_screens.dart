import 'package:flutter/material.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/article_write_screen.dart';
import 'package:javaboard_app/screens/home_shell.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';
import 'package:javaboard_app/screens/messages_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';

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
  '쪽지 쓰기': (s) => MessageWriteScreen(session: s),
};
