// node run.js: draws every outfit of kit.js in a browser and writes kits.json for ../wear.py, ../foes.py and ../arms.py. Needs npm i three playwright
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),path=require('path');
const ty={'.js':'text/javascript','.html':'text/html'};
const s=http.createServer((q,r)=>{const f=path.join(__dirname,q.url.split('?')[0]);fs.readFile(f,(e,d)=>{if(e){r.writeHead(404);return r.end()}r.writeHead(200,{'content-type':ty[path.extname(f)]||'application/octet-stream'});r.end(d)})}).listen(0,async()=>{
 const b=await chromium.launch(),p=await b.newPage();p.on('pageerror',e=>console.log('ERR',e.message));p.on('console',m=>m.type()=='error'&&console.log(m.text()));await p.goto(`http://localhost:${s.address().port}/export.html`);await p.waitForFunction('window.ready');
 const out={names:await p.evaluate('names'),cols:await p.evaluate('cols'),pose:JSON.parse(fs.readFileSync(path.join(__dirname,'pose.json'))),kits:{}};for(const c of['sword','gun','bomb','eng','mage','med','guard','thug','enforcer','repo','board','foreman']){const k=out.kits[c]=await p.evaluate(c=>wear(c),c);console.log(c,k.scale,k.parts.length,'parts',k.parts.reduce((a,q)=>a+q.i.length/3,0),'tris')}
 out.arms={};for(const a of await p.evaluate('arms')){const k=out.arms[a]=await p.evaluate(a=>arm(a),a);console.log(a,k.parts.length,'parts',k.parts.reduce((a,q)=>a+q.i.length/3,0),'tris')}
 fs.writeFileSync(path.join(__dirname,'kits.json'),JSON.stringify(out));await b.close();s.close()});
