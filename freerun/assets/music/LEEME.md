# Música

El juego carga sola la música que encuentre aquí (`.ogg` o `.mp3`):

| Archivo | Dónde suena |
|---|---|
| `menu.ogg` / `menu.mp3` | Menú principal |
| `accion.ogg` / `accion.mp3` | Origins, Desafíos y Competitivo |

Si solo hay un archivo, esa canción suena en todos esos momentos sin reiniciarse. En el mundo libre no hay música.

Las dos canciones actuales (`menu.ogg`, 3:40, y `accion.ogg`, 3:22) las ha aportado el dueño del proyecto. Falta anotar título,
autor y licencia de cada una aquí y en `Musica.CREDITO` (`scripts/fx/musica.gd`), que es lo que sale en Ajustes → Audio.

**En la web** suena la copia en `web/musica/` (`menu.mp3` y `accion.mp3`): el navegador la va leyendo a trozos. Con el reproductor
del motor cada canción ocupaba unos 150 MB descomprimida y Safari cerraba la pestaña. Al cambiar una canción, hay que cambiar las dos:
`ffmpeg -i assets/music/menu.ogg -c:a libmp3lame -b:a 160k web/musica/menu.mp3`.
