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

화면마다의 정확한 동작은 [docs/FEATURES.md](docs/FEATURES.md)에 있습니다.

- 로그인과 가입: 아이디, SNS(서버에서 켠 것), 아이디·비밀번호 찾기, 이메일 인증
- 홈(인기·최근·내 게시판 탭), 게시판 목록, 통합 검색과 게시판 검색, 읽은 글과 새 댓글 표시
- 글 보기와 쓰기: 웹과 같은 편집기, 사진·파일 붙이기, 비밀글, 투표와 추첨, 추천·비추천, 스크랩, 신고
- 댓글과 답글, 댓글 사진과 동영상 링크
- 게시판 스킨: 갤러리, 질문답변, 상담 문의, 중고장터, 구인, 한줄
- 쪽지, 알림, 푸시 알림(아래 "푸시 알림 켜기"), 회원 차단
- 마이페이지: 내 정보, 내 글·댓글·스크랩, 포인트와 선물하기, 회원순위, 로그인 기록, AI 연결
- 출석체크, 미니 게임(달팽이 경주, A vs B)
- 웹 관리자가 만든 배너와 팝업, 점검과 새 버전 안내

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

사이트 앱이 이 검사를 불러 쓸 때 `skip_emulator_when_core_only: true`를 주면, `pubspec.lock`의 코어만 바뀐 PR에서는 가상 폰을 건너뜁니다(코어 PR에서 이미 봄). 머지한 뒤 main에서는 늘 돌립니다.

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
| `lib/poll/`, `lib/giveaway/` | 투표, 추첨 |
| `lib/message/` | 쪽지 |
| `lib/notification/` | 알림, 푸시 알림(Firebase) |
| `lib/analytics/` | 연 화면을 사이트 앱의 애널리틱스로 |
| `lib/point/` | 포인트 내역·선물, 회원순위 |
| `lib/attendance/`, `lib/minigame/`, `lib/report/` | 출석체크, 미니 게임, 신고 |

- `assets/icon/` 앱 아이콘 원본(1024px). 배경색 `#111827`, 초록 `#6DB33F`
