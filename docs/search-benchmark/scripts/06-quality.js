// 검색 품질. 실제 도서만 있는 b14로 상위 10권 중 기준에 맞는 책 수를 센다. 사용법: node 06-quality.js <DB|지금ES|처음ES>
// DB/지금ES는 app.sh로 해당 모드 앱을 b14로 띄운 뒤 실행. 처음ES는 커밋 88513f0의 필드·가중치를 옮긴 쿼리를 bk_b14에 직접 보낸다.
// 기준은 실행 전에 정함: 저자 검색=그 저자가 지은 책, 주제 검색=제목에 그 말이 있는 책(자바는 자바스크립트 제외)
const fs=require('fs');const J=/자바(?!스크립트| ?스크립트)|java(?!script)/i;
const K=[['한강',b=>/(^|, )한강 \(지은이/.test(b.author)||/^한강([ ,(]|$)/.test(b.author)],['히가시노 게이고',b=>/히가시노 게이고/.test(b.author)],['파이썬',b=>/파이썬|python/i.test(b.title)],['자바',b=>J.test(b.title)],['경제',b=>/경제/.test(b.title)],['여행',b=>/여행/.test(b.title)],
['쟈바',b=>J.test(b.title)],['파이선',b=>/파이썬|python/i.test(b.title)],['리엑트',b=>/리액트|react/i.test(b.title)],['ㅎㄹㅍㅌ',b=>/해리 ?포터/.test(b.title)],['ㅍㅇㅆ',b=>/파이썬/.test(b.title)]];
const v0=k=>({bool:{should:[{term:{'title.keyword':{value:k,boost:10}}},{multi_match:{query:k,fields:['title^4','titleChosung^3','title.suggest^2','author^1.5','publisher','description'],type:'best_fields',fuzziness:'AUTO'}}],minimum_should_match:'1'}});
const strip=s=>(s||'').replace(/<[^>]*>/g,'');
(async()=>{const mode=process.argv[2];const out=[];for(const[k,ok]of K){let bs,tot;
if(mode==='처음ES'){const r=await(await fetch('http://localhost:'+(process.env.ES_PORT||19300)+'/bk_b14/_search',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({query:v0(k),size:10,track_total_hits:true,_source:['title','author']})})).json();tot=r.hits.total.value;bs=r.hits.hits.map(h=>h._source)}
else{const r=await(await fetch('http://localhost:'+(process.env.APP_PORT||18090)+'/api/search?'+new URLSearchParams({keyword:k}))).json();tot=r.page.totalElements;bs=r.page.content.slice(0,10).map(b=>({title:strip(b.title),author:strip(b.author)}));if(r.totalCount===0&&mode==='지금ES'&&tot<=15)console.log(' ',k,'→ 0건, 추천 모드')}
console.log([mode,k,'총',tot,'상위10중 맞음',bs.filter(ok).length+'/'+bs.length].join(' '));out.push({mode,k,tot,hit:bs.filter(ok).length,n:bs.length,top:bs.map(b=>(ok(b)?'O ':'X ')+b.title.slice(0,50)+' | '+(b.author||'').slice(0,30))})}
fs.writeFileSync(require('path').join(__dirname,`../results/quality-${mode}.json`),JSON.stringify(out,null,1))})()
