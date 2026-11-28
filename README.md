# Jorge García — El Mariachi

Sitio estático completo en español, sin instalaciones ni compilación. `index.html` contiene la landing pública con retrato optimizado, 690 entradas del repertorio, búsqueda, filtros y selección de canciones. `admin.html` presenta la interfaz independiente de gestión de solicitudes.

El envío de solicitudes y el acceso administrativo siguen **deshabilitados** hasta integrar autenticación y un servicio real. El panel es solo una vista de diseño: no autentica ni protege información.

## Carpetas

- `index.html`: estructura, repertorio indexable y formulario de solicitud (aún sin envío).
- `admin.html`: interfaz de gestión (acceso, recepción de solicitudes, pendientes y atendidas), con los controles desactivados.
- `assets/css/style.css`: estilos de la landing y adaptación móvil; también lo usa el panel.
- `assets/css/admin.css`: estilos propios del panel.
- `assets/js/app.js`: búsqueda, filtros, selección y estado de recepción de solicitudes.
- `assets/images/`: fotografía en tres tamaños WebP.
- `assets/fonts/`: fuentes locales y sus avisos de licencia.
- `data/repertoire.json`: datos del repertorio (690 entradas con sus identificadores).
- `docs/NOTAS-EDITORIALES.md`: decisiones de transcripción y pendientes.

## Vista local

Desde la raíz del proyecto:

```sh
python -m http.server 8000
```

Después abre `http://localhost:8000/` y `http://localhost:8000/admin.html`. Al servirlo así también funciona el portapapeles; si no está disponible, el sitio ofrece un campo para copiar manualmente.

## Publicación

- **GitHub Pages:** publica desde la rama `main` y la carpeta raíz (`/`). El archivo `.nojekyll` debe permanecer en la raíz.
- **Netlify:** publica la carpeta raíz como directorio estático, sin comando de compilación.

Las rutas son relativas para permitir alojar el sitio bajo una subcarpeta.

## Edición del repertorio

El HTML ya contiene todas las canciones; el navegador no carga el JSON para generar la página. Si cambias el repertorio, actualiza tanto `data/repertoire.json` como las filas y contadores de `index.html`. Cada fila usa un identificador único `data-id` y un campo normalizado `data-search` sin tildes para buscar; conserva también el título del botón y su etiqueta accesible. No reutilices ni reordenes identificadores existentes.

## Selección y contacto

La selección se conserva únicamente en el navegador del visitante y todavía no envía solicitudes ni reserva actuaciones. El correo de contacto está configurado y el número abre WhatsApp en https://wa.me/17865326913 (+1 786-532-6913). No incluye audios ni enlaces sociales inventados.

## Fuentes

`assets/fonts/` incluye `LICENCIA-DEJAVU.txt` y `LICENCIA-URW.txt`. Confirma los derechos de redistribución antes de una publicación externa.
