/// 서버가 준 시각("2026-12-25 14:23:39")을 분까지만 씁니다. 화면에는 초를 보이지 않습니다.
String noSeconds(Object? time) => '${time ?? ''}'
    .replaceFirstMapped(RegExp(r'(\d\d:\d\d):\d\d'), (m) => m[1]!);

/// 서버가 준 시각("2026-12-25 14:23:39")에서 날짜만 씁니다("2026-12-25").
String dayOnly(Object? time) => '${time ?? ''}'.split(' ').first;

/// 1,000처럼 세 자리마다 쉼표.
String commas(num value) => value
    .toInt()
    .toString()
    .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
