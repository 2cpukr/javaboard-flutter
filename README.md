# javaboard-flutter

[javaboard](https://github.com/2cpu-kr/javaboard) 게시판의 모바일 앱(Flutter)입니다.

## 처음 실행하기

이 저장소에는 앱 코드(`lib/`)만 있습니다. 안드로이드/iOS 폴더는 처음 한 번 만들어 주세요.

```bash
flutter create --org com.javaboard --project-name javaboard_app .
flutter pub get
dart run flutter_launcher_icons   # 앱 아이콘({ java board }) 적용
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

`API_BASE_URL`을 빼면 안드로이드 에뮬레이터 기준 PC의 `localhost:8080`을 씁니다.

## 정해진 것

- 서버 통신: javaboard 서버에 **회원용 JSON API**를 새로 만들어 씁니다(웹뷰 아님). 지금 서버의 JSON API는 `/api/admin/**` 관리자용뿐입니다.
- 글쓰기 화면: "간단히(텍스트) / 편집기(Tiptap)" 전환. 서버는 바꾸지 않고, RICH 게시판에 본문 글자만 보내면 서버가 문단으로 바꿔 저장합니다. 서식 있는 글을 텍스트로 바꿀 때는 앱에서 경고합니다.

## 폴더

- `lib/main.dart` 앱 시작, 서버 주소
- `lib/api/` 서버 통신
- `lib/screens/` 화면
- `assets/icon/` 앱 아이콘 원본(1024px). 배경색 `#111827`, 초록 `#6DB33F`
