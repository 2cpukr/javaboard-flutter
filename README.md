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
- 글쓰기 화면: "간단히(텍스트) / 편집기(Tiptap)" 전환. 서버는 바꾸지 않고, RICH 게시판에 본문 글자만 보내면 서버가 문단으로 바꿔 저장합니다. 서식 있는 글을 텍스트로 바꿀 때는 앱에서 경고합니다.

## 지금 되는 것

- 아이디 로그인(토큰은 기기의 안전한 저장소에 보관, 자동 갱신)
- 게시판 목록, 글 목록(스크롤하면 더 불러오기), 글 보기, 댓글(스크롤하면 더 불러오기)
- 닉네임 아이콘: 있으면 글·댓글에 닉네임 대신 보임(높이 20). 내 정보에서 올리기·바꾸기·지우기
- 프로필: 닉네임을 누르면 프로필 팝업, 글 아래 공개 프로필(빈 프로필은 숨김), 내 정보에서 편집·공개 설정
- 내 정보: 최근 로그인 기록 10개, "전체 보기"(최근 90일, 스크롤하면 더 불러오기)
- 관리자가 아이콘·프로필 기능을 끄면(서버 404) 해당 칸을 숨김

편집기 글은 지금은 글자만 보입니다. 글쓰기, SNS 로그인, 회원가입 등은 다음 단계입니다.

## 테스트

```bash
flutter test
```

## 폴더

- `lib/main.dart` 앱 시작, 서버 주소
- `lib/api/` 서버 통신, 토큰 보관, JSON 모델
- `lib/auth/` 로그인 상태
- `lib/screens/` 화면
- `lib/widgets/` 닉네임(아이콘), 프로필 팝업, 아이콘 편집 등
- `assets/icon/` 앱 아이콘 원본(1024px). 배경색 `#111827`, 초록 `#6DB33F`
