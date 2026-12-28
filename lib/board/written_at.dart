/// 글과 댓글의 쓴 때(서버가 준 "2026-12-28 18:30"). 올해 것은 연도를 뺍니다(휴대폰 웹과 같음).
String withoutThisYear(String writtenAt, {DateTime? now}) {
  final year = '${(now ?? DateTime.now()).year}-';
  return writtenAt.startsWith(year)
      ? writtenAt.substring(year.length)
      : writtenAt;
}
