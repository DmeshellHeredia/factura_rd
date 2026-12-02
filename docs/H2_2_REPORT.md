# H2.2 — Cierre de clientes y productos

Fecha: 2 de diciembre de 2026 (America/Santo_Domingo). Base local y remota antes del cierre: `fdca077a25bef563aaef59a3b59cd817aad35988`, rama `main`. Este informe acompaña la consolidación de H2; la identidad del commit publicado se verifica en Git y se comunica al cierre. El agente no hizo solicitudes autenticadas ni mutaciones contra el API del curso.

## Resultado y procedencia

El estudiante comunicó P01–P12 aprobadas en Xiaomi Redmi Note 12, con navegación, RNC, catálogos y CRUD de clientes/productos. El portal mostró 96 llamadas acumuladas, 76 más que al cierre de H1, incluyendo revalidaciones de sesión; estas 76 **no** se atribuyen solo a H2. Tras eliminar los registros de prueba, el portal indicó 2 usuarios, 0 clientes, 0 productos, 0 borradores y 0 facturas. Los contratos físicos sanitizados están en [H2_1_REPORT.md](H2_1_REPORT.md). Las pruebas de código usan exclusivamente mocks.

Los cinco catálogos dieron HTTP 200 con `rechazo=ninguno` después de instalar H2.E. El estudiante comprobó visualmente los desplegables y el cambio de provincia. Los flujos CRUD de ambas entidades se completaron; producto tuvo dos ciclos. POST devolvió 201 con objeto, GET lista/detalle 200, PUT 200 con objeto actualizado y DELETE 200 con `ok` sin objeto. La consulta RNC con token devolvió 200. La aplicación interpreta correctamente los tipos observados, incluido precio integer dentro de `number`.

Un POST `/productos` rechazado con HTTP 422 contenía `ok:false`, `error:string` y `codigo:"NOMBRE_REQUERIDO"`; el mensaje señaló `nombre` y máximo 80 caracteres. El payload tenía un nombre de un carácter. La OpenAPI 1.5.0 documenta el máximo 80 en la descripción de `ProductoNuevo.nombre` y no declara mínimo. No se infiere el mínimo exacto ni el motivo de los otros tres rechazos 422. `ApiClient` convierte 422 a `validation` sin conservar `error`/`codigo`; la UI mantiene el formulario y muestra «Revisa los datos ingresados.». Es una limitación de feedback UX04, diferida a H7 conforme a la instrucción del estudiante.

UX03 también queda en H7: en horizontal, después de borrar un cliente, el listado mostró `BOTTOM OVERFLOWED BY 20 PIXELS`. Se revisarán alturas pequeñas, teclado, mensajes y paginación sin bloquear rotación. UX02, N5 y B9 permanecen pendientes. No se identificó una incompatibilidad funcional que rechace datos válidos: el rechazo observado identifica un nombre inválido, aunque la regla mínima exacta no está publicada.

## Límites de la evidencia

No se comprobó el borrado de un RNC previamente existente, la coexistencia simultánea de dos productos sin código, un PUT estrictamente parcial ni todos los errores y límites de paginación. El vaciado de coordenadas con null sí se confirmó en PUT y GET posterior; el de nombre comercial se confirmó visualmente. La estructura de `/catalogos` sin nombre tampoco se probó. Estas lagunas se mantienen en [API_CONTRACTS.md](API_CONTRACTS.md) y no bloquean el cierre funcional observado de H2.

## Validación y auditoría previa a publicación

- Espacio libre antes de validar: **17,383,874,560 bytes (16.19 GiB)**.
- `flutter analyze`: sin incidencias.
- `flutter test`: **105/105 aprobadas en una ejecución** sobre el código final; adaptadores simulados, sin red real.
- El APK debug H2.E ya estaba compilado. H2.2 solo cambió documentación, por lo que no se recompiló ni se instaló.
- Los candidatos de publicación son únicamente Markdown y Dart de H2 y su documentación. Se revisaron el diff, los archivos nuevos y coincidencias de rutas personales, secretos, credenciales y artefactos. No se detectaron valores sensibles reales. Las asignaciones de token halladas en pruebas usan valores ficticios; en producción son variables, no credenciales embebidas.
- `docs/sources/openapi.yaml`, `config/local.dev.json` y `build/` están ignorados por Git. No se incluyen YAML completo, APK/AAB, keystores, archivos `.env`, cachés ni respaldos de otros proyectos. Los informes nombran el APK y limpiezas históricas, sin incluir artefactos.
- `ApiClient._recordDiagnostic` está condicionado por `kDebugMode`; los diagnósticos H1.1/H2 quedan deshabilitados en release. El botón temporal «Diagnosticar municipios (010000)» ya no existe en producción; solo queda su ausencia afirmada por una prueba.

El cierre se prepara sin `flutter clean`, eliminación de archivos, nuevas cuentas, clientes, productos o facturas. H3 no se inició.
