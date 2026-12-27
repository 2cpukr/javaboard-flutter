#!/usr/bin/env bash
# 가상 폰 테스트가 쓸 javaboard 서버를 켭니다: javaboard main을 받아 빌드하고 도커의 빈 PostgreSQL로 켠 뒤(이 컴퓨터만),
# 관리자 화면 API로 게시판 둘(app_test, 웹편집기를 쓰는 app_editor)을 만듭니다. 시험할 때만 쓰고 버리는 서버입니다.
#   tool/test_server.sh <빈 폴더>
# 도커와 Java 25가 필요합니다(JAVA_HOME_25_X64가 있으면 그것을, 없으면 JAVA_HOME이나 PATH의 java). 빌드는 몇 분 걸리고,
# 같은 폴더로 다시 켜면 빌드한 것을 다시 씁니다(최신으로 하려면 새 폴더로). 켜진 서버와 DB는 계속 돕니다.
# 끄기: 서버를 멈추고 docker rm -f javaboard-app-test. 다시 켜면 DB는 늘 빈 채로 시작합니다.
set -euo pipefail

mkdir -p "$1"
cd "$1"
java=${JAVA_HOME_25_X64:+$JAVA_HOME_25_X64/bin/}java
site=http://localhost:8080
admin=e2eadmin
# 이 서버에서만 쓰는 임의의 비밀번호.
password="Aa1-$(od -An -tx1 -N12 /dev/urandom | tr -d ' \n')"

if [ ! -f javaboard.jar ]; then
  rm -rf source
  git clone -q --depth 1 https://github.com/2cpukr/javaboard.git source
  echo "javaboard $(git -C source log -1 --format='%h %s')"
  # 데몬은 빌드 뒤에도 메모리를 차지해 가상 폰과 다투므로 쓰지 않습니다.
  (cd source && JAVA_HOME=${JAVA_HOME_25_X64:-${JAVA_HOME:-}} ./gradlew --no-daemon -q bootJar)
  cp source/build/libs/javaboard.jar .
fi

# 시험용 PostgreSQL(이 컴퓨터에서만 열리고, 컨테이너를 지우면 데이터도 사라짐).
db=javaboard-app-test
docker rm -f "$db" > /dev/null 2>&1 || true
POSTGRES_PASSWORD=$password docker run -d --name "$db" -e POSTGRES_PASSWORD -e POSTGRES_USER=app_user \
  -e POSTGRES_DB=app_db -p 127.0.0.1:55432:5432 postgres:18 > /dev/null
for _ in $(seq 60); do
  # 처음 만드는 동안의 임시 서버는 TCP로 열리지 않으므로 -h로 진짜 서버를 기다립니다.
  docker exec "$db" pg_isready -q -h 127.0.0.1 -U app_user -d app_db && break
  sleep 1
done
export SPRING_DATASOURCE_URL=jdbc:postgresql://127.0.0.1:55432/app_db
export SPRING_DATASOURCE_USERNAME=app_user SPRING_DATASOURCE_PASSWORD=$password
export SERVER_ADDRESS=127.0.0.1
# 시험 회원의 이메일(example.com)은 메일을 받지 못하는 도메인입니다.
export JAVABOARD_EMAIL_DOMAIN_CHECK=false

# 첫 관리자의 아이디, 닉네임(아이디와 달라야 함), 비밀번호(두 번)를 묻습니다.
printf '%s\n' "$admin" "시험운영" "$password" "$password" | "$java" -jar javaboard.jar --create-admin > admin.log 2>&1 \
  || { cat admin.log; exit 1; }
nohup "$java" -jar javaboard.jar < /dev/null > server.log 2>&1 &
for _ in $(seq 120); do
  curl -fsS -o /dev/null "$site/healthz" 2> /dev/null && break
  sleep 1
done
curl -fsS -o /dev/null "$site/healthz" || { cat server.log; exit 1; }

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
web -o /dev/null --json "{\"groupId\":$group,\"code\":\"app_editor\",\"name\":\"앱 편집기 게시판\",\"pageRows\":20,
  \"deletedCommentDisplay\":\"SHOW_TEXT\",\"contentEditor\":\"RICH\"}" "$site/api/admin/boards"
# 시험 회원은 가입하자마자 쓰므로 새 회원의 기다림과 제한을 끕니다.
for key in posting.article_wait posting.comment_wait posting.new_member_days; do
  web -o /dev/null -X PUT --json "{\"settingKey\":\"$key\",\"settingValue\":\"0\"}" "$site/api/admin/settings"
done
rm cookies

curl -fsS "$site/api/v1/boards" | jq -e '.[].boards[] | select(.code == "app_test")'
