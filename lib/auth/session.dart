import 'package:flutter/foundation.dart';

import '../analytics/screen_analytics.dart';
import '../api/api_client.dart';
import '../board/favorite_boards.dart';
import '../board/hidden_notices.dart';
import '../board/just_edited.dart';
import '../home/shell_bar.dart';
import '../board/read_posts.dart';
import '../notification/push_alerts.dart';
import 'signup_models.dart';

/// 로그인 상태. 닉네임 등 내 정보(/api/v1/me)를 들고 있습니다.
class Session extends ChangeNotifier {
  Session(this.api) {
    api.onSignedOut = _signedOut;
  }

  final ApiClient api;

  /// 이 기기에서 읽은 글(로그인과 상관없이 기기에만 있음).
  final reads = ReadPosts();

  /// 내 게시판(별). 로그인하면 계정의 것, 아니면 이 기기의 것.
  late final favorites = _favorites();

  FavoriteBoards _favorites() {
    final boards = FavoriteBoards(api);
    void follow() {
      // 저장된 로그인을 확인하는 동안에는 기다립니다.
      if (signedIn || !remembered) boards.follow(signedIn: signedIn);
    }

    addListener(follow);
    follow();
    return boards;
  }

  /// 이 기기에서 숨긴 공지(로그인과 상관없이 기기에만 있음).
  late final hiddenNotices = HiddenNotices()..load();

  /// 이 앱에서 고친 글과 댓글을 받아 둔 목록들에 알립니다.
  final edited = JustEdited();

  /// 아래 메뉴의 지금 탭과 안 읽은 수.
  final tabs = ShellTabs();

  /// 푸시 알림. 푸시 없이 만든 앱이면 null.
  PushAlerts? push;

  /// 연 화면을 바깥 통계로 보냅니다. 통계를 넣지 않은 앱이면 null.
  ScreenCounts? screens;

  Map<String, dynamic>? _member;

  Map<String, dynamic>? _appInfo;

  Map<String, dynamic>? get member => _member;

  /// 관리자가 앱의 통계를 켰는지(GET /api/v1/app의 analytics). 앱을 켠 뒤 서버의 답을 받기 전에는 null이고,
  /// 지난번 앱 설정([_recall])의 값은 쓰지 않습니다.
  bool? get analytics => _analytics;
  bool? _analytics;

  /// 비밀번호 칸에 눈 아이콘(보기)을 둘지: 관리자 설정(GET /api/v1/app의 passwordReveal).
  /// 값이 없거나 불러오지 못하면 켜짐.
  bool get passwordReveal => _appInfo?['passwordReveal'] != false;

  /// 켜진 미니 게임이 있는지(GET /api/v1/app의 miniGames). 있으면 게시판 탭에 게임 버튼.
  bool get miniGames => _appInfo?['miniGames'] == true;

  /// 출석체크가 켜졌는지(GET /api/v1/app의 attendance). 켜졌으면 게시판 탭에 출석체크 버튼.
  bool get attendance => _appInfo?['attendance'] == true;

  /// 포인트 선물하기가 켜졌는지(GET /api/v1/app의 pointGift). 켜졌으면 이름 메뉴와
  /// 내 포인트 화면에 선물하기를 둡니다.
  bool get pointGift => _appInfo?['pointGift'] == true;

  /// 회원 차단이 켜졌는지(GET /api/v1/app의 memberBlocks). 꺼졌으면 차단하기를 묻지
  /// 않고 숨깁니다(이미 차단한 회원은 차단 관리에서 풀 수 있음).
  bool get memberBlocks => _appInfo?['memberBlocks'] == true;

  /// 관리자가 사이트를 읽기 전용으로 두었는지와, 적어 둔 까닭(없으면 빈 문자열).
  bool get readOnly => _appInfo?['readOnly'] == true;
  String get readOnlyReason => (_appInfo?['readOnlyReason'] as String?) ?? '';

