# H2.B — Correcciones de auditoría y preparación de H2.1

Actualización posterior: [H2_C_REPORT.md](H2_C_REPORT.md) documenta las tres regresiones pendientes, la suite completa de 98 pruebas y el APK debug. Las cifras de espacio y las limitaciones de ejecución de este informe corresponden al cierre histórico de H2.B.

Fecha: 29 de noviembre de 2026 (America/Santo_Domingo). Base `main`: `fdca077a25bef563aaef59a3b59cd817aad35988`. H2 sigue local, sin staging, commit ni push. No se hicieron llamadas autenticadas al API real ni se borraron archivos o datos de la aplicación.

## Matriz de los 16 hallazgos

| Hallazgo | Estado y corrección local | Evidencia |
|---|---|---|
| A1 | Corregido en el cliente: editar opcionales distingue sin cambio (omitir), nuevo valor y vaciado (`""` para texto). Efecto real del vaciado pendiente de H2.1. | `client_repository.dart`, `product_repository.dart`; `repositories_test.dart` |
| M1 | Modelo y formulario de cliente leen, muestran y validan latitud/longitud. Vaciado explícito envía `null`; aceptación real pendiente. Estas coordenadas no son el GPS de emisión H3. | `client_repository.dart`, `h2_pages.dart`; `repositories_test.dart` |
| M2 | Catálogos filtrados a códigos compatibles con el DTO; se eligen 18, 47 y 1 solo cuando están presentes. Si faltan, se exige selección. Se conserva el valor existente en edición. La correspondencia real sigue pendiente. | `h2_pages.dart`; `pages_test.dart` |
| M3 | Carga inicial, vacío cargado, error y actualización con datos previos tienen estados distintos. Navegación de `app_test.dart` usa un adaptador privado válido y rechaza error inesperado. | `private_list_controller.dart`, `h2_pages.dart`, `app_test.dart`; `list_controller_test.dart` |
| M4 | POST/PUT/DELETE con timeout, desconexión o 2xx no interpretable se marcan inciertos. El guardado se bloquea hasta volver y actualizar; no hay reintento automático ni captura indiscriminada de excepciones. | `api_client.dart`, `api_failure.dart`, repositorios, `h2_pages.dart`; `api_client_h2_test.dart`, `repositories_test.dart`, `pages_test.dart` |
| M5 | POST producto sin código lo omite; PUT distingue omisión y solicitud de vaciado. Semántica real y unicidad pendientes. | `product_repository.dart`; `repositories_test.dart`, `pages_test.dart` |
| M6 | `PopScope` impide salir durante escritura y confirmación breve, con indicador y botón deshabilitado; el retorno exitoso actualiza el listado. La invalidación global de sesión puede cerrar la pantalla. | `h2_pages.dart`; `pages_test.dart` |
| B1 | Cambio de RNC tras autocompletar exige revisar y reconocer la discrepancia antes de guardar, sin borrar campos manuales. | `h2_pages.dart` |
| B2 | La consulta muestra el estado del contribuyente cuando existe. | `h2_pages.dart` |
| B3 | Provincia y municipio permiten selección vacía; cambiar provincia invalida municipio y descarta respuestas tardías. Representación real de borrado pendiente. | `h2_pages.dart` |
| B4 | GET detalle o DELETE con 404 informa que el registro no está disponible y recarga el listado. | `h2_pages.dart`; `pages_test.dart` |
| B5 | Cambio o cierre de sesión desaloja formularios y diálogos privados y limpia estado de listados, con controles de generación y `mounted`. | `h2_pages.dart`, `private_list_controller.dart`; `pages_test.dart` |
| B6 | Error de catálogos ofrece reintento manual; no se inventan opciones. | `h2_pages.dart` |
| B7 | 429 deshabilita acciones afectadas y muestra espera. `Retry-After` válido, `reintentar_en` válido y respaldo local de 60 s se interpretan sin reintento automático. | `api_client.dart`, `private_list_controller.dart`, `h2_pages.dart`; `api_client_h2_test.dart`, `list_controller_test.dart`, `pages_test.dart` |
| B8 | `hasNext` usa `por_pagina` válido recibido del servidor y el total. | `page_result.dart`, `private_list_controller.dart`; `list_controller_test.dart` |
| B9 | Diferido a H7: una mutación puede regresar a la primera página; no altera H2.1. | `h2_pages.dart` |

## Diagnóstico debug y seguridad

`h2_contract_diagnostics.dart` resume método, ruta parametrizada, HTTP, presencia/tipo de campos, cantidades, paginación y códigos numéricos de catálogo. No incorpora identificadores de rutas, RNC, token, correos, nombres, precios, coordenadas, headers ni cuerpos completos. `api_client.dart` lo invoca solo con `kDebugMode`; el diagnóstico H1 se conserva. Hay prueba con valores señuelo que verifica su ausencia. El archivo de configuración local y la especificación OpenAPI completa siguen fuera de Git.

## Contratos pendientes y protocolo H2.1

Siguen sin verificarse en el servidor: forma real de GET detalle, PUT y DELETE; semántica de borrado de textos y coordenadas opcionales; uso de token en RNC; correspondencia de códigos de los tres catálogos con `ProductoNuevo`; unicidad de código de producto. La muestra pública envía `rnc: ""`, pero esto no prueba que el servidor lo borre. El formulario puede enviar `null` para vaciar coordenadas; tampoco se afirma que el servidor lo acepte.

Para H2.1, usar el dispositivo físico y una sesión propia; revisar primero listados y diagnósticos sanitizados. Con el mínimo de registros desechables autorizados, comprobar creación, detalle, edición y borrado de cliente y producto; probar vaciado de un opcional existente y de una coordenada solo si el estudiante acepta el efecto sobre ese registro. Comprobar códigos de catálogos y consulta RNC con token. Anotar únicamente método, ruta parametrizada, HTTP y forma/tipos de respuesta. Ante resultado incierto, consultar listado o detalle antes de cualquier repetición. No introducir GPS H3 ni publicar datos personales.

## Validación y estado

`dart format lib test` terminó (28 archivos revisados). `flutter analyze` terminó sin incidencias tras corregir 27 avisos de estilo y nulabilidad. `git diff --check` terminó sin errores; Git solo avisó de normalización futura de finales de línea en archivos existentes. `git status --short` muestra cambios H2 locales y ningún archivo staged.

La suite H2 inicial con dobles estrictos pasó **30/30**. Tras añadir tres regresiones de interfaz, `flutter test test/h2/pages_test.dart` pasó 15 pruebas y falló una por un selector de test que encontraba un `Tooltip` en lugar de un `IconButton`; corregido el selector, la prueba afectada pasó por separado **1/1**. Los posteriores ajustes automáticos fueron solo de estilo y nulabilidad redundante. No se volvió a ejecutar la suite completa `flutter test`: el espacio libre disminuyó de forma sostenida y no ofrecía margen prudente para otra ejecución pesada. Antes de H2.1 debe ampliarse el espacio y correr la suite completa. Quedan sin regresión de interfaz específica el aviso tras cambiar RNC, la dependencia provincia/municipio y el reintento de catálogos; sus rutas están implementadas, pero requieren esa verificación adicional.

El espacio libre final registrado fue **659,193,856 bytes (0.61 GiB)** en C:. No alcanza los 8 GiB exigidos para compilar APK debug; no se compiló ni instaló y no se hizo limpieza. H2.B queda local, sin staging, commit ni push.
