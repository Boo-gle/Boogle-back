# 사용법: app.sh start <db|es> <DB이름>  /  app.sh stop
# es 모드는 별칭 books를 bk_<DB이름> 인덱스로 옮긴 뒤 앱을 띄운다.
. "$(dirname "$0")/env.sh"
stop(){ local p; p=$(netstat -ano | grep ":$APP_PORT .*LISTEN" | awk '{print $NF}' | head -1); [ -n "$p" ] && taskkill /F /PID $p >/dev/null 2>&1
  for i in $(seq 1 20); do netstat -ano | grep -q ":$APP_PORT .*LISTEN" || return 0; sleep 1; done; echo "앱 종료 실패"; exit 1; }
[ "$1" = stop ] && { stop; exit; }
stop; es=false; [ "$2" = es ] && es=true
curl -s -XPOST localhost:$ES_PORT/_aliases -H 'content-type: application/json' \
  -d "{\"actions\":[{\"remove\":{\"index\":\"bk_*\",\"alias\":\"books\",\"must_exist\":false}},{\"add\":{\"index\":\"bk_$3\",\"alias\":\"books\"}}]}" >/dev/null
mkdir -p "$BENCH_DIR/work/run"; cd "$BENCH_DIR/work/run"
JAR="$APP_JAR"; command -v cygpath >/dev/null && JAR=$(cygpath -m "$APP_JAR")
nohup java -Xms1g -Xmx1g -jar "$JAR" --server.port=$APP_PORT \
  --spring.datasource.url=jdbc:postgresql://localhost:$PG_PORT/$3 --spring.datasource.username=bench --spring.datasource.password=bench \
  --spring.jpa.hibernate.ddl-auto=update --spring.elasticsearch.uris=http://localhost:$ES_PORT --spring.elasticsearch.socket-timeout=60s \
  --search.es.enabled=$es --logging.level.root=WARN --logging.level.org.hibernate.SQL=WARN \
  --logging.level.org.springframework.data.elasticsearch.client.WIRE=WARN > app.log 2>&1 &
for i in $(seq 1 60); do curl -s "localhost:$APP_PORT/actuator/health" | grep -q status && exit 0; sleep 1; done
echo "앱 시작 실패"; tail -5 app.log; exit 1
