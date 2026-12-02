# H2 — Implementación local de clientes y productos

Actualización: las correcciones de auditoría posteriores se registran en [H2_B_REPORT.md](H2_B_REPORT.md). Los resultados de pruebas, espacio y comportamiento descritos abajo corresponden al cierre H2 previo a H2.B.

Fecha: 29 de noviembre de 2026 (America/Santo_Domingo). H2 permanece sin staging, commit ni push. Ninguna operación autenticada se realizó contra el API real durante H2.

## Base H1.2

H1.2 se auditó, validó con 59 pruebas automáticas y publicó en `main` mediante `fdca077a25bef563aaef59a3b59cd817aad35988` (`feat: implement and validate authentication and session management`). `origin/main` coincidió con ese SHA y el worktree quedó limpio antes de comenzar H2. P01–P09 fueron aprobadas por evidencia comunicada por el estudiante: 20 llamadas, 18 exitosas y dos HTTP 409 de registro duplicado. 401 autenticado y expiración reales no se observaron.

## Implementación H2

- Navegación autenticada: Clientes, Productos y Cuenta. Cuenta conserva cambio voluntario y logout; el cambio obligatorio, validación de sesión y logout impiden acceso privado. Las pestañas se inicializan al visitarlas.
- Clientes: GET lista con `q`, `pagina`, `por_pagina=20`; búsqueda explícita, páginas anterior/siguiente, vacío/error/reintento; GET detalle, POST, PUT y DELETE; formulario con nombre requerido y campos opcionales; confirmación antes de borrar y actualización tras éxito.
- RNC: GET `/rnc/{rnc}` por acción visible, preserva ceros, valida 9 u 11 dígitos, muestra datos y pide confirmar antes de completar solo campos vacíos. Trata 404, 429 y respuesta incompleta. `facturador_electronico` acepta null.
- Productos: lista equivalente con precio decimal, tasa ITBIS y estado; formulario con nombre, precio sin ITBIS, código, categoría, descripción, tasa, unidad, bien/servicio y activo; GET detalle, POST, PUT y DELETE con confirmación.
- Catálogos individuales `/catalogos/{nombre}`: provincias, municipios por provincia, tasas_itbis, unidades_medida y bien_servicio. Opciones obtenidas del servidor y caché temporal en memoria; no se inventan códigos.
- `SessionController` ejecuta las rutas privadas con el token de sesión exacto, sin Bearer. Cancela solicitudes al cambiar la generación; listados ignoran respuestas tardías y limpian datos. No se almacenan tokens en repositorios o formularios. Las mutaciones no se reintentan automáticamente. Un timeout muestra incertidumbre y pide actualizar antes de repetir.

## Archivos

Nuevos: `lib/core/api/private_api.dart`, `page_result.dart`; repositorios de `features/clients`, `features/products`, `features/catalogs`; `features/home/private_list_controller.dart`, `h2_pages.dart`; tres archivos de prueba `test/h2/` y este informe. Modificados: `lib/app.dart`, `core/api/api_client.dart`, `api_failure.dart`, `features/auth/auth_pages.dart`, `session_controller.dart`, pruebas H1 de regresión y navegación, README y seis documentos técnicos. No se cambió la configuración local, Android ni dependencias.

## Contratos pendientes de H2.1

OpenAPI oficial 1.5.0 se consultó mediante GET público; la copia local ignorada coincidió con el hash de la respuesta pública. La especificación completa no se publica. GET detalle, PUT y DELETE de clientes/productos solo declaran códigos de respuesta, no schema del cuerpo. El código espera envolturas `ok` y, en detalle, `cliente`/`producto`; esto debe confirmarse en H2.1. PUT se describe parcial, pero reutiliza un schema con campos obligatorios: se envían los campos editables presentes y se debe verificar en la práctica cómo vaciar opcionales. RNC está descrito con matrícula y la muestra usa token; se usa token tras login según mandato, sin fallback. También faltan límites exactos de registros, semántica de códigos de provincia/municipio y respuesta real a 401, 409, 422 y 429 en H2. Ninguno de esos casos se presenta como verificado en el servidor.

## Pruebas locales

Las pruebas de H2 usan `FakePrivateApi`, `UiApi` y adaptador Dio simulado. Cubren métodos/rutas, parámetros, payload, RNC y IDs como strings, decimal, nullable, catálogos, listas incompletas, búsqueda obsoleta, limpieza al salir, 401 por sesión simulada, rate limit, navegación, formularios, confirmación/cancelación de eliminación, error 422, 404/429 de RNC, doble envío y timeout. Las pruebas de H1 se conservan. `dart format lib test`: 26 archivos formateados. `flutter analyze`: sin problemas. `flutter test`: **81 pruebas aprobadas**. `git diff --check`: sin errores; Git solo informó normalización futura de finales de línea en archivos existentes.

## Seguridad y estado Git

No se añadieron nuevas dependencias, credenciales, registros reales, capturas privadas, logs de cuerpos, APK, keystores ni la especificación OpenAPI completa. `config/local.dev.json` permanece ignorado. H2 solo usa rutas oficiales y no registra token en controladores. Una búsqueda de patrones de secretos en archivos versionables no señaló archivos nuevos H2; las coincidencias fueron de documentación histórica ya publicada. El worktree contiene solo archivos de H2 modificados o nuevos y el índice permanece vacío. H2 queda sin staging, commit ni push.

## Espacio y compilación

C: tenía **6,452,568,064 bytes libres** (aprox. **6.01 GiB**) en la comprobación final. Como está por debajo del mínimo de 8 GiB solicitado, no se recompiló el APK y no se borraron archivos ni datos de la aplicación instalada.

## Protocolo manual H2.1 para el estudiante

Con dispositivo Android físico, matrícula local fuera de Git y sesión propia: (1) listar clientes y productos inicialmente vacíos; (2) consultar un RNC válido autorizado para pruebas; (3) crear un cliente; (4) buscarlo; (5) editarlo; (6) eliminar un cliente desechable creado para la prueba; (7) crear un producto; (8) buscarlo; (9) editarlo; (10) eliminar un producto desechable; (11) conservar registros aptos para H3; (12) cotejar rutas, códigos HTTP y cantidades en la bitácora académica. Registrar solo evidencia sanitizada, sin matrícula, token, correo personal, RNC de persona ni valores privados. Ante timeout de escritura, actualizar antes de repetir. No ejecutar este protocolo automáticamente.

## Riesgos y siguiente hito

La interfaz H2 no ha sido inspeccionada físicamente; respuestas reales de detalle/mutaciones, borrado de opcionales y uso de token en RNC requieren H2.1. La limitación residual del almacenamiento seguro de H1.2 y UX02/N5 siguen diferidas a H7. No se inició H3.
