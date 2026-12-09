# H5 — Dashboard y fotografías (implementación local)

Base: `f601491ba392928a55629f152859ac8a7d8b04df`, rama `main` limpia al inicio. La implementación local no realizó solicitudes autenticadas, uploads, emisiones, enlaces ni instalación. El cierre físico H5.1 comunicado posteriormente se registra al final.

## Contratos confirmados en OpenAPI local 1.5.0

- `GET /estadisticas`: token de sesión; HTTP 200 con `ok`, `rango`, `resumen`, `por_estado`, `por_tipo`, `por_forma_pago`, `por_dia`, `por_mes`, `top_clientes`, `top_productos`. El resumen documenta `facturas` entero, `total` e `itbis` numéricos y otros campos opcionales del esquema. `por_dia` contiene `periodo` string, `cantidad` entero, `total` e `itbis` numéricos. El esquema no declara lista `required` para la respuesta; el cliente exige únicamente los campos necesarios para la pantalla. `rango.desde` admite null. No se calculan cifras desde el historial.
- `POST /auth/me/foto`: multipart/form-data, archivo binario en `foto`; alternativa JSON `imagen_base64` no utilizada. JPG, PNG o WebP, máximo 6 MB. HTTP 201 `ok`, `mensaje`, `foto_url`, `ancho`, `alto`; 413 por tamaño y 422 por MIME/ausencia. El servidor reduce a 512 px y retira EXIF/GPS; `foto_url` es pública sin header y aparece en `GET /auth/me`. El esquema no marca los campos de respuesta como required.
- `GET /facturas/{id}/adjuntos`: HTTP 200 `ok`, `factura_id`, `ncf`, `adjuntos` array. `Adjunto` documenta `id`, `categoria`, `descripcion`, `url`, `mime`, `tamano`, `ancho`, `alto` y `creado`, sin lista `required`.
- `POST /facturas/{id}/adjuntos`: multipart/form-data con archivo binario obligatorio en `archivo`; `categoria` enum `recibo`, `firma`, `foto`, `otro` y `descripcion` opcional. Alternativa JSON `imagen_base64` no usada. JPG/PNG/WebP, máximo 6 MB y cinco adjuntos por factura; servidor reduce a 1600 px. HTTP 201 `ok`, `mensaje`, `adjunto`; 409 por límite y 413 por tamaño. El transporte común maneja 401/429. La categoría `foto` está confirmada.

## Implementación

`features/dashboard/` interpreta el resumen y `por_dia`, conserva enteros/decimales y presenta un gráfico fl_chart derivado exclusivamente de esa serie. Inicio se añade al `IndexedStack`; Clientes, Productos, Facturas y Cuenta conservan sus estados al cambiar de pestaña. Las cifras RD$ se formatean solo en UI.

`features/profile/` usa image_picker para cámara/galería, recuperación de lost data, vista previa y confirmación explícita. Se prueban tamaño y firmas JPG/PNG/WebP antes del envío; el nombre local del archivo no se transmite. La foto de perfil actualiza el avatar en la sesión en memoria tras respuesta válida. El detalle de factura consulta adjuntos y permite añadir una foto a una factura existente, sin borrados o reemplazos. El botón se deshabilita durante selección/upload y al alcanzar cinco. Un resultado incierto exige releer los adjuntos antes de otro intento. La URL pública se restringe al origen oficial; nunca recibe el token de sesión.

`SessionController` reutiliza token y generación para multipart. La capa Dio admite solo las dos rutas oficiales y los campos exactos. Los diagnósticos debug de H5 registran ruta parametrizada, HTTP, tipo de imagen y tamaño en rango; nunca URL, ID, NCF, ruta local, nombre, bytes, coordenadas, matrícula ni token. image_picker usa dimensiones y calidad para reducir tamaño antes de validar; no se añadió otro compresor ni permisos de almacenamiento o ubicación en segundo plano.

Dependencias resueltas: `image_picker 1.2.4`, `fl_chart 1.3.2` y `http_parser 4.1.2` directo para el tipo MIME multipart.

## Protocolo H5.1 previsto antes de la prueba física

1. Instalar manualmente el APK H5 sin borrar datos y entrar con la sesión propia.
2. Abrir Inicio; contrastar total, ITBIS, cantidad y serie con `GET /estadisticas` sin copiar valores privados al informe.
3. En Cuenta, elegir una foto de prueba no privada desde galería o cámara, revisar vista previa, cancelar una selección y confirmar una sola subida. Comprobar avatar actualizado y restauración tras reabrir.
4. Abrir la **E31 ya aceptada** en historial, consultar adjuntos y confirmar el conteo. Elegir una foto de prueba sin información privada, revisar vista previa y autorizar **una sola** subida. Confirmar que aparece en el detalle y en la respuesta del servidor. No usar la E32 rechazada para crear material adicional.
5. Verificar rotación, pantalla pequeña, errores naturales y que no existan uploads duplicados. No provocar 409/413/429 con datos reales únicamente para probarlos.

Este era el estado previo a H5.1: la forma física real de estadísticas, foto de perfil y adjuntos seguía pendiente. La aceptación E32 por DGII sigue bloqueada por el comportamiento externo observado. Paginación física de varias páginas y expiración 410 del enlace siguen sin evidencia.

## Cierre físico comunicado (8 de diciembre de 2026)

El estudiante aprobó estadísticas y gráfico en el teléfono. La foto de perfil respondió POST HTTP 201 y quedó aprobada. Una fotografía adjunta a la E31 existente respondió POST HTTP 201; el GET posterior informó **cantidad=1**, por lo que el flujo de adjuntos quedó aprobado. El problema de disposición horizontal observado queda pendiente de H7. Esta actualización no incluye fotografías, capturas, cuerpos completos, credenciales ni identificadores reales y no realizó nuevas solicitudes.
## Validación local final (8 de diciembre de 2026)

`dart format lib test` concluyó sin cambios pendientes; `flutter analyze` sin incidencias; `flutter test` aprobó **189/189** pruebas con mocks y fakes; `git diff --check` sin errores (avisos de normalización CRLF/LF). No se hicieron llamadas autenticadas ni uploads reales. Antes de la compilación final del manifiesto había **33.63 GiB** libres; después quedaron **33.63 GiB**. El APK debug es `build/app/outputs/flutter-apk/app-debug.apk`, **190,489,961 bytes**, SHA-256 **254BA017462060033D2899C48C1C3874B959C7AB8DE869DCCD63466AC9AC6F7A**. `aapt` confirmó `com.dmeshell.facturard`, minSdk 24, targetSdk 36, Internet y ubicación coarse/fine foreground. El manifiesto fusionado inicial incorporaba permisos de medios de `open_filex`; se retiraron del APK final porque este flujo abre un PDF privado y utiliza el selector de imágenes del sistema. El APK final no declara READ_EXTERNAL_STORAGE ni READ_MEDIA_IMAGES/VIDEO/AUDIO. No se instaló.
