#!/usr/bin/env python3
"""Deja la página web ligera de memoria (Safari en iPhone cierra la pestaña si se pasa).

  - Dos paquetes del juego: index.pck (texturas de móvil) e index_pc.pck (de ordenador). Antes iban las dos versiones
    de cada textura en el mismo, y el paquete entero vive en memoria: 40 MB de más. La página elige al abrirse.
  - Los objetos gráficos reutilizan número. El motor crea y borra cientos por fotograma y la página (emscripten) le daba a cada
    uno un número nuevo y alargaba ocho listas hasta él, sin acortarlas nunca: tras un rato de juego, cientos de megas.
  - La música se copia junto a la página: el navegador la lee a trozos (scripts/fx/musica.gd).
Uso: python3 tools/web_ligera.py <carpeta exportada>   (antes de patch_pwa.py)
"""
import os, shutil, sys

out = sys.argv[1]
aqui = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def cambia(f, a, b):
    p = os.path.join(out, f)
    s = open(p, encoding="utf-8").read()
    if s.count(a) != 1:
        sys.exit("web_ligera: no se encontró en %s: %s" % (f, a))
    open(p, "w", encoding="utf-8").write(s.replace(a, b))

pc = os.path.getsize(os.path.join(out, "index_pc.pck"))
cambia("index.html", "const engine = new Engine(GODOT_CONFIG);", """// Ordenador: paquete con sus texturas (los móviles no tienen S3TC)
(function () {
	try {
		const g = document.createElement('canvas').getContext('webgl2');
		if (g && g.getExtension('WEBGL_compressed_texture_s3tc')) {
			GODOT_CONFIG.mainPack = 'index_pc.pck';
			GODOT_CONFIG.fileSizes['index_pc.pck'] = %d;
		}
		if (g) { const l = g.getExtension('WEBGL_lose_context'); if (l) l.loseContext(); }
	} catch (e) { /* se queda el de móvil */ }
}());
const engine = new Engine(GODOT_CONFIG);""" % pc)
cambia("index.service.worker.js", '"index.wasm","index.pck"]', '"index.wasm","index.pck","index_pc.pck"]')
# (basta uno de los dos paquetes para poder jugar sin conexión)
cambia("index.service.worker.js", "FULL_CACHE.map((name)", "FULL_CACHE.filter((n) => !n.endsWith('.pck')).map((name)")
cambia("index.js", "getNewId:table=>{var ret=GL.counter++;for(var i=table.length;i<ret;i++){table[i]=null}return ret}",
       # (hueco libre siguiente; si una vuelta entera no encuentra ninguno, alarga la lista un cuarto antes de volver a buscar)
       "getNewId:table=>{var n=table.length;if(!n){table.push(null);n=1}"
       "if(!table.nuevos){for(var k=1,c=table.sig||1;k<n;k++,c++){if(c>=n)c=1;if(table[c]===null){table.sig=c+1;return c}}table.nuevos=64+(n>>2)}"
       "table.nuevos--;table.push(null);if(GL.counter<=n)GL.counter=n+1;return n}")
# El paquete (100 MB) se copiaba entero al sistema de archivos de la página: un rato con las dos copias, justo al arrancar
cambia("index.js", "FS.writeFile(path,new Uint8Array(buffer))", "FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})")
# La memoria del programa crecía un 20 % de más cada vez que se quedaba corta, y no se devuelve nunca: un 4 %
cambia("index.js", "oldSize*(1+.2/cutDown)", "oldSize*(1+.04/cutDown)")
os.makedirs(os.path.join(out, "musica"), exist_ok=True)
for n in ("menu", "accion"):
    shutil.copyfile(os.path.join(aqui, "web", "musica", n + ".mp3"), os.path.join(out, "musica", n + ".mp3"))
print("web_ligera: listo (%s)" % out)
