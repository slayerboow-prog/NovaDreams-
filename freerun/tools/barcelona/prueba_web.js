// Abre la web exportada en Chromium, pulsa los botones del menú y entra en un barrio descargando sus paquetes.
// uso: node prueba_web.js export/web carpeta_de_fotos x,y_de_la_tarjeta páginas [x,y_del_segundo_barrio]
const {chromium}=require('playwright'), http=require('http'), fs=require('fs'), path=require('path');
const D=process.argv[2], O=process.argv[3], card=(process.argv[4]||'501,360').split(',').map(Number), pags=+(process.argv[5]||0);
const tipos={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm'};
const peticiones=[];
const s=http.createServer((q,r)=>{const f=path.join(D,decodeURIComponent(q.url.split('?')[0]).replace(/\/$/,'/index.html')); if(!fs.existsSync(f)){r.writeHead(404);return r.end();} if(f.endsWith('.pck'))peticiones.push(path.basename(f)); r.writeHead(200,{'content-type':tipos[path.extname(f)]||'application/octet-stream','content-length':fs.statSync(f).size}); fs.createReadStream(f).pipe(r);}).listen(0,async()=>{
 const u='http://localhost:'+s.address().port+'/'; const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
 const c=await b.newContext({viewport:{width:1280,height:720},serviceWorkers:'block'}); const p=await c.newPage(); const t0=Date.now(); const L=(...a)=>console.log(((Date.now()-t0)/1000).toFixed(0)+'s',...a);
 p.on('console',m=>{const x=m.text(); if(/error|fail|SCRIPT/i.test(x)&&!/GL Driver|WebGL: INVALID/i.test(x)) L('consola:',x.slice(0,220));}); p.on('pageerror',e=>L('pageerror',String(e).slice(0,200))); p.on('crash',()=>L('CRASH'));
 await p.goto(u); const foto=async n=>{try{await p.screenshot({path:O+'/'+(process.env.N||'w')+'_'+n+'.png',timeout:60000});L('foto',n,peticiones.join(' '));}catch(e){L('sin foto',n)}};
 const clic=async(x,y,esp)=>{await p.mouse.move(x,y);await p.mouse.down();await p.waitForTimeout(250);await p.mouse.up();await p.waitForTimeout(esp);};
 await p.waitForTimeout(+(process.env.ARR||22000)); await foto('0');
 await clic(640,360,6000); await foto('1'); await clic(165,368,6000); await foto('2'); await clic(838,690,5000); await clic(240,630,6000); await foto('3');
 for(let i=0;i<pags;i++) await clic(1242,360,5000);
 const dentro=async(n)=>{const m=Date.now(); let k=peticiones.length; await p.waitForTimeout(+(process.env.ESP||45000)); await foto(n);};
 await clic(card[0],card[1],1000); await dentro('a');
 if(process.argv[6]){const d=process.argv[6].split(',').map(Number); await clic(67,40,5000); await foto('p'); await clic(368,437,8000); await foto('m'); await clic(165,368,5000); await clic(838,690,4000); await clic(240,630,5000); await clic(d[0],d[1],1000); await dentro('b');}
 await b.close(); s.close(); process.exit(0);});
