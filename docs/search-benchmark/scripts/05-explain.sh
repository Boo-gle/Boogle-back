# 실행 계획: 사용법 05-explain.sh <컨테이너> <사용자> <DB> <라벨> [검색어...]
. "$(dirname "$0")/env.sh"
W4="lower(title) like '%K%' escape '!' or lower(author) like '%K%' escape '!' or lower(publisher) like '%K%' escape '!'"
run(){
 for k in ${KEYS:-자바 asdf}; do for v in 포함 제외; do w="${W4//K/$k}"; [ $v = 포함 ] && w="$w or lower(description) like '%$k%' escape '!'"
  for q in COUNT LIST; do [ $q = COUNT ] && s="select count(book_id) from books where $w" || s="select * from books b left join categories c using(category_id) where $w order by book_id desc limit 15"
   echo "--- $4 $k $v $q"; for i in 1 2 3; do docker exec $1 psql -U $2 -d $3 -qAtc "explain (analyze,buffers) $s" > "$BENCH_DIR/work/e.txt"; [ $i = 3 ] && [ $q = COUNT ] && grep -E 'Scan|Workers Launched|Rows Removed|Buffers' "$BENCH_DIR/work/e.txt" | head -5; grep 'Execution Time' "$BENCH_DIR/work/e.txt"; done; done; done; done; }
mkdir -p "$BENCH_DIR/work"; c=$1 u=$2 d=$3 l=$4; shift 4; [ $# -gt 0 ] && KEYS="$*"; run $c $u $d $l
