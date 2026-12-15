# 측정용 PostgreSQL과 Elasticsearch를 같은 자원(CPU 4개, 메모리 3GB)으로 띄운다.
. "$(dirname "$0")/env.sh"
docker run -d --name $PG --cpus 4 --memory 3g --shm-size 512m -p $PG_PORT:5432 \
  -e POSTGRES_USER=bench -e POSTGRES_PASSWORD=bench -v bm-pg:/var/lib/postgresql/data \
  postgres:16 -c shared_buffers=1GB
docker build -t boogle-elasticsearch -f "$REPO_DIR/boogle/Dockerfile-es" "$REPO_DIR/boogle"
W=$(cd "$REPO_DIR/boogle" && pwd -W 2>/dev/null || pwd)
docker run -d --name $ES --cpus 4 --memory 3g -p $ES_PORT:9200 \
  -e discovery.type=single-node -e xpack.security.enabled=false -e xpack.ml.enabled=false -e ES_JAVA_OPTS="-Xms1g -Xmx1g" \
  -v bm-es:/usr/share/elasticsearch/data \
  -v "$W/synonyms.txt:/usr/share/elasticsearch/config/synonyms.txt:ro" \
  -v "$W/user_dic.txt:/usr/share/elasticsearch/config/user_dic.txt:ro" \
  boogle-elasticsearch
