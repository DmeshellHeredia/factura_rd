# H3.B — Correcciones de auditoría y preparación física

Fecha: 3 de diciembre de 2026. Rama `main`; base `ad2823815b370826ec02659b944e38ee2be1eb94`. Trabajo local, sin staging ni publicación. No se realizó ninguna operación autenticada contra el API real ni se emitió factura.

## Matriz de hallazgos

| Hallazgo | Resultado local y referencia | Pendiente físico o conservador |
|---|---|---|
| A1, dos facturas | `invoice_controller.dart` y `invoice_page.dart`: «Nueva factura» restablece borrador, cálculo y cliente; cancela seguimiento anterior, exige recepción confirmada y ausencia de marcador. | Estado DGII previo puede seguir pendiente; la UI avisa antes de dejar su seguimiento. H4 tendrá historial. |
| A2, emisión incierta | `invoice_controller.dart`: estados explícitos para fallo local, rechazo, incertidumbre, recuperación, almacén inaccesible y limpieza fallida; lectura reintentable. | Una búsqueda sin coincidencia jamás desbloquea. Si el contrato no permite resolver, consultar al responsable académico; no borrar datos ni reenviar. |
| A3, HTTP conservador | `invoice_repository.dart`, `api_failure.dart` y `api_client.dart`: solo 422/429 documentados liberan; 401, HTTP inesperados, 3xx, 5xx y 2xx incompleto conservan UID. Las redirecciones del cliente HTTP siguen deshabilitadas. | Confirmar respuestas reales en H3.1 sin provocarlas deliberadamente. |
| A4, aislamiento | `uncertain_emission_store.dart`, `auth_pages.dart`: clave cifrada v2 por ID estable autenticado; clear exige propietario y UID exactos. El marcador v1 sin dueño no se asigna ni elimina. | El v1 requiere verificación e intervención manual. |
| M1, confirmación | `invoice_controller.dart`, `invoice_page.dart`: ticket del borrador/cálculo vigente; controles de edición bloqueados hasta terminar GPS y POST; revisión y sesión verificadas antes de transmitir. | Verificar formulario y permisos físicos. |
| M2, paginación | `invoice_repository.dart`: cantidad acumulada real, total y página consistentes, límite de ciclos, detección de IDs repetidos y coincidencias ambiguas; GET detalle verifica UID. | La ausencia de UID en el listado real bloqueará conservadoramente. |
| M3, pruebas | `test/h3/`: casos de HTTP, páginas cortas/repetidas, almacenamiento por usuario, GPS con cambio de sesión, dos facturas y limpieza fallida. | Sesión física y contratos reales siguen para H3.1. |
| M4, 401 | `H3_REPORT.md`, `API_CONTRACTS.md`: 401 puede invalidar sesión antes del manejo de la respuesta y nunca libera el UID. | 401 real no observado. |
| B1, diagnóstico | `h3_contract_diagnostics.dart`: tipos/presencia de UID, tipo, envio_dgii e items; faltantes y motivo estructural; sin valores privados. Solo debug. | Inspeccionar logs sanitizados de H3.1. |
| B2, clear tras recuperar | `invoice_controller.dart`: conserva factura identificada, seguimiento y bloqueo; botón para reintentar solo clear, sin POST. | Fallos del almacén persistentes requieren intervención. |
| B3, diálogos | `invoice_page.dart`: diálogos privados se cierran al invalidarse/cambiar generación de sesión. | Comprobar en teléfono. |
| B4, descuentos | `invoice_page.dart`: etiqueta neutra. OpenAPI define número sin unidad. | Comparar dos respuestas de `/facturas/calcular` sin emitir. |
| B5, fixtures | `test/h3/`: envio_dgii documentado y cantidad_items coherente con items sintéticos. | No equivalen a respuestas reales. |
| B6, polling | `invoice_controller.dart`: conserva emisión, evita consultas solapadas, respeta Retry-After y permite «Continuar seguimiento»; consulta fallida no significa rechazo DGII. | Observar tiempos reales sin reemitir. |

## Recuperación y privacidad

