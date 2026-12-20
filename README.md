# javaboard-flutter

[javaboard](https://github.com/2cpukr/javaboard) 게시판의 모바일 앱(Flutter)입니다.

## 처음 실행하기

이 저장소에는 앱 코드(`lib/`)만 있습니다. 안드로이드/iOS 폴더는 처음 한 번 만들어 주세요.

```bash
flutter create --org com.javaboard --project-name javaboard_app .
flutter pub get
dart run flutter_launcher_icons   # 앱 아이콘({ java board }) 적용
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`API_BASE_URL`을 빼면 안드로이드 에뮬레이터 기준 PC의 `localhost:8080`을 씁니다(개발 빌드만).
출시 빌드(`flutter build ... --release`)는 `API_BASE_URL`에 https 주소를 꼭 넣어야 하며, http나 빈 주소면 앱이 안내 화면만 보여 줍니다.

패키지 버전은 `pubspec.lock`으로 고정하고, Dependabot이 매주 확인합니다(`.github/dependabot.yml`).

## 정해진 것

- 서버 통신: javaboard 서버의 **회원용 JSON API**(`/api/v1/**`)를 씁니다(웹뷰 아님).
- **앱은 회원 기능만** 둡니다. 관리자 화면·관리 버튼(공지 지정, 남의 글·댓글 삭제, 신고 처리, 회원·설정 관리 등)은 넣지 않고 관리는 웹에서 합니다(작은 화면이 어지러워지지 않게). 서버의 게시판 관리 API는 그대로 두고, 앱에 꼭 필요한 관리 동작이 생기면 그것만 기존 화면에 작게 더합니다. 글·댓글 삭제 메뉴는 만들어 둔 브랜치 `claude/project-thread-5ecdht-delete-menu`가 있습니다.
- 글쓰기 화면: "간단히(텍스트) / 편집기(Tiptap)" 전환. 서버는 바꾸지 않고, RICH 게시판에 본문 글자만 보내면 서버가 문단으로 바꿔 저장합니다. 서식 있는 글을 텍스트로 바꿀 때는 앱에서 경고합니다.

## 지금 되는 것

- 아이디 로그인(토큰은 기기의 안전한 저장소에 보관, 자동 갱신)
- 게시판 목록, 글 목록(스크롤하면 더 불러오기), 글 보기, 댓글(스크롤하면 더 불러오기)
- 추천·비추천: 게시판이 쓸 때 본문 아래 아이콘과 수만 보이는 버튼. 답이 올 때까지 잠가 연타해도 한 번만 보냄, 비로그인·내 글은 수만
- 닉네임 아이콘: 있으면 글·댓글에 닉네임 대신 보임(높이 20). 내 정보에서 올리기·바꾸기·지우기
- 프로필: 닉네임을 누르면 프로필 팝업, 글 아래 공개 프로필(빈 프로필은 숨김), 내 정보에서 편집·공개 설정
- 내 정보: 최근 로그인 기록 10개, "전체 보기"(최근 90일, 스크롤하면 더 불러오기)
- 관리자가 아이콘·프로필 기능을 끄면(서버 404) 해당 칸을 숨김
- 회원가입: 웹 가입과 같은 칸·약관(`GET /api/v1/auth/register`로 약관 목록, 전체 동의, 만 14세 이상, 약관 "보기"는 웹 약관 화면), 마케팅에 동의하면 받을 방법 고르기
- 내 정보 > 선택 동의: 마케팅 수신 등 선택 동의와 받을 방법 바꾸기
- 미니 게임: 첫 화면 게임 버튼, 게임 목록, 달팽이 경주

아직 없는 것: 글쓰기, SNS 로그인·가입. 편집기로 쓴 글은 서식 없이 글자만 보입니다.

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

`JavaboardConfig`로 바꿀 수 있는 것: 앱 이름(`appName`), 테마(`theme`), 서버 주소(`apiBaseUrl`, 기본은 빌드 때 넣은 `API_BASE_URL`), 첫 화면 앱 바 메뉴(`menus`, 누르면 사이트 화면). 사이트 화면은 `session.api`로 같은 서버 API를 씁니다. 바꿀 곳이 더 필요하면 코어를 고치지 말고 이 설정에 확장 지점을 더합니다. 공개된 것은 `lib/javaboard_app.dart`에 모아 둡니다.

## 테스트

```bash
flutter test
```

## 폴더

- `lib/main.dart` 기본 앱 시작(`runJavaboard()`)
- `lib/app.dart` 앱 띄우기, 서버 주소 검사
- `lib/config.dart` 사이트 앱이 넣는 설정(`JavaboardConfig`, `JavaboardMenu`), 서버 주소
- `lib/javaboard_app.dart` 사이트 앱이 가져다 쓰는 공개 목록
- `lib/api/` 서버 통신, 토큰 보관, JSON 모델
- `lib/auth/` 로그인 상태
- `lib/screens/` 화면
- `lib/widgets/` 닉네임(아이콘), 프로필 팝업, 아이콘 편집 등
- `assets/icon/` 앱 아이콘 원본(1024px). 배경색 `#111827`, 초록 `#6DB33F`
