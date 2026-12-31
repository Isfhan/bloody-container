import http from 'node:http'; const sp='//./pipe/docker_engine', P=process
const call=(method,path,b)=>new Promise((ok,no)=>{const q=http.request({socketPath:sp,method,path,headers:{'Content-Type':'application/json'}},r=>{let d='';r.on('data',x=>d+=x).on('end',()=>r.statusCode<400?ok(d):no(Error(r.statusCode+d)))});q.on('error',no);q.end(b?JSON.stringify(b):undefined)})
const run=async net=>{const t=performance.now(),i=JSON.parse(await call('POST','/containers/create',{Image:'bloody-bench:1',Cmd:['true'],HostConfig:{NetworkMode:net}})).Id;await call('POST',`/containers/${i}/start`);await call('POST',`/containers/${i}/wait`);await call('DELETE',`/containers/${i}`);return performance.now()-t}
const med=r=>{r.sort((a,b)=>a-b);return `median ${r[r.length>>1].toFixed(1)} ms (${r[0].toFixed(1)} to ${r.at(-1).toFixed(1)})`}
let r=[];for(let i=0;i<21;i++){const t=performance.now();await call('GET','/_ping');r.push(performance.now()-t)}console.log('ping (way there and back, 4 of these are in each run):',med(r))
for(const net of ['none','bridge']){await run(net);r=[];for(let i=0;i<21;i++){r.push(await run(net));await new Promise(k=>setTimeout(k,300))}console.log(net+':',med(r))}
