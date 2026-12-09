# H6 — Contenido y comunidad (implementación local)

**Cierre posterior:** el estudiante confirmó H6 aprobado física y automáticamente. Los apartados de protocolo y pendientes siguientes describen el estado previo a esa aprobación. Esta actualización H7 no realizó publicaciones reales.

## Alcance

La entrada **Contenido** se abre desde la barra superior sin añadir una sexta pestaña inferior. Noticias muestra lista paginada, alternativa visual para imagen ausente, vacío, error y detalle. Videos presenta miniaturas y abre la URL HTTPS oficial mediante la aplicación externa disponible. Foro permite búsqueda, paginación, detalle, lectura de respuestas y formularios para pregunta y respuesta. Las escrituras validan campos, muestran progreso y bloquean el doble toque; una respuesta incierta exige comprobar el foro antes de otro envío.

El cliente usa la matrícula configurada para los GET de este módulo, según OpenAPI, y el token de sesión para los POST. La generación de sesión cancela o descarta respuestas antiguas. Los POST del foro se consideran confirmados por HTTP 201 sin depender de propiedades del cuerpo, pues la especificación no define un esquema de respuesta. No se hicieron llamadas autenticadas ni publicaciones reales.

## Validación automatizada

`dart format lib test` terminó correctamente, `flutter analyze` no informó incidencias y `flutter test` aprobó **194 pruebas** con mocks/fakes. Las pruebas H6 cubren listas vacías, imagen ausente, detalle, URL de video, búsqueda, paginación, respuestas, validación de formularios y errores 404/429. `git diff --check` no encontró errores de espacios. La reproducción y publicación real siguen pendientes de la prueba física autorizada.

Con **31.08 GiB** libres antes de la compilación final se generó el APK debug en `build/app/outputs/flutter-apk/app-debug.apk` (216,809,737 bytes; identificador `com.dmeshell.facturard`). SHA-256: `9B4E7A530C140CA3AA1CFA102A2002A347983993FE8A072AC4738CC2867996A5`. Quedaron **24.95 GiB** libres al finalizar. El APK no se instaló. Todo permanece local, sin staging, commit ni push.

## Contratos pendientes y H6.1

Hallazgo local posterior: después de publicar una respuesta, el formulario regresaba al detalle sin actualizar la lectura anterior. La corrección conserva un solo POST y, únicamente tras su éxito HTTP 201, ejecuta un nuevo GET del detalle como fuente autoritativa. El detalle muestra la respuesta recibida y la confirmación «Respuesta publicada». Un POST fallido permanece en el formulario y no dispara el GET de éxito. La prueba usa exclusivamente contenido sintético y mocks.

Validación de la corrección: `dart format lib test` correcto, `flutter analyze` sin incidencias y `flutter test` con **197 pruebas aprobadas**. Tres pruebas nuevas comprueban POST único, GET de actualización y contenido visible, ausencia de GET tras fallo y bloqueo de doble toque. No se recompiló el APK anterior: contiene la versión H6 previa a esta corrección y no debe usarse para validar el refresco del detalle.

Falta comprobar físicamente la forma del detalle de noticia, el tamaño de página del foro, la reproducción en el teléfono y los mensajes reales de error. Las publicaciones de pregunta y respuesta requieren autorizaciones físicas independientes. No se deben crear publicaciones solo para probar errores o paginación.

Protocolo mínimo: (1) abrir Contenido con la sesión propia; (2) revisar noticias, detalle e imagen ausente si existe; (3) abrir un video mediante su URL oficial y volver; (4) buscar y abrir una pregunta existente, leer respuestas y probar navegación de páginas si hay suficientes elementos; (5) abrir y cancelar los formularios vacíos para comprobar validación, sin pulsar Publicar con contenido real. Registrar solo códigos HTTP, tipos y resultados de interfaz, sin datos personales ni cuerpos completos.

## H5 y calidad transversal

H5 quedó aprobado físicamente según [H5_REPORT.md](H5_REPORT.md): estadísticas/gráfico, foto de perfil (POST 201) y adjunto E31 (POST 201; GET cantidad=1). El problema de diseño horizontal queda pendiente de H7.
