// Como prueba_web.js, pero imitando un iPhone: pantalla táctil y sin texturas de PC (usa el paquete común de móvil).
// uso: MOVIL=1 node prueba_web_movil.js export/web carpeta_de_fotos x,y_de_la_tarjeta páginas nombre_del_barrio
const {chromium}=require('playwright'), http=require('http'), fs=require('fs'), path=require('path');
const D=process.argv[2], O=process.argv[3], card=(process.argv[4]||'501,360').split(',').map(Number), pags=+(process.argv[5]||0);
const tipos={'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm'};
const peticiones=[];
const s=http.createServer((q,r)=>{const f=path.join(D,decodeURIComponent(q.url.split('?')[0]).replace(/\/$/,'/index.html')); if(!fs.existsSync(f)){r.writeHead(404);return r.end();} if(f.endsWith('.pck'))peticiones.push(path.basename(f)); r.writeHead(200,{'content-type':tipos[path.extname(f)]||'application/octet-stream','content-length':fs.statSync(f).size}); fs.createReadStream(f).pipe(r);}).listen(0,async()=>{
 const u='http://localhost:'+s.address().port+'/'; const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});
 const c=await b.newContext({...(process.env.MOVIL?{viewport:{width:844,height:390},deviceScaleFactor:1,isMobile:true,hasTouch:true,userAgent:'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1'}:{viewport:{width:1280,height:720}}),serviceWorkers:'block'}); const p=await c.newPage(); const t0=Date.now(); const L=(...a)=>console.log(((Date.now()-t0)/1000).toFixed(0)+'s',...a);
 p.on('console',m=>{const x=m.text(); if(/error|fail|SCRIPT/i.test(x)&&!/GL Driver|WebGL: INVALID/i.test(x)) L('consola:',x.slice(0,220));}); p.on('pageerror',e=>L('pageerror',String(e).slice(0,200))); p.on('crash',()=>L('CRASH'));
 if(process.env.MOVIL) await p.addInitScript(()=>{for(const C of [WebGL2RenderingContext,WebGLRenderingContext]){const g=C.prototype.getExtension,l=C.prototype.getSupportedExtensions; C.prototype.getExtension=function(n){return /s3tc|bptc|rgtc/i.test(n)?null:g.call(this,n)}; C.prototype.getSupportedExtensions=function(){return l.call(this).filter(n=>!/s3tc|bptc|rgtc/i.test(n))};}});
 await p.goto(u); const foto=async n=>{try{await p.screenshot({path:O+'/'+(process.env.N||'w')+'_'+n+'.png',timeout:60000});L('foto',n,peticiones.join(' '));}catch(e){L('sin foto',n)}};
 const clic=async(x,y,esp)=>{await p.mouse.move(x,y);await p.mouse.down();await p.waitForTimeout(250);await p.mouse.up();await p.waitForTimeout(esp);};
 const toca=async(x,y,esp)=>{await p.touchscreen.tap(x,y);await p.waitForTimeout(esp);};
 const espera=async(n,ms)=>{const f=Date.now()+ms; while(Date.now()<f&&!peticiones.some(q=>q.includes(n)))await p.waitForTimeout(500);};
 await p.waitForTimeout(42000); await toca(80,200,5000); await foto('1'); await toca(547,374,4000); await foto('2'); await toca(130,342,5000);
 if(+process.argv[5]) await toca(824,195,4000); await foto('3'); await toca(card[0],card[1],2000); await espera(process.argv[6],40000); L('pide',peticiones.join(' ')); await p.waitForTimeout(35000); await foto('4'); await p.waitForTimeout(8000); await foto('5');
 await b.close(); s.close(); process.exit(0);});
