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


## Músicas por estado (`estado_*.ogg`)

Kevin MacLeod, **CC BY 4.0: hay que citarlo siempre**, en los créditos del juego, con este texto. Aún no suenan.

- `estado_calma_1.ogg` (exploracion tranquila, menus, paseos): "Floating Cities" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_calma_2.ogg` (exploracion tranquila, menus, paseos): "Limit 70" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_tension_1.ogg` (sigilo, infiltracion, te buscan): "Stay the Course" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_tension_2.ogg` (sigilo, infiltracion, te buscan): "Rising Tide" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_persecucion_1.ogg` (huida: te persiguen drones, saqueadores o guardias): "Industrial Cinematic" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_persecucion_2.ogg` (huida: te persiguen drones, saqueadores o guardias): "Hiding Your Reality" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_peligro_1.ogg` (a punto de caer o ser capturado): "Burnt Spirit" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_peligro_2.ogg` (a punto de caer o ser capturado): "Aggressor" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en bucle para este juego.
- `estado_victoria_1.ogg` (mision superada): "Discovery Hit" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en remate corto para este juego.
- `estado_victoria_2.ogg` (mision superada): "Hero Theme" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en remate corto para este juego.
- `estado_derrota_1.ogg` (muerte, captura o mision fallida): "Greta Sting" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en remate corto para este juego.
- `estado_derrota_2.ogg` (muerte, captura o mision fallida): "Darkness Speaks" Kevin MacLeod (incompetech.com). Licensed under Creative Commons: By Attribution 4.0 License. http://creativecommons.org/licenses/by/4.0/ - Fragmento recortado y convertido en remate corto para este juego.
