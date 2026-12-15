# 실제 도서 14,364권을 바탕으로 b14(원본) / b65(6만 5천) / b330(33만) / b650(65만) DB를 만든다.
# 설명은 이어 붙이지 않고 원래 길이를 유지한다. 제목에 "N판"을 붙여 서로 다른 책으로 만든다.
set -e
. "$(dirname "$0")/env.sh"
OUT="$BENCH_DIR/work"; mkdir -p "$OUT"
S(){ docker exec -i $SRC_PG psql -U $SRC_USER -d $SRC_DB -v ON_ERROR_STOP=1 "$@"; }
P(){ local db=$1; shift; docker exec -i $PG psql -U bench -d $db -v ON_ERROR_STOP=1 "$@"; }
COLS="category_id,price,published_date,series_id,created_at,updated_at,author,description,product_type,publisher,series_name,standard_id,thumbnail_url,title,translator"
# 예전 더미 생성기가 만든 복제본(제목 접두어, 가짜 ISBN)은 빼고 실제 도서만 쓴다.
REAL="title !~ '^(개정판|2024|신판|특별판|리커버|완전판|문고판|양장|한정판|축약판|증보판|2023|2025|미니북|합본) ' and standard_id not like '9790000%'"
docker exec $SRC_PG pg_dump -U $SRC_USER -d $SRC_DB --schema-only --no-owner -t books -t categories -t low_quality_keyword_daily -t search_logs -t users > "$OUT/schema.sql"
S -qAtc "copy (select * from categories) to stdout" > "$OUT/cat.tsv"
S -qAtc "copy (select $COLS from books where $REAL order by book_id) to stdout" > "$OUT/seed.tsv"
wc -l "$OUT/cat.tsv" "$OUT/seed.tsv"
for spec in b14:0 b65:65000 b330:330000 b650:650000; do
  d=${spec%%:*}; n=${spec##*:}
  P postgres -qc "create database $d"; P $d -q < "$OUT/schema.sql" >/dev/null
  P $d -qc "copy categories from stdin" < "$OUT/cat.tsv"
  P $d -qc "create table seed as select $COLS from books limit 0"
  P $d -qc "copy seed from stdin" < "$OUT/seed.tsv"
  [ $n = 0 ] && n=$(P $d -qAtc "select count(*) from seed")
  P $d -qc "select setseed(0.42); insert into books($COLS)
    select category_id,price,published_date,series_id,created_at,updated_at,author,description,product_type,publisher,series_name,
           case when g=0 then standard_id else standard_id||'-'||g end, thumbnail_url,
           case when g=0 then title else left(title,245)||' '||(g+1)||'판' end, translator
    from (select s.*,g from generate_series(0,60) g cross join (select *,row_number() over () rn from seed) s order by g, random() limit $n) x
    order by random(); drop table seed;" >/dev/null
  P $d -qc "vacuum (full, analyze) books"
  P $d -Atc "select '$d', count(*) 건수, round(avg(length(description))) 설명평균, max(length(description)) 설명최대, pg_size_pretty(pg_table_size('books')) from books"
done
