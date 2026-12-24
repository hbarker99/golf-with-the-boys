const {chromium}=require('playwright'),fs=require('fs');(async()=>{
const b=await chromium.launch();const p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>console.log(m.text().slice(0,200)));
await p.goto('http://localhost:8124/export.html');await p.waitForFunction(()=>window.done,{timeout:60000});const o=await p.evaluate(()=>window.done);
fs.mkdirSync('/tmp/isle',{recursive:true});for(const[k,v]of Object.entries(o)){if(k.includes('.'))fs.writeFileSync('/tmp/isle/'+k,Buffer.from(v,'base64'));else fs.writeFileSync('/tmp/isle/'+k+'.json',JSON.stringify(v))}
await b.close()})()
