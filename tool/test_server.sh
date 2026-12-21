#!/usr/bin/env bash
# 가상 폰 테스트가 쓸 javaboard 서버를 켭니다: 최신 릴리스 jar를 체험판(H2, 이 컴퓨터만)으로 켜고,
# 관리자 화면 API로 게시판 하나(app_test)를 만듭니다. 시험할 때만 쓰고 버리는 서버입니다.
#   tool/test_server.sh <빈 폴더>
# Java 25가 필요합니다(JAVA_HOME_25_X64가 있으면 그것을, 없으면 PATH의 java). 켜진 서버는 계속 돕니다.
set -euo pipefail

mkdir -p "$1"
cd "$1"
java=${JAVA_HOME_25_X64:+$JAVA_HOME_25_X64/bin/}java
site=http://localhost:8080
admin=e2eadmin
# 이 서버에서만 쓰는 임의의 비밀번호.
password="Aa1-$(od -An -tx1 -N12 /dev/urandom | tr -d ' \n')"

if [ ! -f javaboard.jar ]; then
  releases=https://github.com/2cpukr/javaboard/releases/latest/download
  curl -fsSL --retry 3 -O "$releases/javaboard.jar"
  curl -fsSL --retry 3 -O "$releases/javaboard.jar.sha256"
  sha256sum -c javaboard.jar.sha256
fi

# 체험판은 처음 켤 때 첫 관리자의 아이디와 비밀번호(두 번)를 묻습니다.
printf '%s\n' "$admin" "$password" "$password" > answers
nohup "$java" -jar javaboard.jar < answers > server.log 2>&1 &
# 관리자를 만든 뒤에 나오는 주소 줄까지 기다립니다.
for _ in $(seq 120); do
  grep -q "$site/admin/login" server.log && break
  sleep 1
done
rm answers
grep -q "$site/admin/login" server.log || { cat server.log; exit 1; }

# 관리자로 로그인하고 게시판을 만듭니다(화면과 같은 세션과 CSRF 토큰).
csrf() { awk '$6 == "XSRF-TOKEN" {print $7}' cookies; }
web() { curl -sS --fail-with-body -b cookies -c cookies -H "X-XSRF-TOKEN: $(csrf)" "$@"; }
touch cookies
web -o /dev/null "$site/admin/login"
web -o /dev/null --data-urlencode "username=$admin" --data-urlencode "password=$password" "$site/admin/login"
web -o /dev/null "$site/admin"
group=$(web --json '{"code":"app_test","name":"앱 시험","active":true}' \
  "$site/api/admin/board-groups" | jq .id)
web -o /dev/null --json "{\"groupId\":$group,\"code\":\"app_test\",\"name\":\"앱 시험 게시판\",\"pageRows\":20,
  \"deletedCommentDisplay\":\"SHOW_TEXT\",\"useRecommend\":true,\"useScrap\":true}" "$site/api/admin/boards"
rm cookies

curl -fsS "$site/api/v1/boards" | jq -e '.[].boards[] | select(.code == "app_test")'