  /// 이용약관·개인정보처리방침 주소(사이트 기준 경로). 없으면 null.
  String? get termsUrl => _appInfo?['termsUrl'] as String?;
  String? get privacyUrl => _appInfo?['privacyUrl'] as String?;

  /// 글 본문·댓글 최대 글자 수(관리자 설정). 모르면 0(세지 않음).
  int get maxContentLength =>
      (_appInfo?['maxContentLength'] as num?)?.toInt() ?? 0;
  int get maxCommentLength =>
      (_appInfo?['maxCommentLength'] as num?)?.toInt() ?? 0;
  int get maxMessageLength =>
      (_appInfo?['maxMessageLength'] as num?)?.toInt() ?? 0;

  /// 검색어의 낱말 가운데 하나는 이 글자 수 이상이어야 함(관리자 설정, 보통 3).
  int get minSearchWordLength =>
      (_appInfo?['minSearchWordLength'] as num?)?.toInt() ?? 3;

  /// 공유할 글 주소(사이트 주소 + 공유 경로). 서버가 사이트 주소를 주지 않으면 접속한 서버 주소.
  String shareUrl(String boardCode, int articleId) {
    final site = (_appInfo?['siteUrl'] as String?) ?? api.baseUrl;
    final path = (_appInfo?['sharePath'] as String?) ?? '/boards/{code}/{id}';
    return site +
        path.replaceAll('{code}', boardCode).replaceAll('{id}', '$articleId');
  }

  /// 로그인 정보가 바뀌었을 때(닉네임 등) 다시 넣습니다.
  void updateMember(Map<String, dynamic> member) {
    _member = {...?_member, ...member};
    notifyListeners();
  }

  /// "로그인한 기기"에 "Android 앱"처럼 보일 이름. 기종은 보내지 않습니다.
  static String get _device =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'iPhone' : 'Android';

  /// 로그인이나 가입을 보내고, 답의 토큰과 회원을 넣습니다.
  Future<void> _signIn(String path, Map<String, dynamic> body,
      [Map<String, String> headers = const {}]) async {
    final res = await api.post(path, {...body, 'deviceName': _device}, headers)
        as Map<String, dynamic>;
    await api.tokens.save(res['tokens'] as Map<String, dynamic>);
    await api.forgetLogin();
    _member = res['member'] as Map<String, dynamic>;
    notifyListeners();
  }

  /// 탈퇴 등으로 이 기기의 로그인을 지웁니다(서버에는 묻지 않음).
  Future<void> forget() async {
    await api.tokens.clear();
    await api.forgetLogin();
    _signedOut();
  }

  /// 로그인이 끝난 화면으로. 서버에서 끊긴 때(다른 기기에서 비밀번호를 바꿈, 로그인 유지 기간이
  /// 지남 등)에도 앱을 다시 켜지 않고 바로 바뀝니다.
  void _signedOut() {
    if (!remembered) return;
    _member = null;
    _remembered = false;
    notifyListeners();
  }

  /// 아이디·비밀번호 찾기를 쓸 수 있는지(서버에 메일이 설정됨).
  bool get accountRecovery => _appInfo?['accountRecovery'] == true;

  /// 쓸 수 있는 SNS 로그인(로그인 화면 위쪽 버튼).
  List<SocialProvider> get socialProviders =>
      ((_appInfo?['socialProviders'] as List?) ?? const [])
          .map((p) => SocialProvider.from(p as Map<String, dynamic>))
          .toList();

  /// SNS 로그인을 마친 브라우저가 여는 앱 주소.
  String get signInCallback =>
      (_appInfo?['signInCallback'] as String?) ?? 'javaboard://auth';

  /// 앱을 막아야 하는 이유: 점검 중이거나 꼭 업데이트해야 할 때. 없으면 null.
  AppBlock? get block {
    final info = _appInfo;
    if (info == null) return null;
    if (info['maintenance'] == true) {
      return AppBlock(
          maintenance: true,
          message: (info['maintenanceMessage'] as String?) ?? '');
    }
    if (info['updateRequired'] == true) {
      return AppBlock(
          maintenance: false,
          androidStoreUrl: info['androidStoreUrl'] as String?,
          iosStoreUrl: info['iosStoreUrl'] as String?);
    }
    return null;
  }

