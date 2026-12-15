# 측정 환경 설정. 모든 스크립트가 이 파일을 읽는다.
export MSYS_NO_PATHCONV=1                      # Windows Git Bash에서 경로 자동 변환 끄기
BENCH_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REPO_DIR="$(cd "$BENCH_DIR/../.." && pwd)"
SRC_PG=${SRC_PG:-boogle-postgres}              # 알라딘 실제 도서가 들어 있는 기존 부글 DB 컨테이너
SRC_USER=${SRC_USER:-boogle}; SRC_DB=${SRC_DB:-boogle}
PG=${PG:-bm-pg}; PG_PORT=${PG_PORT:-15500}     # 측정용 PostgreSQL
ES=${ES:-bm-es}; ES_PORT=${ES_PORT:-19300}     # 측정용 Elasticsearch
APP_PORT=${APP_PORT:-18090}
APP_JAR=${APP_JAR:-$BENCH_DIR/app.jar}         # db-description-like.patch를 적용해 빌드한 앱
