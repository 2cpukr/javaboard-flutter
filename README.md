# javaboard-flutter

[javaboard](https://github.com/2cpukr/javaboard) 게시판의 모바일 앱(Flutter)입니다.

## 처음 실행하기 (윈도 11, 안드로이드)

처음 한 번 1~3단계로 개발 도구를 깔고, 4단계부터 앱을 띄웁니다. 아이폰(iOS) 앱은 Mac이 있어야 만들 수 있습니다.
명령은 PowerShell(시작 메뉴에서 "PowerShell")에 붙여 넣습니다. 자세한 설명은 Flutter 공식 문서([Flutter 설치](https://docs.flutter.dev/install/manual), [안드로이드 준비](https://docs.flutter.dev/platform-integration/android/install-android/install-android-from-windows))에 있습니다.

### 1단계: Git과 Flutter 깔기
1. [Git for Windows](https://git-scm.com/downloads/win)를 받아 기본 설정 그대로 설치합니다.
2. [Flutter SDK 목록](https://docs.flutter.dev/install/archive)의 Windows 탭에서 Stable 맨 위 zip(`flutter_windows_<버전>-stable.zip`)을 받습니다.
3. `C:\Users\<내 이름>\develop` 폴더를 만들고 그 안에 풉니다(공백·한글이 있는 경로와 `C:\Program Files`는 피함).
   ```powershell
   mkdir $env:USERPROFILE\develop
   Expand-Archive -Path "$env:USERPROFILE\Downloads\flutter_windows_<버전>-stable.zip" -DestinationPath "$env:USERPROFILE\develop"
   ```
   풀고 나서 `develop\flutter\bin\flutter.bat`이 없으면 백신이 막은 것이니 그 폴더를 예외로 두고 다시 풉니다.
4. PATH에 더하기: `Windows`+`Pause`(또는 설정 > 시스템 > 정보) > **고급 시스템 설정** > **환경 변수** > 위쪽 **사용자 변수**의 **Path** 편집 > **새로 만들기**에 `%USERPROFILE%\develop\flutter\bin` 입력 > **위로 이동**으로 맨 위에 > **확인** 세 번.
5. PowerShell을 모두 닫고 새로 열어 `flutter --version`이 버전을 보여 주면 됩니다.

### 2단계: Android Studio로 안드로이드 SDK 깔기
1. [Android Studio](https://developer.android.com/studio)를 받아 설치하고, 처음 켤 때 나오는 설정 마법사를 기본값(Standard)으로 끝냅니다.
2. 첫 화면 **More Actions** > **SDK Manager**에서
   - **SDK Platforms** 탭: 맨 위의 최신 Android(API) 하나를 체크.
   - **SDK Tools** 탭: Android SDK Build-Tools, Android SDK Command-line Tools, Android Emulator, Android SDK Platform-Tools를 체크.
   - **Apply** > **OK**, 다 받으면 **Finish**.
3. 라이선스 동의: PowerShell에서 아래를 실행하고 물을 때마다 `y`를 누릅니다. 끝에 `All SDK package licenses accepted.`가 나오면 됩니다.
   ```powershell
   flutter doctor --android-licenses
   ```
4. 시험할 휴대폰 고르기(둘 중 하나)
   - 에뮬레이터: 첫 화면 **More Actions** > **Virtual Device Manager** > **+** > Phone에서 기기 하나 > 시스템 이미지 받기(다운로드 아이콘) > **Finish**, 목록의 ▶로 켭니다.
   - 내 안드로이드 폰: 설정 > 휴대전화 정보 > 소프트웨어 정보 > **빌드번호를 7번** 눌러 개발자 옵션을 켜고, 개발자 옵션에서 **USB 디버깅**을 켠 뒤 USB로 PC에 연결하고 폰에 뜨는 허용을 누릅니다.

### 3단계: 확인
```powershell
flutter doctor
flutter devices
```
`flutter doctor`에서 **Flutter**와 **Android toolchain**이 초록 체크(✓)면 됩니다(Visual Studio·Chrome 경고는 무시해도 됨). `flutter devices`에 에뮬레이터나 폰이 `android`로 보이면 준비 끝입니다.

### 4단계: 앱 띄우기
이 저장소를 받아 그 폴더에서 실행합니다. 안드로이드/iOS 폴더는 처음 한 번만 만듭니다.

```powershell
git clone https://github.com/2cpukr/javaboard-flutter.git
cd javaboard-flutter
flutter create --org com.javaboard --project-name javaboard_app .
flutter pub get
dart run icons_launcher:create   # 앱 아이콘({ java board }) 적용
dart run javaboard_app:start_screen   # 켜는 동안의 화면을 앱 바탕색으로(어두운 모드의 안드로이드에서 검정으로 번쩍이지 않게)
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

- 에뮬레이터에서 `10.0.2.2`는 이 PC입니다. PC에서 javaboard 서버(8080)를 띄워 두면 됩니다.
- 진짜 폰은 서버 주소를 PC나 시험 서버의 IP로 바꿉니다. 예: `--dart-define=API_BASE_URL=http://192.168.0.10:8080`(같은 와이파이, 개발 빌드만 http 가능).
- 안드로이드 웹뷰는 http 주소를 막습니다. http 서버에서 웹편집기까지 열려면 만든 `android/app/src/debug/AndroidManifest.xml`의 `</manifest>` 바로 위에 `<application android:usesCleartextTraffic="true"/>`를 넣습니다(개발 빌드에만 걸리고, https를 쓰는 출시 빌드에는 필요 없음).

SNS 로그인을 쓰려면 브라우저가 앱으로 돌아올 주소(`javaboard://auth`, 서버 설정 `app.sign_in_callback`)를 만든 폴더에 등록합니다. 안드로이드는 `android/app/src/main/AndroidManifest.xml`의 `MainActivity`에 `javaboard` 스킴과 `auth` 호스트의 `intent-filter`(VIEW, DEFAULT·BROWSABLE)를, iOS는 `ios/Runner/Info.plist`의 `CFBundleURLTypes`에 `javaboard` 스킴을 더합니다. iOS `Info.plist`에는 사진 찍기에 쓰는 `NSCameraUsageDescription`과 앨범에서 고르기에 쓰는 `NSPhotoLibraryUsageDescription`(앱이 권한을 묻지는 않지만 앱스토어 심사에 필요)도 넣습니다.

`API_BASE_URL`을 빼면 안드로이드 에뮬레이터 기준 PC의 `localhost:8080`을 씁니다(개발 빌드만).
출시 빌드(`flutter build ... --release`)는 `API_BASE_URL`에 https 주소를 꼭 넣어야 하며, http나 빈 주소면 앱이 안내 화면만 보여 줍니다.

패키지 버전은 `pubspec.lock`으로 고정하고, Dependabot이 매주 확인합니다(`.github/dependabot.yml`).

## 정해진 것

- 서버 통신: javaboard 서버의 **회원용 JSON API**(`/api/v1/**`)를 씁니다(웹뷰 아님).
- **앱은 회원 기능만** 둡니다. 관리자 화면·관리 버튼(공지 지정, 남의 글·댓글 삭제, 신고 처리, 회원·설정 관리 등)은 넣지 않고 관리는 웹에서 합니다(작은 화면이 어지러워지지 않게). 서버의 게시판 관리 API는 그대로 두고, 앱에 꼭 필요한 관리 동작이 생기면 그것만 기존 화면에 작게 더합니다.
- 글쓰기 화면: 웹편집기 게시판에서는 편집기로 시작하고 오른쪽 위 메뉴의 "간단히 쓰기"로 바꿀 수 있습니다. 편집기는 웹과 같은 것(서버의 `/app/editor`)을 앱 안 웹뷰로 열고, 그 위에 앱의 제목 칸을, 아래에 사진 찍기, 파일, 비밀글, 글자 수를 한 줄로 둡니다(`lib/editor/editor_pane.dart`, `write_foot.dart`). 사진은 앱이 토큰으로 올리고 받아 넘깁니다(토큰은 웹뷰에 넣지 않음). 간단히 쓰면 본문 글자만 보내고 서버가 문단으로 바꿔 저장합니다. 서식 있는 글을 텍스트로 바꿀 때는 앱에서 경고합니다.

## 지금 되는 것

- 아이디 로그인(토큰은 기기의 안전한 저장소에 보관, 자동 갱신(끝난 토큰은 요청을 보내기 전에 먼저 새로 받음); 서버에서 로그인이 끊기면 화면도 바로 로그아웃으로 바뀜)
- 읽은 글: 목록(홈, 글 목록, 갤러리)에서 제목이 연하고(웹보다 연함), 읽은 뒤 댓글이 늘었으면 댓글 수 뒤에 같은 모양의 "+3". 다시 열면 지난번 뒤에 달린 남의 댓글에 "N"(당겨서 새로 고치면 없어짐). 기록(글 번호, 댓글 수, 본 마지막 댓글 번호)은 기기의 앱 폴더 파일에만 있고 서버로 보내지 않으며 개수 한도가 없음. 새 댓글이 있으면 "댓글 6" 옆의 "새 댓글 2"를 눌러 첫 새 댓글로 감(`lib/board/read_posts.dart`)
- 게시판 목록, 글 목록(스크롤하면 더 불러오기), 글 보기, 댓글(스크롤하면 더 불러오기, 올해 쓴 때는 연도를 뺌)
- 글쓰기·답글·수정·삭제: 사진(앨범에서 여러 장 고르거나 찍기)과 파일을 붙임, 비밀글은 게시판이 고를 수 있게 했을 때. 댓글이 달리면 수정을 막는 게시판이면 "수정"을 누를 때 까닭을 알리고, 글 메뉴의 "비밀글로"로 비밀만 바꿈(서버 javaboard 0.6.82부터). 웹편집기 게시판이면 한 화면에 제목 칸과 웹과 같은 편집기가 바로 열려 서식과 본문 속 사진, 유튜브·틱톡 동영상을 넣고(틱톡 앱에서 공유한 짧은 주소는 서버가 영상을 찾음)(고칠 때 서식 유지, 글자만 쓰려면 메뉴의 "간단히 쓰기"), 일반 텍스트 게시판이면 글자로 씀. 아래 줄에 붙인 파일 수와 한도, 본문 글자 수와 한도가 보임(편집기의 글자 수와 파일 한도는 서버 javaboard 0.6.73부터). 쓰던 글이 있는데 뒤로 가면 버릴지 한 번만 묻고, 아무것도 안 썼으면 바로 돌아감. 게시판의 글쓰기 양식은 새 글에 미리 채움. 게시판 안내문은 맨 위에 보임(길면 그 안에서 내려 봄, 서버 javaboard 0.5.40부터). 편집기로 본문을 쓰는 동안에는 안내문과 제목 밖의 칸을 접어 본문 자리를 넓힘. 설명 글(비밀글, 다시 올리기 안내)은 늘 보이게 두지 않고 흐린 물음표를 누르면 작은 상자로 뜸(`NoteButton`).
- 로그인하지 않은 방문자: 볼 수 있는 글은 그대로 읽고, 회원만 볼 수 있는 글·글 목록·댓글과 댓글 쓰기 자리에는 로그인 안내. 로그인하면 보던 그 자리에서 이어지고, 로그인이 바뀌면 홈과 게시판 탭도 다시 받음
- 글 보기: 맨 위에 게시판 이름(누르면 그 게시판의 글 목록), 글자만 쓴 글과 댓글의 주소는 누르면 열리고(웹과 같은 규칙, `linkParts`) 본문과 댓글은 길게 눌러 복사. 웹 편집기로 쓴 글의 서식·사진·링크(글자색, 정렬, 줄 간격, 띄어 쓴 칸, 표, 할 일 목록, 누르면 재생하는 유튜브·틱톡까지 웹과 같은 모양), 게시판 안내문, 첨부 사진(게시판 설정대로 본문 위나 아래)과 첨부 파일(로그인 토큰으로 받아 회원 전용 게시판에서도 됨, 저장할 곳을 고름). 사진은 로그인 토큰으로 받아 회원 전용 게시판에서도 보임(토큰은 우리 서버에만 보냄). 사진은 한 화면 거리 안으로 가까이 왔을 때 받고(휙 넘기는 동안은 받지 않음), 받은 사진은 메모리에만 잠깐 두어 스크롤해도 다시 받지 않고, 로그인이 바뀌면 버림. 크기를 아는 사진은 받기 전부터 그 모양대로 자리를 비워 두어 아래 글이 밀리지 않고, 원래 크기보다 키우지 않음
- 댓글: 그 글을 쓴 사람의 댓글은 이름 뒤에 흐린 점(웹과 같음), 댓글 봇의 이름을 누르면 동작 원칙(방문자도, 봇 댓글은 신고 없음), 쓰기·답글·수정·삭제, 비밀 댓글(게시판이 고를 수 있게 했을 때, 켜면 빈 칸에 누가 보는지 보임. 글쓴이와 답글 받는 사람도 보는 게시판이면 비밀 댓글의 답글은 비밀글로 시작, 서버 javaboard 0.6.78부터), 글자 수 한도. 보낸 댓글은 뒤쪽 쪽에 실려도 그 자리를 찾아 보임(남은 쪽은 여섯 쪽씩 함께 받음). 쓰던 댓글은 답글을 눌러도 남고, 뒤로 가면 버릴지 먼저 물음. 글쓴이가 댓글을 닫게 한 게시판이면 내 글의 글 메뉴에 "댓글 닫기"·"댓글 열기"가 있고, 닫힌 글은 댓글 끝에 누가 닫았는지 보이며 댓글·답글·댓글 수정이 없음(서버 javaboard 0.6.83부터)
- 짧은 알림은 모두 웹과 같은 상자 하나로(밝은 남색 회색에 흰 글자, 글자만큼만 넓게, `lib/widgets/toast.dart`의 `toast`·`toastOn`): 새 알림도 이것만 씀
- 쓰기 제한(도배 방지, 새 회원)에 걸려 있으면 쓰기 전에 알림: 글쓰기·답글은 누를 때 까닭과 언제부터인지 알리고 열지 않음, 댓글과 한줄은 칸 대신 보이다가 시간이 되면 저절로 열림, 쪽지는 쓰는 칸 대신 까닭을 보임(`lib/board/write_wait.dart`)
- 댓글 사진·동영상 링크(게시판이 켰을 때, 아이콘 버튼): 사진 1장 또는 유튜브(쇼츠)·틱톡(틱톡 앱에서 공유한 짧은 주소도)·인스타그램 릴스 링크 1개. 동영상은 누르면 댓글 안에서 그 사이트의 플레이어로 재생(`webview_flutter`, 누르기 전에는 불러오지 않음)하고 원래 주소 링크도 둠
- SNS 로그인과 가입(서버에서 켠 것만, 로그인과 회원가입 맨 위에 상표 아이콘 한 줄): 바깥 브라우저에서는 SNS의 동의만 하고 바로 앱 주소로 돌아옴. 회원이면 그대로 로그인하고, 처음이면 SNS가 알려 준 닉네임·이메일이 채워진 앱 화면에서 약관에 동의하고 가입. 같은 이메일로 가입한 계정이 있으면 그 비밀번호로 연동하고 로그인(서버 javaboard 0.4.47부터). 앱 주소로 들어온 것은 이 앱이 방금 연 브라우저의 것만 받음
- 아이디·비밀번호 찾기(서버에 메일이 설정됐을 때)
- 알림: 아래 메뉴의 종(안 읽은 수), 목록(전체·안 읽음, 남긴 말이 먼저 보이는 두 줄), 누르면 그 댓글 자리를 열고 잠깐 옅은 바탕으로 알려 줌(포인트 알림은 포인트 화면), 모두 읽음·지우기. 하나를 지운 뒤 0.5초 동안 누른 것은 넘겨, 두 번 눌러도 올라온 다음 알림은 지워지지 않음
- 점검 중이면 안내문만, 최소 버전보다 낮으면 업데이트 안내만 보임. 최신 버전보다 낮으면 홈 탭의 맨 위에서 "새 버전이 나왔어요" 배너가 내려오며 화면을 밀어 내리고, 닫으면 다음 새 버전까지 보이지 않음(닫은 버전은 기기에만 저장, `lib/home/new_version_bar.dart`). 앱은 설치된 자기 버전과 플랫폼(안드로이드·iOS)을 서버에 알리고, 최소·최신 버전은 관리자 환경설정 "앱"에서 플랫폼마다 따로 정함
- 앱 켜기: 지난번 첫 화면의 글을 먼저 보이고(기기의 캐시 폴더에 하나만 두며, 로그아웃하거나 로그인이 바뀌거나 끊기면 지움), 새 글이 오면 그 자리에서 바꿈. 지난번 것이 없으면 첫 화면의 틀과 글 자리의 회색 줄부터 그리고, 답이 오는 대로 채움. 앱 설정이나 배너의 답이 늦어도 글은 기다리지 않음(길어도 1초). 서버에 닿지 못하거나 20초 안에 답이 없으면 알리고 "다시 시도"를 보임
- 인터넷이 끊겼을 때: 받지 못한 화면마다 같은 모양으로 이유(우리말)와 "다시 시도"를 보임(`lib/widgets/open_failure.dart`). 없는 글이나 볼 수 없는 글에는 이유만
- 서버와 주고받는 양 줄이기: 연결을 55초 동안 열어 두고 다시 씀(서버와 nginx는 60초보다 짧게 끊지 않아야 함). 배너와 닉네임 아이콘 그림은 기기의 캐시 폴더에 100MB까지 두어 앱을 다시 켜도 받지 않음. 배너 목록과 게시판 설정은 5분 동안 다시 묻지 않아, 관리자가 바꾼 것이 그만큼 늦게 보일 수 있음. 안 읽은 알림과 쪽지 수는 한 번에 물음(서버 javaboard 0.6.38부터)
- 화면 뼈대: 아래 메뉴 5개(홈·게시판·알림·쪽지·마이페이지, 아이콘과 이름, 알림·쪽지는 안 읽은 수). 글 목록에도 그대로 있어 바로 다른 탭으로 가고, 글 보기는 댓글 칸이 그 자리에 있음(`lib/home/shell_bar.dart`). 화면 이름은 대표 색의 굵은 글자이고, 할 일(글쓰기, 쪽지 쓰기, 모두 읽음)은 모두 제목 줄 오른쪽 끝에. 한 번 연 탭만 서버에 묻습니다. 탭을 다시 열거나 앱으로 돌아오면 보던 자리 그대로 새것을 받습니다(알림·쪽지는 바로, 홈과 게시판의 글은 받은 지 10분이 지났을 때). 안드로이드의 뒤로 가기는 홈 탭으로 먼저 가고(탭 안에서 쪽지를 고르는 중이면 고르기부터 끝냄), 홈에서 앱을 나갑니다
- 홈: 탭 인기·최근·내 게시판(글 목록 위의 ☆을 누른 게시판의 새 글, 기기에 저장). 최근은 내리는 만큼 이어 받음(서버 javaboard 0.4.45부터)
- 게시판 탭: 맨 위에 바로가기(출석체크·미니 게임 등 서버에서 켜진 것, 스크랩, 회원순위는 방문자에게도 보이고 누르면 로그인), 아래에 그룹마다 게시판 이름을 두 칸으로
- 목록의 한 줄은 어디서나 같은 모양(제목, 흐린 아랫줄, 오른쪽 끝의 댓글 수)이고 줄 사이에 선이 없음. 글 한 줄(홈, 글 목록, 내 활동): 제목은 두 줄까지 낱말째 줄을 바꾸고, 아래 줄에 게시판·글쓴이 등. 제목이 짧으면 줄도 그만큼만 차지하고, 줄 사이에 선은 없음(모바일 웹과 같음)
- 게시판 탭: 그룹별로 게시판마다 한 줄(이름, 가장 새 글의 시각과 제목)
- 배너·팝업 공지: 웹 관리자에서 만든 이미지 배너(첫 화면 위, 게시판 위, 댓글 아래)와 팝업(첫 화면에서 차례로, "오늘 하루 보지 않기"는 기기에 기억). 그림이 오기 전에는 그 크기만큼 자리를 비워 아래 글이 움직이지 않음(서버 javaboard 0.6.36부터). 배너는 당겨서 새로 고치거나, 받은 지 5분이 지나 앱으로 돌아오면 새로 받음. 노출·클릭은 웹과 같은 통계에 위치마다 셈(하루 한 번인지는 서버가 확인)
- 통합 검색: 모든 게시판에서 찾기, 게시판별 결과 수, 정확도·최신 순서, 인기 검색어. 검색어에는 3글자(서버가 두 글자 검색을 켰으면 2글자) 이상인 낱말이 하나만 있으면 되고 더 짧은 낱말도 함께 찾음(글쓴이로 찾을 때는 길이 제한 없음, 웹과 같음). 통합 검색과 게시판 검색은 끝까지 내리면 이어서 찾고, 사이트가 정한 최대 수(기본 2,500개)에서 멈추면 웹과 같은 안내를 보임
- 출석체크: 달력, 덕담·가위바위보로 출석, 출석 방법, 이번 주 순위, 날짜별 출석 목록, 내 덕담 삭제. 가위바위보는 나와 사이트가 낸 손을 나란히 보임
- 신고(마이페이지): 내가 신고한 글·댓글·쪽지와 처리 상태
- 게시판 스킨: 질문답변(건 포인트는 목록에서 "10P", 글 제목 끝에서 "채택 되면 10P 2027-12-28까지"(서버 javaboard 0.6.76부터 마지막 날도), 답변 채택, 채택된 답변은 질문 아래에도 보임, 포인트 칸의 단위와 설명은 서버 javaboard 0.6.34부터), 장터(거래 상태 바꾸기, 끝난 글 판매중으로 되돌리기, 판매중만 보기, 다시 올리기(누가 할 수 있는지는 웹 관리자가 정함, 판매 중인 글은 새 글이 올라가면 닫힘), 판매자가 완료한 거래 수, 글 제목으로 시작하는 쪽지), 구인(마감일·근무지 같은 칸, 마감), 한줄 게시판(목록 아래 칸으로 바로 쓰기, 내 글 수정·삭제). 갤러리(글 목록이 사진 카드, 폭에 따라 2~4칸). 목록에는 채택·거래 상태·마감을 아래 줄 끝의 작은 회색 표시로
- 큰 사진 줄이기(`lib/photo/photo_fit.dart`, 웹과 같은 규칙): 본문 사진은 서버 한도, 댓글 사진은 1MB, 붙이는 사진은 5MB가 넘으면 줄여 올림. 폰의 HEIC 사진은 JPEG로 바꿈. 움직이는 사진과 "파일"로 붙인 사진은 그대로
- 고른 사진과 파일은 폰이 앱의 임시 폴더에 사본을 만들어 주므로 읽은 뒤에 지움(쌓이지 않게, `lib/photo/photo_pick.dart`)
- 사진 돌리기: 고른 첨부 사진(JPEG·PNG, 작은 그림이 보임)과 편집기 본문의 사진을 90도씩(`lib/photo/photo_turn.dart`, 화질 그대로). 본문 사진의 버튼은 서버(javaboard 0.3.52 이상)의 편집기 화면이 보임
- 글 속 사진은 글쓴이가 편집기에서 정한 크기(글 폭의 비율)와 자리(왼쪽·가운데·오른쪽)로 웹과 같게 보임. 사진 설명은 사진 아래에, 나란히 놓은 사진 두세 장은 한 줄에 같은 높이로
- 글 속 코드: 구석의 아이콘으로 한 번에 복사하고, 웹처럼 언어를 짐작해 색을 입힘. 색은 화면 뒤에서 찾고, 1초 안에 못 찾으면 색 없이 보임(`lib/board/code_block.dart`·`code_colors.dart`, `val_highlight`)
- 글 속 사진을 누르면 화면 가득(이미 받은 사진이라 다시 받지 않음, 두 손가락으로 키움)
- 파일을 올리는 동안 사진·파일 버튼 아래에 진행 표시(몇 %, 보낸 크기 / 전체 크기)
- 쪽지함: 받은·보낸·보관함, 줄은 다른 목록처럼 제목이 위, 이름과 시각이 아래. 안 읽은 쪽지는 굵은 제목과 "N", 보낸 쪽지는 상대가 아직 안 읽은 것만 "안 읽음"(읽은 시각은 쪽지 안에), 보관 기간 안내는 목록 끝에. 제목·내용·닉네임으로 검색(닉네임은 빠짐없이 써야 찾음), 여러 통 골라 보관·보관 해제·삭제(끝나도 보던 자리 그대로), 뒤로 가기는 고르기와 찾기부터 닫음
- 쪽지 읽기: 붙은 사진은 내용 아래에 보이고 누르면 화면 가득. 아래에 삭제·보관·답장 버튼, ⋮에 신고와 차단(할 수 있을 때만). 사이트가 보낸 소식은 웹에서 보기·수신거부
- 쪽지 쓰기: 받는 사람은 칸 안에 이름표로 들어감. 적은 닉네임은 다음 칸으로 갈 때 확인하고, 최근 주고받은 회원에서도 고름(이름을 눌러 왔으면 그 회원이 들어 있음). 답장은 받는 사람이 정해져 있고 이전 내용을 가져올 수 있음. 사진을 앨범에서 고르거나 찍어 붙임(사이트가 정한 수까지, 큰 사진은 줄여서). 내용 아래는 사진 아이콘·취소·보내기 한 줄, 고른 사진, 작은 안내 글 순서(웹과 같음). 쓰던 쪽지가 있는데 뒤로 가면 버릴지 먼저 물음
- 회원 차단: 닉네임 메뉴나 쪽지에서 차단(사이트의 차단 규칙을 채울 때만 보이고, 차단 포인트가 있으면 먼저 물음), 마이페이지의 "차단"에서 켜진 규칙 보기와 풀기(차단을 꺼도 풀 수 있음)
- 글 안에서(한줄 게시판은 목록에서) 닉네임을 누르면 회원 메뉴(프로필 보기, 쪽지 쓰기, 포인트 선물하기, 이 게시판의 작성글 보기, 차단)
- 글·댓글 신고(신고를 쓰는 게시판, 신고 창에서 신고 정책 보기), 스크랩(남의 글만, 웹과 같음), 투표하기(투표는 웹처럼 본문 위에), 투표는 글을 쓸 때만 넣기(맨 아래 줄의 투표 아이콘, 제목 아래 한 줄에서 고치고 뺌)와 고치기(투표한 회원이 없고 사이트가 정한 시간 안, 그 뒤에는 마감 일시만)·마감·삭제(서버 javaboard 0.6.95부터), 나눔 신청·신청 취소(당첨될 때와 안 될 때 빠지는 포인트를 웹과 같은 말로 알림), 나눔·사다리 만들기와 취소, 사다리 타기 결과(내려가는 길 보기)
- 글 목록: 분류를 쓰는 게시판은 위의 단추(전체와 분류마다)로 골라 보고 제목 앞에 분류 이름, 공지는 "공지 제목" 한 줄, 검색을 열면 제목 줄에 "사진 글만"(게시판이 켜면, 본문·첨부에 사진이 있는 글만, 분류·검색과 함께)과 "공지 숨기기"(공지가 있을 때, 숨긴 공지의 글 번호는 이 기기에만 기억하고 서버로 보내지 않으며 새 공지는 다시 보임), 게시판 안 검색(제목+내용, 제목, 내용, 댓글, 글쓴이), 전체·그룹 공지, 비밀글 자물쇠. 조회와 추천은 글을 열면 보임
- 글 보기: 글쓴이 서명, 글 주소 복사("URL", 비밀글 제외), 첨부 사진의 원본 보기(화면 가득, 두 손가락으로 키움)
- 상담 문의 게시판: 회원은 "문의"(제목, 이름, 연락처, 내용, 개인정보 동의)로 보내고 목록에서 답변 대기·완료와 답변을 봄. 로그인하지 않았으면 로그인이나 웹의 비회원 문의 폼(사람 확인이 있음)을 안내
- 마이페이지: 계정 정보(닉네임·이메일·비밀번호 바꾸기, 인증 메일 다시 보내기, 서명, SNS 연동·해제, 탈퇴), SNS 가입 때 만들어진 아이디 한 번 바꾸기. 중요한 일은 비밀번호로, 비밀번호가 없는 SNS 가입 계정은 연동한 SNS나 이메일 코드로 본인 확인, 내 글·댓글·스크랩(내 댓글은 누르면 그 자리로, 스크랩은 돋보기로 제목 찾기, 지우기 전에 한 번 물음), 포인트 내역과 포인트 정책, 포인트 선물하기(수수료·쪽지 비용까지 빠질 포인트를 미리 보여 줌), 회원순위(포인트·게시글·댓글 탭, 1위는 크게, 내 줄은 옅은 바탕)
- 추천·비추천: 게시판이 쓸 때 본문 아래 아이콘과 수만 보이는 버튼. 답이 올 때까지 잠가 연타해도 한 번만 보냄, 비로그인·내 글은 수만. 답을 못 받고 다시 눌러도 취소되지 않음(서버 javaboard 0.3.07-beta부터)
- 답을 못 받고 다시 보내도 한 번만: 글·답글·한 줄·댓글·쪽지·포인트 선물·달팽이 경주는 같은 내용을 다시 보내면 서버가 처음 것으로 답함(`lib/api/request_key.dart`)
- PC와 함께 써도 앱에 남은 옛 값으로 되돌리지 않음: 글·댓글·한 줄은 "수정"을 누를 때 지금 것을 다시 받아 열고(받지 못하면 열지 않고 알림), 계정 정보·자기소개는 고치지 않은 칸을 지금 값으로 저장하고(`lib/member/stored_text.dart`), 선택 동의는 바꾼 항목만 저장하고, 투표는 그사이 바뀌었으면 저장하지 않고 알림(선택 동의와 투표는 서버 javaboard 0.5.34부터). 앱으로 돌아오면 이 화면들과 푸시 알림 스위치에 지금 값이 보이고, 고치던 칸은 그대로 둠
- 내 활동의 내 글: 중고장터 글의 거래 상태(판매중·보류·완료·미판매·다시 올림), 게시판과 상태로 거르기, 다시 올리기
- 앱에서 고친 글의 제목과 댓글은 받아 둔 목록(게시판, 홈, 내 활동, 검색)에서도 보던 자리 그대로 바로 바뀜. 방금 연 글의 댓글 수도 목록에 바로 보이고, 새 글을 올리거나 지우면 홈으로 돌아올 때 새로 받음(`lib/board/just_edited.dart`)
- 닉네임 아이콘: 있으면 글·댓글에 닉네임 대신 보임(높이 20). 중고장터의 목록·글·댓글에서는 다른 회원인 척하지 못하게 아이콘과 닉네임을 함께 보임. 관리자가 아이콘을 막은 회원에게는 올리기 버튼 대신 안내가 보임. 마이페이지 > 자기소개·아이콘에서 앨범의 사진을 골라 올리기·바꾸기·지우기(큰 사진은 줄여 보냄)
- 프로필: 닉네임을 누르면 프로필 팝업, 글 아래 공개 프로필(빈 프로필은 숨김), 마이페이지 > 자기소개·아이콘에서 편집·공개 설정
- 마이페이지: 한 화면 메뉴, 오른쪽 위 로그아웃, 맨 아래 이용약관·개인정보처리방침
- 마이페이지 > 로그인 기록: 지금 로그인한 기기(하나씩 또는 이 기기만 남기고 모두 로그아웃), 최근 90일 기록(스크롤하면 더 불러오기)
- 마이페이지 > AI(사이트가 열었을 때만): 내 AI를 연결하는 세 단계(주소 복사, Claude·ChatGPT의 추가 화면 열기, 허락), 연결한 AI 끊기, 내 글을 AI에게 보이지 않기
- 관리자가 아이콘·프로필 기능을 끄면(서버 404) 해당 칸을 숨기고, 둘 다 끄면 메뉴도 숨김
- 입력 폼: 필수 칸은 이름 옆 빨간 `*`, 폼 아래(회원가입은 칸 위)에 "* 표시는 필수 입력" 안내 한 줄(웹과 같은 규칙). 글쓰기만 상자 없이 칸을 선으로 나누고 이름은 빈 칸 안의 흐린 글자(`lib/editor/article_write_screen.dart`)
- 회원가입: 칸 밑에 규칙이 있고, 칸을 떠나거나 "가입하기"를 누르면 앱이 서버가 준 규칙(`GET /api/v1/auth/register`)으로 먼저 보아 틀린 자리에 이유를 보이고 보내지 않음. 비밀번호는 글자가 보이는 한 칸(눈 단추로 가림, 사이트가 눈 단추를 껐으면 확인 칸까지 두 칸), 아이디는 영문 자판, 키보드의 "다음"은 다음 칸으로. 웹 가입과 같은 약관(전체 동의, 만 14세 이상, 약관 "보기"는 웹 약관 화면), 마케팅에 동의하면 받을 방법 고르기. 사이트가 가입에 사람 확인(Turnstile)을 켰으면 "가입하기" 뒤에 확인 창이 아래에서 올라오고, 확인되면 바로 가입됨(`lib/auth/human_check.dart`, 서버 javaboard 0.6.37부터)
- 이메일 인증을 켠 사이트: 인증할 때까지 마이페이지 맨 위(취소되는 날짜)와 댓글 칸 자리에 안내와 "인증 메일 다시 보내기". 메일의 링크로 인증하고 앱으로 돌아오면 바로 댓글을 쓸 수 있음
- 마이페이지 > 선택 동의: 마케팅 수신 등 선택 동의와 받을 방법 바꾸기
- 미니 게임: 게시판 탭의 게임 버튼, 게임 목록, 달팽이 경주(등수마다 받는 배수는 소수도 됨, 서버 javaboard 0.5.82부터; 포인트는 최저·1.5배·2배 버튼(0.6.89부터)이나 직접 입력)

- 푸시 알림: 아래 "푸시 알림 켜기"대로 만든 앱에서만. 로그인하면 폰에 권한을 묻고 등록하고, 누르면 그 글이나 쪽지를 엶. 앱을 보고 있을 때 온 것은 화면 아래에 잠깐 알림. 마이페이지의 "알림 설정"에서 켜고 끄고, 알려 줄 종류(글과 댓글, 쪽지, 참여한 일, 사이트 소식, 게시판을 관리하면 게시판 관리)를 고름(회원의 모든 기기와 웹에 같음, 종류는 서버 javaboard 0.6.41부터). 로그아웃하면 이 폰의 토큰을 버림
- 구글 애널리틱스(사이트 앱이 넣었을 때만, 기본 앱에는 구글 패키지가 없음): 첫 화면, 글 목록, 글 보기만 보내고 비밀글·내 문의·마이페이지·쪽지·알림·검색은 보내지 않음. 서버의 답(`analytics.app_enabled`)이 오기 전에는 아무것도 보내지 않고, 꺼져 있으면 모아 둔 것도 버림(`lib/analytics/screen_analytics.dart`, 서버 javaboard 0.6.42부터)

## 푸시 알림 켜기

푸시는 구글 Firebase를 거쳐 갑니다. 아래 값을 넣지 않고 만든 앱은 푸시 없이 그대로 동작합니다.

1. [Firebase 콘솔](https://console.firebase.google.com/)에서 프로젝트를 만듭니다(구글 애널리틱스는 끕니다. 사이트 앱이 아래 "구글 애널리틱스"를 쓸 때만 켭니다).
2. 프로젝트에 Android 앱을 더합니다. 패키지 이름은 만든 안드로이드 폴더의 `android/app/build.gradle.kts`에 있는 `applicationId`입니다. `google-services.json`을 받습니다.
3. 아이폰 앱도 낼 때는 iOS 앱을 더해 `GoogleService-Info.plist`를 받고, 애플 개발자 계정에서 만든 APNs 키(`.p8`)를 Firebase 프로젝트 설정 > 클라우드 메시징에 올립니다. Xcode에서는 Runner에 Push Notifications를 더하고 최소 버전을 iOS 15로 합니다.
4. 이 폴더에 `push.json`(git 제외)을 만들고 받은 파일의 값을 옮깁니다. 안드로이드만 내면 `IOS` 칸은 빼도 됩니다.

   ```json
   {
     "FIREBASE_PROJECT_ID": "project_info의 project_id",
     "FIREBASE_SENDER_ID": "project_info의 project_number",
     "FIREBASE_ANDROID_APP_ID": "client_info의 mobilesdk_app_id",
     "FIREBASE_ANDROID_API_KEY": "api_key의 current_key",
     "FIREBASE_IOS_APP_ID": "plist의 GOOGLE_APP_ID",
     "FIREBASE_IOS_API_KEY": "plist의 API_KEY",
     "FIREBASE_IOS_BUNDLE_ID": "plist의 BUNDLE_ID"
   }
   ```

5. 앱을 만들 때 넣습니다: `flutter run --dart-define-from-file=push.json`, `flutter build apk --release --dart-define-from-file=push.json ...`
6. 서버에는 Firebase 프로젝트 설정 > 서비스 계정 > **새 비공개 키 만들기**로 받은 파일을 두고 `JAVABOARD_FCM_CREDENTIALS_FILE`에 그 경로를 적습니다(javaboard INSTALL 4.2). 이 파일은 비밀이므로 앱이나 git에 넣지 않습니다.

## 사이트 앱 만들기 (코어와 사이트 앱 나누기)

이 저장소는 혼자 빌드하면 기본 javaboard 앱이 되고, 동시에 사이트 앱이 가져다 쓰는 **코어 패키지**(`javaboard_app`)입니다. 웹의 javaboard(코어)와 2cpu-custom(사이트 저장소)처럼 나눕니다.

- 기본 앱: 이 저장소를 그대로 빌드합니다.
- 사이트 앱: 예시는 [2cpu-flutter](https://github.com/2cpukr/2cpu-flutter)입니다. 자기 앱을 만들려면 그 저장소를 fork해서 이름·아이콘·패키지 ID·서버 주소·화면을 바꿉니다. 이 코어 저장소는 고치지 않고 업데이트만 받습니다(`flutter pub upgrade javaboard_app`).

사이트 앱은 코어를 git 의존성으로 가져오고, `main()`에서 설정을 넣어 앱을 띄웁니다.

```yaml
dependencies:
  javaboard_app:
    git:
      url: https://github.com/2cpukr/javaboard-flutter
      ref: main
```

```dart
import 'package:javaboard_app/javaboard_app.dart';

Future<void> main() => runJavaboard(JavaboardConfig(
      appName: '내 사이트',
      theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
      menus: [
        JavaboardMenu(
          label: '사이트 메뉴',
          icon: Icons.star,
          builder: (context, session) => const MySiteScreen(),
        ),
      ],
    ));
```

`JavaboardConfig`로 바꿀 수 있는 것: 앱 이름(`appName`), 테마(`theme`), 서버 주소(`apiBaseUrl`, 기본은 빌드 때 넣은 `API_BASE_URL`), 첫 화면 앱 바 메뉴(`menus`, 누르면 사이트 화면), 푸시 알림 값(`push`, 기본은 빌드 때 넣은 값), 연 화면을 보낼 곳(`analytics`, 기본 없음).

구글 애널리틱스를 쓰려면 사이트 앱이 `firebase_analytics`를 더하고 `ScreenAnalytics`를 만들어 `analytics`에 넣습니다. 코어에는 구글 패키지를 넣지 않습니다(쓰지 않는 앱까지 광고 ID 권한이 붙으므로). 무엇을 언제 보낼지는 코어가 정하고 사이트 앱은 전하기만 합니다. Firebase는 푸시와 함께 쓰므로 `startFirebase`로 켭니다. 예시: 2cpu-flutter의 `lib/google_analytics.dart`와 `tool/google_analytics.dart`.

 켜는 동안의 화면 색은 사이트 앱 `pubspec.yaml`의 `start_screen_color`에 적습니다(테마의 바탕색과 같게, 없으면 흰색). 사이트 화면은 `session.api`로 같은 서버 API를 씁니다. 바꿀 곳이 더 필요하면 코어를 고치지 말고 이 설정에 확장 지점을 더합니다. 공개된 것은 `lib/javaboard_app.dart`에 모아 둡니다.

## 출시 준비하기 (안드로이드 서명)

폰은 같은 키로 서명한 앱만 새 버전으로 받아들입니다. 새로 만든 안드로이드 폴더는 출시 빌드까지 **그 PC의 시험용 키**(비밀번호가 누구나 아는 값)로 서명하고 Play 스토어는 그런 앱을 받지 않으므로, 처음 내기 전에 내 키를 한 번 만들어 둡니다(자세히: [Flutter 안드로이드 출시](https://docs.flutter.dev/deployment/android)).

1. 키 만들기(PowerShell, 저장소 밖에). `keytool`이 없다고 나오면 `flutter doctor -v`의 "Java binary at" 폴더에 있는 것을 씁니다. 비밀번호를 정하고, 이름 같은 물음은 Enter로 넘기다 끝에 `y`를 씁니다.
   ```powershell
   keytool -genkey -v -keystore $env:USERPROFILE\upload-keystore.jks -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. `android/key.properties` 만들기(경로의 `\`는 `\\`로 두 번):
   ```properties
   storePassword=<정한 비밀번호>
   keyPassword=<정한 비밀번호>
   keyAlias=upload
   storeFile=C:\\Users\\<내 이름>\\upload-keystore.jks
   ```
3. `android/app/build.gradle.kts` 고치기. 맨 위에 `import java.util.Properties`를 넣고, `android {` 바로 위와 그 안을 이렇게 합니다. `buildTypes`의 `release`에 있던 `signingConfigs.getByName("debug")` 줄은 지웁니다.
   ```kotlin
   val signing = Properties()
   rootProject.file("key.properties").takeIf { it.exists() }?.inputStream()?.use { signing.load(it) }

   android {
       signingConfigs {
           create("release") {
               storeFile = signing.getProperty("storeFile")?.let { file(it) }
               storePassword = signing.getProperty("storePassword")
               keyAlias = signing.getProperty("keyAlias")
               keyPassword = signing.getProperty("keyPassword")
           }
       }
       buildTypes {
           release {
               signingConfig = signingConfigs.getByName("release")
           }
       }
   }
   ```
4. 스토어에 올릴 파일을 만들고, 내 키로 서명됐는지 봅니다. `Owner`에 `Android Debug`가 나오면 아직 시험용 키입니다.
   ```powershell
   flutter build appbundle --release --dart-define=API_BASE_URL=https://내사이트
   keytool -printcert -jarfile build\app\outputs\bundle\release\app-release.aab
   ```

- 키 파일과 `key.properties`는 **git에 올리지 않고**(`.gitignore`에 있음) 비밀번호와 함께 다른 곳에도 보관합니다. 다른 사람이 가지면 내 앱인 척 새 버전을 만들 수 있습니다.
- Play 스토어에는 **Play 앱 서명**(새 앱은 기본)을 그대로 씁니다. 사용자가 받는 앱의 키는 구글이 보관하고 위의 키는 올릴 때만 쓰므로, 잃어버려도 Play Console에서 새 키로 바꿔 달라고 할 수 있습니다. APK를 직접 나눠 주면 이 키가 곧 앱의 키라, 잃어버리면 새 버전을 낼 수 없습니다.
- 앱을 낸 뒤 웹 관리자 환경설정 "앱"의 **안드로이드 앱 패키지 이름**(`app.android_package`, 최고 관리자)에 `applicationId`를 적습니다. SNS 로그인을 마친 브라우저가 같은 주소를 등록한 다른 앱이 아니라 우리 앱만 엽니다(서버 javaboard 0.6.37부터).

## 새 버전 내기

앱을 낼 때마다 버전을 올립니다. 버전은 그 앱 저장소의 `pubspec.yaml`에만 적고, 앱은 설치된 버전을 읽어 서버에 보냅니다(사이트 앱은 코어가 아니라 자기 버전을 보냄).

```bash
dart run javaboard_app:bump_version          # 0.1.1+2 → 0.1.2+3 (1.0.0처럼 적으면 그 버전으로)
git commit -am "앱 0.1.2"
```

그다음 출시 빌드를 만들어(서명은 위 "출시 준비하기") 스토어에 올립니다. `+` 뒤 빌드 번호도 함께 올라갑니다(스토어는 같은 번호를 받지 않음).

안드로이드와 iOS는 따로 내도 됩니다. 버전 번호는 함께 쓰고, 한쪽만 낸 버전은 다른 쪽에서 건너뜁니다. 옛 앱을 막으려면 새 앱이 **그 스토어에 나온 뒤** 웹 관리자 환경설정 "앱"에서 그 플랫폼의 최소 버전을 올립니다. 먼저 올리면 업데이트할 앱이 없는데 막힙니다.

## 테스트

테스트는 분류마다 폴더가 따로 있고(웹 javaboard와 같은 이름), PR과 main마다 GitHub이 분류별로 돌립니다(`.github/workflows/tests.yml`). 문서(`*.md`)만 바꾼 PR은 돌지 않습니다. 새 테스트는 꼭 이 폴더 중 하나에 둡니다.

| 분류 | 폴더 | 보는 것 |
| --- | --- | --- |
| 기능 | `test/feature` | 버튼과 화면이 할 일을 하는지, 서버에 맞게 보내는지 |
| 성능 | `test/performance` | 서버에 묻는 횟수, 긴 목록에서 한 번에 그리는 줄 수 |
| 화면 | `test/screen` | 작은 폰·큰 글자에서 넘치지 않는지, 접근성(버튼 이름·크기, 글자 대비) |
| 보안 | `test/security` | 토큰을 보내는 곳, 위험한 링크·스크립트, https |
| 데이터 | `test/data` | 서버 JSON 읽기, 토큰 갱신, 기기에 저장하는 것 |
| 가상 폰 | `integration_test` | 가상 안드로이드 폰에서 진짜 서버에 가입·로그인·글·댓글 쓰기 |

서버에 저장된 값을 고치는 화면을 만들거나 바꾸면 "그사이 PC에서 바꾼 것을 앱에 남은 옛 값으로 되돌리지 않는지"를 `test/feature/changed_elsewhere_test.dart`에서 봅니다. 새로 저장하는 곳은 그 파일의 목록에 되돌리지 않는 까닭과 함께 적어야 테스트가 통과합니다. 리뷰할 때 볼 여섯 물음은 javaboard `docs/TEST_SCENARIOS.md` "저장하는 화면이면"에 있습니다.

```bash
flutter analyze --no-fatal-infos
flutter test                     # 분류 모두
flutter test test/screen         # 한 분류만
```

가상 폰 테스트를 내 컴퓨터에서 돌리려면 안드로이드 폴더를 만들고(위 4단계) 에뮬레이터를 켠 뒤 시험 서버를 띄웁니다(리눅스·맥·WSL, 도커, Java 25, `jq` 필요. 8080과 55432 포트를 씀).

```bash
tool/test_server.sh /tmp/javaboard-test   # 최신 javaboard와 시험 게시판
flutter test integration_test
```

알림, 카메라, SNS 로그인, 아이폰은 자동으로 보지 않으므로 실제 폰에서 확인합니다.

## 폴더

- `lib/main.dart` 기본 앱 시작(`runJavaboard()`)
- `lib/app.dart` 앱 띄우기, 서버 주소 검사
- `lib/config.dart` 사이트 앱이 넣는 설정(`JavaboardConfig`, `JavaboardMenu`), 서버 주소
- `lib/javaboard_app.dart` 사이트 앱이 가져다 쓰는 공개 목록
- `lib/api/` 서버 통신, 토큰과 기기에 저장하는 값
- `lib/widgets/` 여러 기능이 함께 쓰는 화면 부품(목록, 폼, 묻는 창, 보내기와 오류 문구, 알림 상자, 물음표 설명 등)

나머지는 기능마다 한 폴더이고, 그 기능의 화면과 부품, 서버 JSON 모델(`*_models.dart`)을 함께 둡니다. 이름은 웹 javaboard의 기능 폴더와 맞춥니다.

| 폴더 | 기능 |
| --- | --- |
| `lib/home/` | 아래 메뉴와 탭(`home_shell.dart`), 홈, 배너·팝업, 점검·업데이트 안내 |
| `lib/auth/` | 로그인 상태(`session.dart`), 로그인·가입·SNS·아이디 찾기, 본인 확인, 이메일 인증 |
| `lib/member/` | 마이페이지, 계정, 프로필·닉네임 아이콘, 회원 메뉴, 차단, 선택 동의, 내 활동, AI 연결 |
| `lib/board/` | 게시판 목록, 글 목록·글 보기, 본문, 댓글, 추천, 스킨, 문의, 검색, 읽은 글 |
| `lib/editor/` | 글쓰기, 웹편집기 |
| `lib/photo/` | 사진 고르기·줄이기·돌리기, 올리기 진행 표시, 토큰으로 받는 사진 |
| `lib/poll/`, `lib/giveaway/` | 투표, 나눔·사다리 |
| `lib/message/` | 쪽지 |
| `lib/notification/` | 알림, 푸시 알림(Firebase) |
| `lib/analytics/` | 연 화면을 사이트 앱의 애널리틱스로 |
| `lib/point/` | 포인트 내역·선물, 회원순위 |
| `lib/attendance/`, `lib/minigame/`, `lib/report/` | 출석체크, 미니 게임, 신고 |

- `assets/icon/` 앱 아이콘 원본(1024px). 배경색 `#111827`, 초록 `#6DB33F`