  /// 새 버전이 있어 업데이트를 권할 때 그 버전과 스토어 주소(안드로이드, iOS). 없으면 null.
  ({String version, String? android, String? ios})? get updateAvailable =>
      _appInfo?['updateAvailable'] == true
          ? (
              version: '${_appInfo?['latestVersion']}',
              android: _appInfo?['androidStoreUrl'] as String?,
              ios: _appInfo?['iosStoreUrl'] as String?
            )
          : null;

  /// SNS 로그인으로 받은 코드를 토큰으로 바꿉니다.
  Future<void> socialExchange(String code, String verifier) => _signIn(
        '/api/v1/auth/social/exchange',
        {'code': code, 'verifier': verifier},
      );

  /// 아직 회원이 아닌 SNS 계정: 가입 화면을 채울 것을 받습니다.
  Future<SocialSignup> socialSignup(String ticket, String verifier) async {
    final proof = {'ticket': ticket, 'verifier': verifier};
    return SocialSignup(
      proof,
      await api.post('/api/v1/auth/social/signup', proof)
          as Map<String, dynamic>,
    );
  }

  /// 회원가입. SNS로 시작했으면 [social]을 함께. 성공하면 바로 로그인 상태가 됩니다.
  /// 사이트가 사람 확인을 켰으면 [humanTicket](확인 화면이 준 티켓) 없이는
  /// [ApiException.humanCheck]로 거절됩니다.
  Future<void> register(Map<String, dynamic> form,
      {SocialSignup? social, String? humanTicket}) {
    final headers = {if (humanTicket != null) 'X-Human-Ticket': humanTicket};
    return social == null
        ? _signIn('/api/v1/auth/register', form, headers)
        : _signIn('/api/v1/auth/social/register', {...social.proof, ...form},
            headers);
  }

  /// SNS를 같은 이메일로 가입한 계정에 연동하고, 그 계정으로 로그인합니다.
  Future<void> socialLink(SocialSignup social, String password) => _signIn(
        '/api/v1/auth/social/link',
        {...social.proof, 'password': password},
      );

  /// 앱 설정(GET /api/v1/app)을 불러옵니다. 실패해도 기본값으로 계속합니다.
  Future<void> loadAppInfo() async {
    try {
      final json = await api.get('/api/v1/app');
      if (json is Map<String, dynamic>) {
        _appInfo = json;
        _analytics = json['analytics'] == true;
        notifyListeners();
        await api.keptSite.keep(_appName, json);
      }
    } catch (_) {
      _failed = true;
    }
  }

  static const _appName = 'app';

  /// 서버의 답을 기다리는 동안 쓸 지난번 앱 설정과, 저장된 로그인이 있는지를 기기에서 읽습니다. 점검·업데이트 안내는
  /// 이미 끝났을 수 있어 이번 답으로만 보입니다.
  Future<void> _recall() async {
    final info = await api.keptSite.read(_appName);
    if (_appInfo == null && info != null) {
      _appInfo = info
        ..remove('maintenance')
        ..remove('updateRequired')
        ..remove('updateAvailable');
    }
    _remembered = await api.tokens.refreshToken() != null;
    _recalled = null;
    notifyListeners();
  }

  /// [_recall]이 끝나는 때. 이미 끝났으면 기다리지 않습니다.
  Future<void> get recalled async => await _recalled;
  Future<void>? _recalled;

  Future<void>? _started;
  bool _restoring = false;
  bool _failed = false;

  /// 앱을 켤 때: 앱 설정과 저장된 로그인을 함께 불러옵니다. 화면은 기다리지 않고
  /// 그리고, 끝난 뒤에 할 일은 [started]를 기다립니다.
  Future<void> start() {
    _failed = false;
    _restoring = true;
    _recalled = _recall()..ignore();
    return _started = Future.wait([loadAppInfo(), restore()]);
  }

