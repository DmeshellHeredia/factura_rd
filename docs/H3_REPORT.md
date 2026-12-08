# H3 — Implementación local de emisión electrónica

Fecha: 2 de diciembre de 2026 (America/Santo_Domingo). Rama `main`, base `ad2823815b370826ec02659b944e38ee2be1eb94`. Implementación local sin sesión real ni emisiones contra TesteCF. No se ha iniciado H4 ni publicado este trabajo.

## Alcance y criterios F01–F05

| Criterio | Implementación local | Pendiente físico |
|---|---|---|
| F01 | Tipo 31/32, cliente paginado, productos activos paginados, cantidades/descuentos decimales y línea manual con catálogos. Para 31, la UI exige RNC de 9 u 11 dígitos y razón social en el cliente. | Clientes y productos reales, receptor de 31 y reglas de 32. |
| F02 | POST `/facturas/calcular` mediante `PrivateApi`; muestra subtotal, descuentos, gravados 18/16, exento, ITBIS 18/16/total, total, avisos y `valida_para_emitir`. Ediciones invalidan el cálculo y descartan respuestas tardías. | Forma y reglas numéricas del cálculo real. |
| F03 | `geolocator` obtiene una posición actual solo tras confirmación; permisos foreground Android, servicio/denegación/denegación permanente/timeout/no disponible/coordenadas inválidas bloquean emisión. | Permisos y GPS del teléfono. |
| F04 | Diálogo de confirmación, un POST como máximo por intento, UID aleatorio persistido antes de transmitir y bloqueo tras 201 o resultado incierto. 201 `enviado` no se interpreta como aceptación DGII. | Solo emisiones reales autorizadas por separado. |
| F05 | GET `/facturas/{id}/estado` cada 3 s desde `enviado`, una consulta a la vez, pausa por pestaña, segundo plano, logout y 429; reanudación manual tras error. | Estado DGII real y tiempos en teléfono. |

La pantalla de Facturas se añadió como cuarto destino autenticado. El borrador permanece en memoria al visitar Clientes o Productos mediante `IndexedStack`. Se omiten historial completo, PDF, mapa, compartir, dashboard, fotos, comunidad y otros extras.

## Fuentes y contratos

