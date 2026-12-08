# H4 — Historial, detalle, PDF, compartir y mapa

Fecha: 6 de diciembre de 2026. Rama `main`; trabajo local sobre H3/H3.B/H3.C sin staging ni publicación. Este hito no realizó solicitudes autenticadas, emisiones ni cambios de facturas reales.

## Contratos y decisiones

Se contrastaron el mandato académico, `API_CONTRACTS.md`, `API_ENDPOINTS.md` y la OpenAPI 1.5.0 local con las respuestas físicas H3.C. GET `/facturas` solo documenta `tipo_ecf`, `pagina` y `por_pagina`; la búsqueda textual se limita explícitamente a las páginas cargadas. GET detalle entrega `factura` y puede actualizar su estado DGII en el servidor. El estado final observado en E32 admite `track_id` y `consultado_en` ausentes. El historial no hace polling automático de estados finales; «Consultar estado DGII» inicia una lectura explícita.

La descarga privada de `/facturas/{id}/pdf` usa el token dentro de `SessionController`, con ruta oficial, sin redirecciones, `application/pdf` y tamaño máximo local de 20 MiB. El repositorio comprueba cabecera `%PDF-` y marcador `%%EOF` antes de abrir o compartir. La apertura guarda un archivo genérico en caché privada de la app. El PDF puede compartirse como archivo tras descarga autenticada. El enlace público temporal se solicita solo al pulsar la acción, con 24 horas documentadas. El parser local conserva su restricción HTTPS, host oficial y ruta `/archivos/{token}`; la forma real del enlace aún no está confirmada. Nunca se adjunta el token de sesión a ese enlace.

El mapa usa exclusivamente `ubicacion.latitud/longitud` del servidor, con validación de números finitos y rango. El detalle muestra un marcador y el mapa general recorre todas las páginas para presentar las ubicaciones válidas, sin asumir páginas de tamaño fijo ni duplicar IDs. No solicita GPS actual. La atribución OpenStreetMap permanece visible. La versión resuelta de `flutter_map` (8.4.0) usa por defecto caché persistente para `NetworkTileProvider`; su código fuente aplica cabeceras de frescura y una reserva de siete días. Se mantiene el `userAgentPackageName` de la app y no se implementa descarga masiva. `flutter_map_tile_caching` no se incorporó porque su dependencia de `latlong2 <0.10.0` no resuelve con `latlong2 0.10.1`. Ambos mapas funcionaron en H4.1.

## Implementación local

- `invoice_history_repository.dart`: lista paginada, filtro oficial, detalle, estado, PDF y enlace. Se conservan campos ausentes como no disponibles sin inventar datos.
- `invoice_history_page.dart`: navegación con «Nueva factura», carga, vacío, actualización, error, espera 429, búsqueda local, detalle y acciones. Los estados DGII usan icono, texto y color; los importes se presentan con dos decimales. Respuestas tardías de otra sesión se descartan.
- `private_api.dart`, `session_controller.dart`, `api_client.dart`: transporte binario privado con el mismo token y cancelación de generación que JSON.
- `h4_contract_diagnostics.dart`: solo forma, conteos y presencia de campos en debug; no registra NCF, UID, coordenadas, importes, personas, token ni cuerpos.
- `test/h4/` y `test/auth/api_client_test.dart`: fakes para lista, filtros, E32 rechazada, coordenadas, PDF, enlace y sesión.

El control de emisión H3, UID persistente y recuperación incierta no se modificó. La E32 anterior se recuperó por el historial; no se reemitió.

## Validación

`dart format lib test`: 46 archivos; los cambios posteriores también se formatearon. `flutter analyze`: sin incidencias. Pruebas H4 y cliente PDF: 19/19 aprobadas inicialmente; se añadieron dos pruebas de interfaz de mapa y 429. La prueba 429 detectó un temporizador activo al cerrar la pantalla; se corrigió su cancelación. Suite completa final: 160/160 aprobadas. La navegación H4 desplazó el botón de emisión fuera del área visible de una prueba H3; se ajustó el desplazamiento de esa prueba y se repitió la suite completa con éxito. `git diff --check`: sin errores. La revisión automática agotó inicialmente el plazo de aprobación de Flutter; el usuario autorizó explícitamente la validación y se ejecutó a través de la revisión normal. Espacio antes del primer build: 36.66 GiB; antes del build final: 35.84 GiB.

APK debug H4 original: `build/app/outputs/flutter-apk/app-debug.apk`, 190,489,624 bytes (181.67 MiB), identificador Android `com.dmeshell.facturard`, minSdk 24, targetSdk 36. SHA-256 histórico: `18E291E1731293096205B2837D638A5EB8C937FDA35DC6698DBAB2665E1E351A`. El build instaló automáticamente Android SDK Platform 34 como dependencia de compilación. El estudiante instaló y validó ese APK en H4.1. H4.B generará otro hash.

