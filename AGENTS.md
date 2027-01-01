# AGENTS.md — javaboard-flutter 작업 규칙

javaboard 회원용 앱의 **코어**(`javaboard_app` 패키지)입니다. 사이트 앱(예: 2cpukr/2cpu-flutter)이 git 의존성으로 가져다 씁니다.

- 모든 사이트 앱에 쓸모 있는 기능·수정만 둡니다. 한 사이트만의 이름·아이콘·색·화면은 사이트 앱 저장소에서 `JavaboardConfig`로 넣고, 필요한 확장 지점이 없으면 `JavaboardConfig`에 더합니다. 공개 API는 `lib/javaboard_app.dart`에 모읍니다.
- 코드는 기능 폴더(`lib/<기능>/`, 이름은 웹 javaboard와 맞춤)에 화면과 부품을 함께 둡니다. `lib/widgets/`에는 두 기능 이상이 쓰는 부품만 둡니다(README "폴더").
- **앱은 회원 기능만** 둡니다. 관리자 화면·관리 버튼은 넣지 않고 관리는 웹 관리자 화면에서 합니다.
- 서버는 javaboard의 회원용 JSON API(`/api/v1/**`)만 씁니다(웹뷰 아님). 서버 API를 바꿔야 하면 javaboard에서 따로 합니다.
- 화면 모양(색, 크기, 배치)을 바꿀 때는 먼저 시안(캡처)을 보여 주고 승인을 받습니다. 웹과 같은 규칙(필수 칸 표시 등)을 따릅니다.
- 운영에 필요한 최소한의 정보만 수집합니다. 출시 빌드는 https 서버 주소만 씁니다.
- 앱을 새로 낼 때마다 `dart run javaboard_app:bump_version`으로 버전을 올립니다(README "새 버전 내기"). 버전을 코드에 적지 않습니다.
- `pubspec.lock`은 커밋합니다. 아이콘은 `dart run icons_launcher:create`.
- 확인: `flutter analyze --no-fatal-infos`, `flutter test`. 테스트는 분류 폴더(`test/feature`·`performance`·`screen`·`security`·`data`) 중 하나에 두고, 작업하면 걸리는 분류마다 개선할 점이 있는지 봅니다(README "테스트"). PR의 검사가 모두 통과해야 머지합니다. 기능이 바뀌면 `docs/FEATURES.md`의 그 줄을 고치고, 새 기능이면 README "지금 되는 것"에도 짧게 더합니다.