Se contrastaron [mandato](https://factura.ia3x.com/final/), [Swagger](https://factura.ia3x.com/apix/docs/) y [OpenAPI 1.5.0](https://factura.ia3x.com/apix/docs/openapi.yaml) mediante GET públicos, sin autenticación. La copia local ignorada de OpenAPI (66 357 bytes) coincidió por SHA-256 con la pública: `E198B050B253E1E3C981B3066AE8A78957E3310AA56C0C03FB1AE37796BED738`. La muestra pública se inspeccionó solo como referencia; no se copió código ni su ubicación fija. Se conservaron los documentos de H1/H2 y la discrepancia académica foro/mandato.

`FacturaNueva` exige tipo/items/latitud/longitud; tipo 31 exige receptor, que puede completarse con `cliente_id`. `Item` admite `producto_id` o descripción/precio, cantidad numérica, descuento y tasas 18/16/0. El servidor decide RFCE, validez, totales, reglas de redondeo y aceptación del receptor. Los controles locales de números finitos y cantidad positiva no se presentan como mínimos oficiales. Se reutiliza el token de `SessionController`, sin Bearer ni una copia en el módulo.

## Arquitectura, GPS y privacidad

`features/invoices/` contiene modelos de payload/respuesta, repositorio, controlador, adaptador de ubicación, almacenamiento mínimo y pantalla. `InvoiceLocation` y `UncertainEmissionStore` se inyectan en pruebas. `geolocator` 14.1.2 se resolvió por `flutter pub get` con Flutter 3.47.7/Dart 3.13.5 y compileSdk 36. Android declara solo `ACCESS_COARSE_LOCATION` y `ACCESS_FINE_LOCATION`; no hay permiso ni captura en segundo plano.

El diagnóstico H3 solo corre en debug. Registra método, ruta parametrizada, HTTP, nombres/tipos de campos, cantidad de líneas, presencia/tipo de totales y GPS, pertenencia del estado DGII al conjunto documentado y motivos estructurales. No registra valores de token, matrícula, RNC, IDs, UID, NCF, track ID, coordenadas, importes, cuerpos ni headers. Las pruebas comprueban que valores sensibles sintéticos no aparecen. El almacenamiento seguro guarda solo un UID aleatorio, sin datos de factura ni GPS.

## Duplicados, incertidumbre y seguimiento

El controlador obtiene GPS fresco después de confirmar, guarda el UID antes del POST y no realiza retries. Timeout, desconexión, cancelación, 502/503 o una respuesta 2xx ilegible conservan el UID y bloquean nuevo POST. Una lectura paginada de GET `/facturas` busca coincidencia exacta de UID y GET `/facturas/{id}` la confirma. Una búsqueda sin coincidencia no autoriza reemitir: el listado puede cambiar y la semántica real de UID no está garantizada. Una escritura fallida del almacén impide el POST. Solo los rechazos HTTP 422 y 429 documentados liberan el intento. Un 401 puede invalidar la sesión antes de completar el manejo de la respuesta; el UID se conserva por propietario. No se muestra error crudo del servidor.

El polling no superpone consultas y respeta `Retry-After` en 429. Al ocultar la pestaña o pasar a segundo plano se cancela el timer; una consulta ya enviada puede terminar y no se inicia una nueva mientras esté pendiente. Al logout `SessionController` cancela solicitudes privadas y el controlador descarta resultados de otra generación. Un error de consulta no transforma la factura en rechazada ni provoca otra emisión.

## Verificación local

Las pruebas automatizadas usan exclusivamente fakes de API, ubicación, almacenamiento y reloj; no hay llamadas autenticadas reales. Se ejecutaron pruebas unitarias de payload, respuestas, cálculo (tasas 18/16/0), incertidumbre, recuperación, permisos simulados, 429 y polling, y pruebas de interfaz de selección, formulario pequeño, invalidación y confirmación. Sobre el código final: `dart format lib test` terminó, `flutter analyze` no halló problemas, `flutter test` aprobó **128/128 en una sola ejecución**, y `git diff --check` no señaló errores. La primera prueba de interfaz detectó un desbordamiento en el selector paginado; se corrigió y pasó en la suite final.

El APK debug se recompiló tras la última modificación con `--dart-define-from-file=config/local.dev.json`, sin instalarlo. Datos observados:

| Campo | Resultado |
|---|---|
| Ruta | `build/app/outputs/flutter-apk/app-debug.apk` (ignorado por Git) |
| Tamaño | 190 459 134 bytes (181.64 MiB) |
| SHA-256 | `52D32442AF6A40A9619787D2943F6BDBA03787B22B95B0781E5DC3FCEA40E6A2` |
| Fecha local | 2026-12-02 22:43:34 |
| Application ID | `com.dmeshell.facturard` (confirmado con `aapt`) |
| Permisos relevantes | Internet, ubicación coarse y fine; sin permiso de ubicación en segundo plano |

Espacio en C: al inicio: aproximadamente 16.24 GiB; antes de la compilación final: 16.06 GiB; inmediatamente después: 16.06 GiB. Se respetó el mínimo de 8 GiB antes de compilar. Una comprobación posterior a las 22:52 mostró **2.62 GiB libres**. La causa de esa caída posterior no se estableció; el directorio `build` del proyecto ocupa 2.03 GiB, Gradle local 6.97 GiB y Temp local 5.06 GiB al medirlos, sin base previa para atribuirles la diferencia. No se eliminó ningún archivo ni se intentó otra compilación. Antes de recompilar en un hito futuro debe restaurarse el mínimo de 8 GiB con autorización específica si requiere limpieza. El build mostró advertencias de herramientas SDK/Java y API obsoleta de `geolocator_android`, sin errores.

Archivos creados: `lib/features/invoices/{invoice_models,invoice_repository,invoice_controller,invoice_location,uncertain_emission_store,invoice_page}.dart`, `lib/core/api/h3_contract_diagnostics.dart`, `test/h3/` y este informe. Modificados: `lib/core/api/api_client.dart`, `lib/features/auth/auth_pages.dart`, `test/auth/api_client_test.dart`, `pubspec.yaml`, `pubspec.lock`, `android/app/src/main/AndroidManifest.xml`, README y los seis documentos de contratos, arquitectura, aceptación, plan y dependencias requeridos.

## Protocolo físico H3.1 (manual, pendiente)

1. Instalar manualmente el APK debug sin borrar datos de la app.
2. Crear los clientes de prueba necesarios y productos activos; conservar datos que se usarán en H4/H5.
3. Comprobar formularios 31/32, búsqueda paginada, cantidades y descuentos.
4. Calcular ambos tipos sin emitir y comparar con el servidor.
5. Comprobar GPS real, permiso denegado y servicio desactivado; revisar confirmación y diagnóstico sanitizado, sin compartir valores privados.
6. Solicitar autorización específica para una sola emisión 31; después consultar y documentar estado DGII.
7. Solicitar autorización específica para una sola emisión 32; después consultar y documentar estado DGII.
8. Verificar bitácora y mapa del portal académico; conservar las facturas válidas para H4/H5. No forzar errores mediante emisiones adicionales.

TesteCF es un entorno académico sin validez fiscal. Este protocolo no se ejecutó automáticamente.

## Limitaciones y pendientes

No se han validado respuesta real `Calculo`/`Factura`, disponibilidad de UID en listados, semántica de idempotencia, RFCE de 32, reglas de receptor por monto, redondeos, límites de descuento, permisos/GPS físicos ni respuesta DGII. El schema `Factura` no declara propiedades required: el cliente exige identificadores y campos suficientes para confirmar una emisión; ante omisiones conserva estado incierto. Un UID pendiente puede permanecer bloqueado si no aparece en lecturas; resolverlo requiere comprobación manual, nunca una repetición ciega. La mejora transversal de feedback UX04 y UX02, UX03, N5 y B9 permanecen en H7.

No se hizo staging, commit, push, instalación, limpieza de archivos ni operaciones autenticadas contra el API real. La identidad efectiva Git de autor y committer se comprobó de forma sanitizada como noreply; no se cambió configuración ni se reescribió historial.

## Actualización H3.B — 3 de diciembre de 2026

El informe H3 original conserva las mediciones y pruebas históricas del 2 de diciembre. Las correcciones actuales, sus resultados y el protocolo físico vigente se registran en [H3_B_REPORT.md](H3_B_REPORT.md). «Nueva factura» permite iniciar otro borrador tras una recepción confirmada, sin confundirla con aceptación DGII. El marcador pendiente está asociado al ID estable de usuario; el formato antiguo sin propietario se conserva para intervención manual. La recuperación de un resultado incierto nunca reenvía el POST. La unidad de `descuento` sigue sin confirmación oficial y la UI ya no declara RD$.

## Cierre físico H3 — evidencia comunicada por el estudiante

- E31: cálculo HTTP 200 válido y sin avisos; un solo POST de emisión HTTP 201 con cliente, ubicación real, identificador de prevención de duplicados y línea manual. La consulta de estado HTTP 200 terminó con aceptación DGII. Los campos opcionales de seguimiento estaban presentes.
- E32: cálculo HTTP 200 válido para emitir, consumidor final sin cliente seleccionado; subtotal RD$200.00, ITBIS RD$36.00 y total RD$236.00. Un solo POST de emisión HTTP 201 con ubicación real, identificador de prevención de duplicados y línea manual. La consulta HTTP 200 terminó en rechazo DGII con «Respuesta vacía (HTTP: 500)»; los campos opcionales de seguimiento estaban ausentes. La E32 anterior también fue recibida con HTTP 201 y rechazada posteriormente con el mismo mensaje.

Quedan aprobados físicamente cálculo E31/E32, GPS y confirmación, máximo un POST por intento, recepción HTTP 201, seguimiento, estados finales aceptado/rechazado, manejo de campos opcionales y ausencia de reenvío automático. La evidencia no demuestra un defecto concreto del payload. La aceptación E32 está bloqueada por comportamiento externo de TesteCF/DGII; **no se autoriza una tercera emisión E32**. La clasificación incorrecta del diagnóstico H4 para la ruta de cálculo queda pendiente de H7; no representó una solicitud adicional ni afecta la función.