## Protocolo manual H4.1

1. Instalar manualmente el APK H4 sin borrar datos de la aplicación.
2. Abrir Historial y recuperar **la E32 ya existente**; no crear otra factura.
3. Abrir detalle, confirmar tipo/NCF/fecha/total y consultar el estado final.
4. Visualizar el motivo de rechazo sanitizado, sin mostrar datos privados en evidencia pública.
5. Descargar y abrir el PDF autenticado; comprobar lector disponible, contenido y QR sin compartir el documento privado inadvertidamente.
6. Verificar el marcador con la ubicación guardada por el servidor; si falta, comprobar el estado «Ubicación registrada no disponible».
7. Revisar filtros, paginación y búsqueda local con las facturas disponibles.
8. Crear y compartir un enlace temporal solo con autorización explícita del estudiante y un destinatario de prueba; comprobar expiración 410 posteriormente, sin publicar la URL.

## Resultado físico H4.1 comunicado por el estudiante

- GET `/facturas` HTTP 200 recuperó una factura anterior. GET detalle HTTP 200 devolvió ubicación y estado. GET estado HTTP 200 confirmó rechazo final, motivo presente y ausencia permitida de `track_id` y `consultado_en`.
- H3.C quedó aprobado físicamente para esta E32: rechazo final con motivo, sin «Seguimiento pendiente» ni polling automático. Las consultas repetidas fueron pulsaciones manuales.
- El mapa general mostró un marcador para una factura; el mapa del detalle funcionó.
- GET PDF HTTP 200, apertura y compartir PDF mostraron correctamente las interfaces Android.
- H4-LINK-01: dos pulsaciones manuales de «Compartir enlace temporal» produjeron dos POST HTTP 201 con `ok=true`. La app mostró «No se pudo completar la consulta. Reintenta.» después del primero. No se observó el cuerpo sanitizado ni se confirmó la hoja de compartir; **el enlace temporal no está aprobado**.

## Corrección H4.B y observación controlada pendiente

El mensaje observado ubica el fallo antes de `share_plus`, en la entrega o interpretación del cuerpo de respuesta; no permite identificar el campo concreto. La OpenAPI local 1.5.0 describe `url`, `expira`, `horas`, `whatsapp_url` y `mailto_url`, pero no fija el host ni la forma exacta de la URL. La consulta pública de OpenAPI desde este entorno falló; no se cambió el parser por suposición. El APK H4.B diagnostica solo campos permitidos, tipos, presencia y etapas ASCII: HTTP recibido, JSON aceptado, contrato, URL y hoja de compartir. Incluye presencia/tipo de `enlace` y `expiracion` como posibles nombres alternativos **solo para diagnóstico**, sin aceptar esos campos en el parser. No registra valores, tokens, IDs, NCF, UID, coordenadas ni cuerpo completo.

Un resultado HTTP aceptado cuyo cuerpo no se puede interpretar ahora se presenta como incierto y bloquea otro POST desde la misma pantalla. El botón muestra carga y se deshabilita durante la operación. Si hay un enlace válido y falla `share_plus`, la app lo conserva únicamente en memoria y permite reabrir la hoja sin otro POST. Los errores de la acción tienen mensajes propios. La consulta manual de un rechazo final sin cambio muestra confirmación visible; E32 indica «Consumidor final». El e-NCF queda en una línea con desplazamiento horizontal en detalle, y cada línea usa campos legibles de cantidad, precio, descuento, ITBIS y total.

### Validación H4.B (7 de diciembre de 2026)

Se verificó RED/GREEN con mocks para doble toque, HTTP 201 interpretable e ilegible, URL inválida, fallo posterior de `share_plus`, confirmación de estado DGII final sin cambio ni polling, E32, ancho reducido/horizontal, cambio de sesión y diagnósticos sanitizados. `dart format lib test`: 46 archivos, cero cambios pendientes. `flutter analyze`: sin incidencias. `flutter test`: **172/172** aprobadas. `git diff --check`: código 0, solo avisos de normalización CRLF/LF. No se hizo ninguna llamada autenticada al API real ni se creó otro enlace o factura.

Antes del build final había **37.87 GiB** libres y después **37.57 GiB**. APK debug H4.B: `build/app/outputs/flutter-apk/app-debug.apk`, 190,489,624 bytes (181.67 MiB), identificador `com.dmeshell.facturard`, minSdk 24, targetSdk 36. SHA-256 **`C502601E553EDC62AA407ED55B68C67F2E66DF09E5E5DCCCEFE016B0FFA71CA3`**. No se instaló automáticamente, ni hubo staging, commit o push.

