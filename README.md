# Jorge García — El Mariachi

Sitio estático completo en español. Incluye retrato optimizado con degradado, 690 entradas del repertorio, búsqueda, filtros y selección local de canciones. No requiere instalaciones ni compilación.

## Subir a GitHub

1. Descomprime el ZIP.
2. Crea un repositorio y sube **el contenido de `jorge-garcia-web`**, conservando sus carpetas. `index.html` debe quedar en la raíz del repositorio.
3. Incluye los archivos `.nojekyll` y `.gitignore` si tu explorador los oculta.
4. Para alojarlo en GitHub Pages, configura la publicación desde la rama que contiene estos archivos (normalmente `main`) y la carpeta raíz (`/`). No es necesario un workflow de compilación.

Subir los archivos a un repositorio no publica por sí solo la página. El sitio exportado no incorpora el acceso privado de Sites; el acceso del alojamiento de destino depende de su configuración.

## Carpetas

- `index.html`: estructura y repertorio indexable.
- `assets/css/style.css`: estilos y adaptación móvil.
- `assets/js/app.js`: búsqueda, filtros y selección.
- `assets/images/`: fotografía en tres tamaños WebP.
- `assets/fonts/`: fuentes locales y sus avisos de licencia.
- `data/repertoire.json`: datos del repertorio.
- `docs/NOTAS-EDITORIALES.md`: decisiones de transcripción y pendientes.

## Vista local

Abre `index.html` en el navegador. Para comprobar también el portapapeles en un entorno local servido, ejecuta desde esta carpeta:

```sh
python -m http.server 8000
```

Después abre `http://localhost:8000`. El sitio también ofrece un campo para copiar manualmente si el portapapeles no está disponible.

## Edición

El HTML ya contiene todas las canciones; el navegador no carga el JSON para generar la página. Si cambias el repertorio, actualiza tanto `data/repertoire.json` como las filas y contadores de `index.html`. Cada fila usa un identificador único `data-id` y un campo normalizado `data-search` sin tildes para buscar; conserva también el título del botón y su etiqueta accesible.

La selección se conserva únicamente en el navegador del visitante. No envía mensajes ni reserva actuaciones. El correo de contacto está configurado y el número abre WhatsApp en https://wa.me/17865326913 (+1 786-532-6913). No incluye audios ni enlaces sociales inventados.

Las rutas son relativas para permitir alojar el sitio bajo una subcarpeta de repositorio.

## Actualización incluida

Se retiró la etiqueta «Artista de referencia» de las 85 secciones donde aparecía, conservando los nombres y las canciones.
