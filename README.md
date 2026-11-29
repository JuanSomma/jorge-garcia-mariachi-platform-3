# Jorge García — El Mariachi

Sitio estático completo en español, sin instalaciones ni compilación. `index.html` contiene la landing pública con retrato optimizado, 690 entradas del repertorio, búsqueda, filtros y selección de canciones. `admin.html` presenta la interfaz independiente de gestión de solicitudes.

Las solicitudes musicales funcionan con **Supabase** (base de datos, autenticación y tiempo real), sin servidor propio ni compilación. Ver [Solicitudes con Supabase](#solicitudes-con-supabase).

## Carpetas

- `index.html`: estructura, repertorio indexable y formulario de solicitud.
- `admin.html`: panel de gestión (acceso del artista, recepción de solicitudes, pendientes y atendidas).
- `assets/css/style.css`: estilos de la landing y adaptación móvil; también lo usa el panel.
- `assets/css/admin.css`: estilos propios del panel.
- `assets/js/app.js`: búsqueda, filtros, selección, disponibilidad y envío de solicitudes.
- `assets/js/admin.js`: inicio y cierre de sesión, interruptor de recepción, listas y cambio de estado.
- `assets/js/supabase-config.js`: URL del proyecto y clave **publicable** de Supabase (nunca una clave secreta).
- `supabase/01-seguridad-solicitudes.sql`: esquema de seguridad, catálogo de canciones, políticas RLS y Realtime.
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

**Importante:** la base de datos solo acepta canciones de su catálogo (`public.songs`), con el mismo identificador, título y artista que envía la landing. Si cambias el repertorio, actualiza también la lista de canciones de `supabase/01-seguridad-solicitudes.sql` y vuelve a ejecutarlo; si no, esas canciones se rechazarán.

## Solicitudes con Supabase

**Landing (`index.html`).** Lee la disponibilidad de `public.settings` y la actualiza en tiempo real. Con la recepción abierta, el visitante elige canciones, escribe su nombre y envía la solicitud a `public.requests` (nombre, y por canción: identificador, título y artista; la fecha y el estado `pending` los fija la base de datos). Muestra mensajes de carga, confirmación y error, evita envíos dobles y solo vacía la selección cuando la base de datos confirma el guardado.

**Panel (`admin.html`).** Inicio de sesión con Supabase Auth; solo entra el usuario registrado en `public.admins` (función `public.is_admin()`). Permite abrir y cerrar la recepción, ver pendientes (por orden de llegada) y atendidas (las 50 más recientes), marcar como atendida y cerrar sesión. Se actualiza solo mediante Realtime, con una consulta de respaldo cada 30 segundos.

**Seguridad en la base de datos** (`supabase/01-seguridad-solicitudes.sql`):

- Los visitantes solo pueden consultar la disponibilidad e insertar `customer_name` y `songs` con la recepción abierta. No pueden leer, modificar ni borrar solicitudes, ni cambiar la disponibilidad.
- Cada solicitud se valida: nombre de 1 a 80 caracteres, de 1 a 30 canciones existentes en el catálogo y sin repetir.
- Protección contra envíos masivos: 8 solicitudes por origen cada 10 minutos (hash de la IP, nunca la IP), 60 en total cada 10 minutos, 150 pendientes como máximo y rechazo de duplicados (mismo nombre y canciones) durante 30 minutos. Los valores se ajustan al inicio de `public.validate_request()`.
- El administrador solo puede cambiar el estado (`pending` → `attended`); el resto de la solicitud es inmutable. Nadie puede borrar solicitudes desde la API.

**Configuración en Supabase:**

1. Ejecutar `supabase/01-seguridad-solicitudes.sql` en SQL Editor, escribiendo antes el correo del administrador en la línea marcada con ► (no guardar el correo en el repositorio). Es idempotente.
2. Recomendado: desactivar el registro público en Authentication → Sign In / Providers → *Allow new users to sign up*. Aunque alguien se registre, no tendrá acceso al panel.
3. Al publicar (por ejemplo en Netlify), añadir la URL del sitio en Authentication → URL Configuration si se usan enlaces de recuperación de contraseña.

Para borrar solicitudes de prueba, hazlo desde Table Editor o SQL Editor de Supabase (la API no lo permite).

## Selección y contacto

La selección se conserva en el navegador del visitante hasta que la solicitud se envía correctamente. El correo de contacto está configurado y el número abre WhatsApp en https://wa.me/17865326913 (+1 786-532-6913). No incluye audios ni enlaces sociales inventados.

## Fuentes

`assets/fonts/` incluye `LICENCIA-DEJAVU.txt` y `LICENCIA-URW.txt`. Confirma los derechos de redistribución antes de una publicación externa.