  /// [start]가 끝나는 때. 부르지 않았으면 이미 끝난 것으로 봅니다.
  Future<void> get started async => await _started;

  /// 저장된 로그인을 아직 확인하는 중인지(로그인 안내를 미리 보이지 않게).
  bool get restoring => _restoring;

  /// 서버에 닿지 못해 앱 설정이나 로그인을 못 불러왔으면 다시 불러옵니다.
  Future<void> restartIfFailed() => _failed ? start() : started;

  bool get signedIn => _member != null;

  /// 로그인했거나, 저장된 로그인이 있어 확인하는 중(또는 서버에 닿지 못해 확인하지 못함). 서버가 거절하면 false.
  bool get remembered => signedIn || _remembered;
  bool _remembered = false;

  String get nickname => (_member?['nickname'] as String?) ?? '';

  /// 이메일 인증을 마쳐야 글·댓글·쪽지를 쓸 수 있는 회원이면 그 이메일과, 그때까지 인증하지 않으면 가입이
  /// 취소되는 날(취소되지 않으면 null). 아니면 null.
  ({String email, String? cancelDate})? get emailAwaited =>
      switch (_member?['emailVerification']) {
        final Map awaited => (
            email: '${awaited['email']}',
            cancelDate: awaited['cancelDate'] as String?
          ),
        _ => null,
      };

  /// 이메일 인증이 남았는지 다시 봅니다. 인증은 메일을 연 브라우저에서 하므로 앱은 물어봐야 압니다.
  Future<void> renewEmailAwaited() async {
    final member = _member, before = emailAwaited;
    try {
      final now = await api.get('/api/v1/me') as Map<String, dynamic>;
      // 묻는 사이에 로그아웃했거나 다른 회원으로 로그인했으면 버립니다.
      if (!identical(member, _member)) return;
      _member = now;
      if (emailAwaited == before) return;
      // 인증하면 쓸 수 있는 게시판이 달라집니다.
      api.forgetRecent();
      notifyListeners();
    } catch (_) {
      // 다음에 다시 봅니다.
    }
  }

  /// 가입 인증 메일을 다시 보냅니다. 방금 보냈으면 거절되고, 이미 인증했으면 400.
  Future<void> resendVerification() =>
      api.post('/api/v1/me/email-verification');

  /// 앱을 켤 때: 저장된 토큰이 아직 쓸 수 있으면 로그인 상태로.
  Future<void> restore() async {
    try {
      if (await api.tokens.refreshToken() != null) await _loadMember();
    } finally {
      _restoring = false;
      notifyListeners();
    }
  }

  Future<void> _loadMember() async {
    try {
      _member = await api.get('/api/v1/me') as Map<String, dynamic>;
    } on ApiException {
      // 로그인 유지 토큰이 거절되면(401) ApiClient가 토큰을 지웁니다. 서버 오류·점검이면
      // 토큰은 두고 다음에 다시 시도합니다.
      _member = null;
      _failed = await api.tokens.refreshToken() != null;
    } catch (_) {
      // 네트워크 오류: 토큰은 두고 다음에 다시.
      _failed = true;
    }
  }

  Future<void> login(String username, String password) => _signIn(
        '/api/v1/auth/login',
        {'username': username, 'password': password},
      );

  Future<void> logout() async {
    try {
      await api.post('/api/v1/auth/logout');
    } catch (_) {}
    await forget();
  }
}

/// 앱을 쓸 수 없는 상태: 점검 중(안내문)이거나 꼭 업데이트해야 함(스토어 주소).
class AppBlock {
  const AppBlock({
    required this.maintenance,
    this.message = '',
    this.androidStoreUrl,
    this.iosStoreUrl,
  });

  final bool maintenance;
  final String message;
  final String? androidStoreUrl;
  final String? iosStoreUrl;
}
