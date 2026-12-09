# Matriz de aceptación

> H1.2: seis rutas de autenticación verificadas manualmente por el estudiante desde Android físico; 401 autenticado y expiración reales siguen cubiertos sólo por pruebas simuladas.

Fuente: [rúbrica oficial](https://factura.ia3x.com/final/#rubrica), auditada 2026-11-26. Los puntos son del **módulo completo**, repetidos como referencia y no sumables por fila. H1 se implementó después de H0 y P01–P09 se validaron según la evidencia comunicada por el estudiante.

Pruebas automáticas siempre con mocks. «Manual» significa comprobación por el estudiante desde APK; la bitácora es la del portal académico, no un log local. Capturar fecha/hora, método/ruta, resultado y pantalla, ocultando credenciales y datos personales. Los comportamientos exclusivamente locales se demuestran con capturas/video, sin inventar entradas API.

| ID / requisito oficial | Módulo / puntos | Criterio de aceptación | Prueba requerida | Evidencia requerida en bitácora / presentación | Estado |
|---|---|---|---|---|---|
| A01 Registro | I / 3 | Crea usuario con campos requeridos; muestra validación/duplicado | Widget + repositorio mock 201/409/422; manual | POST /usuarios y pantalla de éxito | Aprobado H1.2; UX01 automatizado |
| A02 Login | I / 3 | Matrícula antes del login; token recibido sin Bearer después | Unitarias headers, 200/401; manual | POST /auth/login, luego llamada autenticada; token oculto | Aprobado H1.2; 401 real pendiente |
| A03 Recuperar clave | I / 3 | Muestra clave temporal y obliga cambio; no permite módulos antes | Mock reset/login; reinicio con marca obligatoria | POST /auth/reset y /auth/cambiar-clave; pantalla con secreto oculto | Aprobado H1.2 |
| A04 Cambio ordinario | I / 3 | Envía actual/nueva y mantiene UI consistente ante rechazo | Validación y mock éxito/error | POST /auth/cambiar-clave | Aprobado H1.2; rechazo real pendiente |
| A05 Persistencia | I / 3 | Reabrir conserva sesión válida sin pedir login | Almacén falso + integración de reinicio; manual físico | GET /auth/me y video de reapertura | Aprobado H1.2 |
| A06 Expiración | I / 3 | 401 de sesión limpia datos y vuelve al login una sola vez | Mocks 401 concurrentes, pila de navegación | 401 si ocurre manualmente; prueba simulada grabada sin forzar abuso | Simulado; expiración/401 reales pendientes |
| A07 Cierre de sesión | I / 3 | Invalida token y limpia local; no vuelve atrás a datos privados | Mock logout y sin red; widget | POST /auth/logout y pantalla login | Aprobado H1.2 |
| C01 Clientes lista/búsqueda | II / 3 | Lista paginada y búsqueda por campos admitidos | Mocks páginas, q y vacío | GET /clientes con parámetros | Búsqueda y listado físico aprobados; paginación no vacía real pendiente |
| C02 Clientes CRUD | II / 3 | Crear, editar, eliminar actualiza listado y maneja rechazo | Unitarias/widget 201/200/404/409/422 | POST /clientes, PUT/DELETE /clientes/{id} | CRUD físico aprobado; borrado de RNC existente y errores adicionales pendientes |
| C03 RNC | II / 3 | Botón consulta y completa datos; no pierde ceros; no encontrado claro | Mock string RNC, 200/404/429 | GET /rnc/{rnc} y formulario | GET con token HTTP 200 y autocompletado confirmados; errores reales pendientes |
| P01 Productos lista/búsqueda | II / 3 | Lista, busca, pagina y muestra precio/impuesto | Mock filtros/páginas/vacío | GET /productos | Búsqueda y listado físico aprobados; paginación no vacía real pendiente |
| P02 Productos CRUD | II / 3 | Crear/editar/eliminar respetando esquema | Mock 201/200/409/422 y widgets | POST /productos, PUT/DELETE /productos/{id} | Dos ciclos CRUD físicos aprobados; UX04 por 422 específico pendiente H7 |
| F01 Tipos 31/32 y selección | III / 4 | Elige tipo, cliente/productos, cantidades; 31 exige receptor | Widgets y modelos con fixtures | GET catálogos/clientes/productos; pantalla previa | E31/E32 comprobados físicamente |
| F02 Totales previos | III / 4 | Muestra cálculo autoritativo actualizado antes de confirmar | Mock calcular con tasas/errores; no emisión | POST /facturas/calcular | Cálculo E31/E32 aprobado físicamente |
| F03 GPS real | III / 4 | Captura ubicación del teléfono y bloquea sin permiso/GPS | Mocks denegación + manual en teléfono real | POST /facturas con ubicación real y pantalla de permiso, datos protegidos | GPS y confirmación aprobados físicamente; denegación simulada |
| F04 Emisión | III / 4 | Un toque produce una solicitud; muestra resultado 31 y 32 | Mock doble toque/timeout/502/503; manual limitado | POST /facturas, NCF/estado resultantes | Un POST por intento y HTTP 201 aprobados; E31 aceptada, E32 rechazada por DGII |
| F05 Seguimiento DGII | III / 4 | Consulta cada 3 s sin solapar hasta es_final; cancela al salir | Reloj falso, estados enviado/final y 429 | GET /facturas/{id}/estado y resultado final | Estados finales aceptado/rechazado aprobados; errores y 429 simulados |
| M01 Historial | IV / 3 | Más de una página accesible sin duplicación ni pérdida | Fixtures >50 registros, vacío y error | GET /facturas con pagina/por_pagina | Recuperación física aprobada; varias páginas solo con mocks |
| M02 Detalle | IV / 3 | Items, totales y estado de factura correcta | Mock detalle/404 + widget | GET /facturas/{id} | Detalle físico aprobado |
| M03 PDF | IV / 3 | Descarga autenticada y abre PDF válido en Android | Binario mock; manual con lector disponible/ausente | GET /facturas/{id}/pdf, PDF abierto | Descarga, apertura y compartir PDF aprobados físicamente |
| M04 Compartir | IV / 3 | Comparte enlace temporal sin token de sesión | Mock 201/410; share sheet manual | POST /facturas/{id}/compartir y destinatario de prueba elegido por usuario | Enlace y hoja aprobados físicamente; caducidad 410 pendiente |
| M05 Mapa | IV / 3 | Un marcador por factura con ubicación real, incluidas páginas posteriores | Fixtures varias páginas + inspección Android | GET /facturas y captura mapa | Ambos mapas aprobados físicamente; varias páginas pendientes |
| D01 Resumen | V / 2 | Total, ITBIS y cantidad coinciden con estadisticas | Mock cifras/ceros/error + widget | GET /estadisticas y resumen | Aprobado físicamente H5 |
| D02 Gráfico | V / 2 | Al menos un gráfico día/mes/tipo refleja API | Fixture serie + widget | Misma consulta estadisticas y gráfico visible | Aprobado físicamente H5 |
| I01 Foto de perfil | VI / 2 | Cámara/galería actualiza foto; cancelación no modifica perfil | Mock upload y prueba física permisos/Activity | POST /auth/me/foto y perfil actualizado | Aprobado físicamente H5 |
| I02 Foto adjunta | VI / 2 | Adjunta foto a factura, muestra resultado, respeta 6 MB y máximo 5 | Mock 201/409/413/429 + cámara física | POST/GET /facturas/{id}/adjuntos | Aprobado físicamente H5 |
| N01 Noticias | VII / 2 | Lista con foto (o alternativa visual si null), abre detalle | Mocks paginado/detalle/404 | GET /noticias y /noticias/{id} | Aprobado física y automáticamente H6 |
| V01 Videos | VII / 2 | Miniatura y reproducción funcional | Mock lista + manual reproducción | GET /videos y video reproduciéndose | Aprobado física y automáticamente H6 |
| Q01 Leer foro | VII / 2 | Preguntas y detalle con respuestas | Mock búsqueda/página/vacío | GET /foro/preguntas y /foro/preguntas/{id} | Aprobado física y automáticamente H6 |
| Q02 Preguntar/responder | VII / 2 | Valida formulario y publica contenido solicitado una vez | Mock escrituras/errores + manual autorizado | POST /foro/preguntas y /foro/preguntas/{id}/respuestas | Aprobado física y automáticamente H6 |
| UX01 Diseño e icono | VIII / 1 | Diseño consistente e icono con avatar/cara del estudiante | Inspección tamaños/contraste/icono en launcher | Video/capturas; no llamada específica | Horizontal, Contenido compacto e icono aprobados físicamente H7 |
| UX02 Carga/error/validación | VIII / 1 | Cada formulario/lista muestra estados claros y error del API | Widget loading/vacío/error, validación, 401/429/red | Evidencia de errores y recuperación sin secretos | H7 aprobado físicamente; regresiones automatizadas aprobadas |
| E01 Declaración académica | Transversal / penalización | Modalidad individual declarada antes del 5/12/2026 según aviso transcrito; confirmar disposición con profesor | Verificación manual por estudiante | Evidencia académica conservada fuera del repositorio; H0/H0.1 no publican en el foro | Pendiente estudiante |
| E02 APK y QR | Entrega / sin puntos separados | Enlace público descarga APK que instala en otro teléfono | Escaneo/descarga/instalación externa | QR en PDF y video/prueba instalación | Pendiente H9 |
| E03 Video y PDF | Entrega / sin puntos separados | Video muestra módulos y aporte; PDF contiene identidad/foto y 3 QR válidos | Revisión de enlaces y contenidos | Video + PDF, enlaces repositorio/APK/video | Pendiente H9 |
| E04 Defensa | Entrega / sin puntos separados | Explica código, decisiones, problemas y bitácora; asiste según horario | Ensayo y presentación presencial | Demostración y bitácora propia, no demo | Pendiente H9 |

## Aceptación propia de H0 (sin puntuación oficial independiente)

| ID | Criterio | Evidencia | Estado |
|---|---|---|---|
| H0-01 | Auditar entorno antes de escribir proyecto | Doctor, disco, SDK, emulador y GitHub en informe | Cumplido |
| H0-02 | Consultar fuentes y registrar incertidumbres | Requisitos, contratos, 59 fichas y cuatro alias PATCH | Cumplido |
| H0-03 | Base Android con identidad propuesta | main/app, Gradle/manifest y APK debug | Cumplido |
| H0-04 | Sin módulos futuros ni dependencias anticipadas | pubspec y árbol lib | Cumplido |
| H0-05 | analyze, test, build satisfactorios | Resultados en informe H0 | Cumplido |
| H0-06 | Documentación y plan H0–H9 completos | README y documentos vinculados | Cumplido |
| H0-07 | Sin commit/push/mutaciones API | Estado Git final; operaciones de investigación solo públicas | Cumplido |
| H0-08 | No perder trabajo ni alterar remoto existente | Directorio inicialmente vacío; remoto público vacío sin cambios | Cumplido |

La evaluación documental de dependencias no equivale a compilar plugins futuros. Los contratos incompletos y las comprobaciones físicas pendientes no se presentan como funcionalidad ya implementada.

Actualización H2.E: los catálogos de provincias, municipios (solo `provincia=010000`), tasas ITBIS, unidades y bien/servicio tienen estructura observada por el estudiante y pruebas automatizadas del parser y los formularios. P03 (provincia/municipio) y P08 (tasa/unidad/bien o servicio) siguen pendientes de comprobación visual con el APK corregido; no se han creado clientes ni productos reales.

Actualización H2.2: el párrafo H2.E anterior es histórico. El estudiante validó físicamente los desplegables y el cambio de provincia en P03/P08, además de P01–P12 de la secuencia H2.1. UX03 (overflow de 20 píxeles en horizontal tras borrar cliente) y UX04 (el HTTP 422 comunica `error`/`codigo`, pero la UI muestra un aviso genérico) quedan pendientes de H7. Se conservan UX02, N5 y B9. La evidencia física no reemplaza las pruebas automatizadas ni certifica escenarios no ejecutados.

Actualización H1.2: los criterios H0-07/H0-08 describen el cierre histórico de H0. La validación manual P01–P09 se atribuye a la evidencia comunicada por el estudiante; no implica puntos ya obtenidos. UX02, N5 y revisión visual de autenticación se difieren a H7. La discrepancia foro/mandato y su procedencia se documentan en REQUIREMENTS.md.

Actualización H3.B: F04 permite crear una segunda factura en la misma sesión mediante «Nueva factura» después de una emisión confirmada y sin marcador pendiente. La recuperación conserva el UID ante 401 o respuesta no documentada; 422/429 documentados son rechazos confirmados. F05 conserva seguimiento y permite reintentar exclusivamente la limpieza local tras recuperar una factura. La validación física H3.1 sigue pendiente y requiere autorización separada antes de cada emisión real.

Actualización H4: M01–M05 están implementados localmente con mocks. H4.1 debe comenzar recuperando la E32 existente y comprobar detalle, estado final, motivo, PDF y ubicación sin emitir otra factura. No se atribuye aceptación física ni cierre de H3.C hasta observarla en el teléfono.

Actualización H4.1/H4.B: la instrucción H4 anterior era el protocolo previo. El estudiante recuperó la E32 y confirmó físicamente historial, detalle, estado DGII final con motivo y sin polling, PDF abierto/compartido y ambos mapas. H3.C queda validado para esa factura. H4-LINK-01 continúa pendiente: dos POST HTTP 201 de enlace temporal por reintento manual y sin hoja de compartir confirmada. H4.B añade diagnóstico sanitizado y bloqueo ante resultado incierto; no se atribuye aprobación física al enlace temporal.

Actualización de cierre físico H3: las filas F01–F05 anteriores son históricas. Quedan aprobados en teléfono cálculo E31/E32, GPS y confirmación, un POST máximo por intento, recepción HTTP 201, seguimiento y estados finales aceptado (E31) y rechazado (E32), campos opcionales y ausencia de reenvío automático. E32 no obtuvo aceptación DGII: dos emisiones recibidas terminaron con «Respuesta vacía (HTTP: 500)». No se demuestra defecto del payload ni se autoriza tercera E32; la aceptación fiscal E32 queda bloqueada por comportamiento externo de TesteCF/DGII. En H7 queda corregir solo la clasificación del diagnóstico H4 de la ruta de cálculo; no hubo solicitud adicional ni afecta funcionalidad. No se atribuyen puntos oficiales obtenidos.

Actualización H5 local: D01/D02 (resumen y gráfico de la serie por_dia), I01 (foto de perfil) y adjunto de factura se implementaron con mocks. H5.1 física aprobó estadísticas y gráfico, foto de perfil POST 201 y adjunto E31 POST 201/GET cantidad=1. El problema horizontal queda para H7. No se atribuyen puntos oficiales.
