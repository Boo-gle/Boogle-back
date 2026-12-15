// 건수별 응답 시간. 예열 후 (검색어 6개 x 설명 포함/제외)를 섞어 20바퀴 요청하고 results/latency.csv에 쌓는다.
// node lat.js <mode> <dataset> <pass>
const fs=require('fs');const[,,mode,ds,pass]=process.argv;const K=['여행','경제','한강','자바','파이썬','asdf'];const V=mode==='db'?['DB_포함','DB_제외']:['ES_포함','ES_제외'];
const call=async(k,v)=>{const u=new URLSearchParams({keyword:k});if(v.endsWith('제외'))u.set('searchConditions','title,author,publisher');const t=performance.now();const r=await fetch('http://localhost:'+(process.env.APP_PORT||18090)+'/api/search?'+u);const b=await r.text();const ms=performance.now()-t;const d=JSON.parse(b);return{ms,ok:r.status===200&&Array.isArray(d.page?.content),n:d.page?.content?.length,total:d.page?.totalElements??d.page?.page?.totalElements??d.totalCount}};
const sh=a=>{for(let i=a.length-1;i>0;i--){const j=Math.floor(Math.random()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a};
(async()=>{const C=[];for(const k of K)for(const v of V)C.push([k,v]);for(let i=0;i<(mode==='db'?5:30);i++)for(const[k,v]of sh([...C]))await call(k,v);
const o=[];for(let i=0;i<20;i++)for(const[k,v]of sh([...C])){const r=await call(k,v);o.push([ds,v,k,pass,i,r.ms.toFixed(2),r.ok,r.n,r.total].join(','))}fs.appendFileSync(require('path').join(__dirname,'../results/latency.csv'),o.join('\n')+'\n');console.log(new Date().toLocaleTimeString(),'지연',mode,ds,pass,'완료')})()
