# 응답 시간(건수 순서를 뒤집어 2번) → 동시 사용자(3회, DB/ES 순서 교대) 순으로 측정한다.
cd "$(dirname "$0")"; . ./env.sh
R="$BENCH_DIR/results"; mkdir -p "$R" "$BENCH_DIR/work"
echo 'dataset,variant,keyword,pass,i,ms,ok,n,total' > "$R/latency.csv"
echo 'variant,users,rep,sec,requests,ok,failed,ok_per_sec,p50,p95,max,timeouts' > "$R/load.csv"
echo 'variant,users,rep,keyword,ms,result' > "$BENCH_DIR/work/load-raw.csv"
L(){ bash app.sh start $1 $2 && node latency.js $1 $2 $3; }
for d in b65 b330 b650; do L db $d 1; L es $d 1; done
for d in b650 b330 b65; do L es $d 2; L db $d 2; done
for r in 1 2 3; do o="db es"; [ $r = 2 ] && o="es db"
  for m in $o; do bash app.sh start $m b330 && node probe.js $m >/dev/null && node load-test.js $m $r; done; done
bash app.sh stop; node summarize.js > "$R/latency-summary.txt"; echo 전체완료