El UID se escribe antes del POST. Un fallo de GPS o validación local anterior al envío no transmite. Un fallo al escribir el almacén bloquea hasta releerlo, porque no se presupone que una operación de escritura fallida no haya persistido. Si cambia la sesión antes de iniciar POST, se intenta limpiar el UID exacto del usuario original; cualquier fallo de limpieza conserva el bloqueo. Después de iniciar POST solo los rechazos 422 y 429 documentados permiten retirar el marcador. Una recuperación debe completar páginas, obtener una única coincidencia exacta y confirmar el UID en detalle. La falta de coincidencia, la ambigüedad, una página incompleta o un error de lectura mantienen el bloqueo. El formato v1 anterior no contiene dueño verificable y permanece sin migración automática.

El almacenamiento guarda exclusivamente un mapa cifrado de ID estable a UID aleatorio; no contiene GPS, importes, nombres, RNC, matrícula, token ni payload. Los diálogos privados se cierran cuando cambia la sesión. El diagnóstico de contratos solo se activa en debug y registra tipos, conteos y pertenencia a enumeraciones públicas.

## Validación local

`dart format lib test` completó sobre 41 archivos; `flutter analyze` terminó sin incidencias; `flutter test --reporter compact` aprobó **144/144** en una sola ejecución sobre el código final. Se probaron clasificación HTTP de POST, paginación corta/repetida/ambigua, aislamiento de marcadores, fallos de lectura/escritura/limpieza, cambios de sesión durante GPS/POST/recuperación, dos facturas consecutivas, confirmación inmutable y cierre de selector privado. Todas las pruebas usan mocks. `git diff --check` salió 0, con avisos no bloqueantes de normalización CRLF/LF. No se instaló el APK.

El APK debug final se compiló con `flutter build apk --debug --dart-define-from-file=config/local.dev.json`, después de comprobar **14.98 GiB** libres (mínimo 8 GiB). Archivo: `build/app/outputs/flutter-apk/app-debug.apk`, 190 459 134 bytes (181.64 MiB), fecha local 2026-12-03 21:35:55, SHA-256 `1DCB65CE31B0255B48E775FC488CAB2101577A6C44A6287732E0FC59528E640B`. `aapt` confirmó `com.dmeshell.facturard`, minSdk 24, targetSdk 36, permisos Internet y ubicación coarse/fine; sin permiso de ubicación en segundo plano. Espacio libre posterior: **14.98 GiB**. La compilación mostró advertencias Java/SDK no fatales.

La limpieza separada autorizada desinstaló **solo** `system-images;android-37.2;google_apis_playstore_ps16k;x86_64` y `system-images;android-35;google_apis_playstore;x86_64` mediante Android SDK Manager oficial, tras verificar identificadores, AVDs y procesos. El AVD existente usa Android 34. Espacio libre antes: 4.70 GiB; después: 15.00 GiB; recuperado aproximadamente **10.30 GiB**. No se borraron carpetas del SDK manualmente ni se tocaron otros componentes.

Git al cierre: `main`, HEAD y `origin/main` en `ad2823815b370826ec02659b944e38ee2be1eb94`; worktree con cambios H3 locales y nuevo informe, sin staging, commit ni push.

## Protocolo físico H3.1 actualizado (solo para el estudiante)

1. Instalar manualmente el APK actualizado conservando datos.
2. Crear los clientes y productos necesarios para las facturas válidas.
3. Comprobar selección, cantidades y formularios 31/32.
4. Calcular 31 y 32 sin emitir. Comparar un descuento 0 con uno distinto de 0 en `/facturas/calcular` para confirmar su unidad.
5. Revisar forma real de `Calculo`, tipos de UID, items, envio_dgii y diagnóstico sanitizado.
6. Verificar permisos y GPS mediante escenarios que no puedan transmitir facturas. Confirmar en UI que no se envía nada al cancelar.
7. Solicitar autorización específica antes de la primera emisión real.
8. Emitir una única factura 31 y comprobar seguimiento DGII.
9. Usar «Nueva factura» sin cerrar sesión.
10. Solicitar autorización específica antes de emitir la factura 32.
11. Emitir una única factura 32 y comprobar seguimiento DGII.
12. Verificar bitácora académica y mapa; conservar facturas válidas para H4/H5.

No confirmar emisión solo para probar GPS: tras obtener ubicación puede transmitir. No provocar errores con emisiones reales.

## Contratos y trabajo pendiente

Permanecen sin evidencia física la disponibilidad de UID en listas, semántica de idempotencia, estructura real de items calculados, unidad de descuento, comportamiento real de 401/422/429 y estados DGII. UX02, UX03, UX04, N5 y B9 siguen para H7. H4 no se ha iniciado.