Observación controlada pendiente: instalar el APK diagnóstico H4.B sin borrar datos, abrir la E32 existente y pulsar **una sola vez** «Compartir enlace temporal». Registrar únicamente las líneas debug H4 sanitizadas con nombres y tipos de campos y la última etapa alcanzada. No copiar el valor del enlace ni repetir el POST; comunicar el resultado para decidir si el parser requiere un cambio respaldado por evidencia.

## Pendientes

La forma real del enlace temporal, su apertura y caducidad 410 siguen sin validar. También faltan escenarios de varias páginas y la forma completa de `Factura`. Las emisiones aceptadas pendientes de H3.1 no se consideran completadas. UX02–UX06, N5 y B9 siguen para H7. No se inició H5.

## H4.C — Corrección local del enlace (7 de diciembre de 2026)

La observación física de H4.B confirmó un solo POST nuevo HTTP 201, `ok` boolean, `url` y `expira` string, `horas` number, `whatsapp_url` y `mailto_url` string. El JSON fue aceptado y el diagnóstico llegó a `url_invalida`, antes de invocar `share_plus`; el bloqueo evitó otro POST en esa comprobación. La causa fue el prefijo local `/archivos/`: el enlace decodificado usa el prefijo oficial `/apix/archivos/`. Las barras `\/` de la representación JSON se convierten en `/` al decodificar. No se publica el enlace, su segmento opaco ni datos de la factura.

Se cambió únicamente el prefijo aceptado. El validador exige HTTPS, autoridad exacta sin puerto ni userinfo, ruta con un solo segmento opaco no vacío, y rechaza espacios, controles, backslash, traversal, query y fragmento. Se conservan el enlace válido solo en memoria, la reapertura de `share_plus` sin otro POST y el bloqueo de respuestas inciertas. `whatsapp_url` y `mailto_url` no intervienen en el flujo general ni se abren. La apertura física de la hoja de compartir del enlace temporal sigue pendiente; la observación no la confirmó. La caducidad 410 tampoco se ha comprobado. No se hicieron llamadas autenticadas ni se generó otro enlace o factura durante H4.C.

Validación H4.C: `dart format lib test` (46 archivos), `flutter analyze` sin incidencias, `flutter test` **173/173** y `git diff --check` sin errores (solo avisos CRLF/LF). Espacio previo al build: **37.84 GiB**, superior al mínimo de 8 GiB. APK debug local: `build/app/outputs/flutter-apk/app-debug.apk`, 190,489,624 bytes (181.67 MiB), SHA-256 **`79DC344C238BDC4542DFF98E68E0BB02C8800D93F21488ED1A23E6179D5D02D0`**. No se instaló ni se hizo staging, commit o push. La hoja de compartir del enlace real sigue pendiente de validación física.

### Cierre físico H4.C

El estudiante confirmó un POST HTTP 201. El diagnóstico avanzó por `http_recibido`, `cuerpo_json_aceptado`, `cuerpo_http_aceptado`, `contrato_parseado`, `url_valida`, `hoja_compartir_invocada` y `hoja_compartir_abierta`. La hoja nativa mostró el enlace HTTPS. Tras cerrarla, «Abrir hoja de compartir otra vez» la abrió desde memoria; el portal mostró exactamente un POST nuevo. El enlace no fue enviado. **H4-LINK-01 queda aprobado físicamente.** La corrección H4.C resolvió el prefijo real `/apix/archivos/` y confirmó la protección contra POST duplicado.

El mapa general muestra un marcador porque actualmente existe una sola factura. La paginación con varias páginas carece de evidencia física por falta de facturas suficientes; no se crearán facturas únicamente para probarla. H3 todavía no tiene una emisión aceptada por DGII: la E32 existente permanece rechazada. La caducidad 410 del enlace y las emisiones aceptadas siguen pendientes. Las menciones anteriores a la hoja de compartir pendiente reflejan el estado previo a este cierre.

Actualización física posterior H3: una E31 fue aceptada por DGII tras cálculo válido, emisión HTTP 201 y consulta de estado final. Una nueva E32 fue recibida con HTTP 201 y rechazada finalmente con el mismo mensaje de la E32 anterior; no se autoriza una tercera E32. Por tanto, la frase anterior sobre ausencia de emisión aceptada es histórica. El diagnóstico H4 clasifica incorrectamente la ruta de cálculo como detalle de factura; se difiere a H7 y no implica una solicitud adicional ni un fallo funcional.
