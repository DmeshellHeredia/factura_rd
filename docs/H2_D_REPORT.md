# H2.D — Diagnóstico de contratos reales de catálogos

> Informe histórico del estado H2.D. El estudiante aportó después los cinco diagnósticos y H2.E corrigió el parser y retiró el botón temporal. Véase [H2_E_REPORT.md](H2_E_REPORT.md). Las tareas descritas abajo como pendientes pertenecen al cierre de H2.D.

Fecha: 1 de diciembre de 2026 (America/Santo_Domingo). Rama `main`, base `fdca077a25bef563aaef59a3b59cd817aad35988`. H2 continúa local, sin staging, commit ni push. El agente no envió credenciales ni efectuó solicitudes autenticadas o mutaciones contra el API real.

## Evidencia y causa delimitada

El estudiante observó en Xiaomi Redmi Note 12: GET `/rnc/{rnc}` HTTP 200 con el token de sesión, datos de contribuyente y autocompletado correctos; GET `/clientes` HTTP 200 con listado vacío; GET de `provincias`, `unidades_medida`, `tasas_itbis` y `bien_servicio` HTTP 200 con 32, 48, 3 y 2 elementos respectivamente. Los formularios rechazaron sus catálogos. No se crearon clientes ni productos.

`CatalogOption.fromJson` exige `codigo` y `nombre` como strings en **todos** los elementos. `CatalogRepository.get` rechaza la respuesta completa cuando falla cualquiera de esas condiciones, aunque el HTTP sea 200. En productos, el formulario además filtra códigos convertibles a los enteros del payload antes de habilitar los desplegables. El diagnóstico anterior solo mostraba los `codigo` que ya eran strings numéricos; por eso las provincias mostraban códigos como `010000`, pero el formulario seguía vacío, y los otros tres catálogos mostraban `codigos=` vacío. Esto identifica la condición de rechazo del cliente, **no** los nombres o tipos reales aún desconocidos de cada elemento.

La [OpenAPI oficial](https://factura.ia3x.com/apix/docs/openapi.yaml), obtenida por GET público HTTP 200 y SHA-256 `E198B050B253E1E3C981B3066AE8A78957E3310AA56C0C03FB1AE37796BED738`, coincide con la copia local ignorada por Git. Documenta la envoltura `ok`, `catalogo`, `total`, `items` y elementos `{codigo: string, nombre: string}`, pero no explica la discrepancia observada. El [JavaScript público de la muestra](https://factura.ia3x.com/final/app/app.js) se consultó por GET HTTP 200 y no contiene carga de estos catálogos ni aclara sus campos. Un GET de `/catalogos/provincias` **sin Authorization** devolvió HTTP 401; no se probaron otros endpoints de catálogos desde Codex. Por ello no existe todavía evidencia suficiente para cambiar el parser ni la correspondencia con `ProductoNuevo`.

## Cambios limitados a observación debug

- `lib/core/api/h2_contract_diagnostics.dart` resume, para cada catálogo conocido, cantidad de elementos, nombres y tipos de campos del primer elemento y la primera condición estructural que rechaza el parser actual. Emite además una línea por opción (máximo 60) con códigos numéricos públicos de hasta seis dígitos y denominaciones legibles de campos permitidos. No vuelca el cuerpo completo ni valores de RNC, token, correo, precio, coordenadas o rutas con IDs. Los ceros iniciales de códigos string se conservan.
- `lib/core/api/api_client.dart` entrega esas líneas solo bajo `kDebugMode`, conservando el diagnóstico H1.1. Release no emite estas líneas.
- `lib/features/home/h2_pages.dart` distingue error de conexión de formato no reconocido e identifica el catálogo afectado. El reintento manual permanece. El formulario de cliente muestra únicamente en debug **«Diagnosticar municipios (010000)»**: al tocarlo, envía un solo GET `/apix/catalogos/municipios?provincia=010000` con la sesión actual y muestra el resultado de forma sanitizada en H2. No agrega credenciales, no guarda ni modifica datos y no cambia las selecciones del formulario.
- El parser, los filtros de opciones y los valores predeterminados de producto se mantienen pendientes de la estructura real. No se añadieron listas estáticas ni correspondencias supuestas.

## Pruebas y validación

Se añadieron pruebas con respuestas sintéticas para estructura, motivo de rechazo, valores públicos y ausencia de valores privados en el diagnóstico; y pruebas de UI para identificar el catálogo fallido y verificar que el botón debug usa GET y el parámetro `provincia=010000`. Estas fixtures representan posibilidades estructurales para probar el diagnóstico, **no** afirman que sean respuestas reales del servidor.

`dart format lib test` terminó correctamente (28 archivos revisados). `flutter analyze` no informó incidencias. **`flutter test` aprobó 102/102 pruebas en una sola ejecución** sobre el código final. `git diff --check` pasó sin errores, con los avisos habituales de normalización futura de finales de línea; `git status --short` muestra solo cambios H2 locales y el índice sigue vacío. La suite H2.C de referencia tenía 98 pruebas; H2.D añadió cuatro.

El espacio disponible inicial de este hito fue **10,984,271,872 bytes**. Antes de compilar se midieron **17,192,689,664 bytes**, por encima del mínimo de 8 GiB. `flutter build apk --debug --dart-define-from-file=config/local.dev.json` terminó correctamente; no se ejecutó `flutter clean`.

APK actualizado: `C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk`, **190,457,061 bytes**, SHA-256 **`13DF82AFB0CD4D81E09494A786163E52E87C658A314D97F7D9CF6C80FBCAA159`**, modificado **2026-12-02 03:14:36 UTC** (1 de diciembre, 23:14 en Santo Domingo). `aapt dump badging` confirma `com.dmeshell.facturard`, versionCode 1 y versionName 0.1.0. Git ignora el APK y `config/local.dev.json`. El espacio libre final medido fue **17,179,111,424 bytes (16.00 GiB)**. El APK no se instaló automáticamente.

## Captura física necesaria para resolver el contrato

Después de instalar manualmente el APK debug actualizado, abrir Clientes → Nuevo para obtener el GET de provincias; tocar **Diagnosticar municipios (010000)** para el GET de municipios; abrir Productos → Nuevo para los otros tres catálogos. Observar solo las líneas con prefijo `H2`:

```powershell
& "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe" logcat -s 'flutter:I' '*:S' | Select-String 'H2 '
```

Instalación manual que reemplaza la app existente sin solicitar borrado de datos:

```powershell
& "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe" install -r 'C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk'
```

Compartir los fragmentos sanitizados `campos=`, `rechazo=` y `item=... valores=...` de los cinco catálogos. No compartir cuerpos JSON completos, matrícula, token, RNC, nombres de clientes ni datos comerciales. La corrección definitiva de desplegables y payload queda pendiente de esa evidencia física.

## Contratos restantes

Además de los cinco catálogos, siguen pendientes los cuerpos reales de GET detalle, PUT y DELETE de clientes/productos; semántica de vaciado de opcionales y coordenadas; unicidad de código de producto; y errores H2 no observados. La consulta RNC con token **sí quedó confirmada físicamente por HTTP 200**. H3 no se inició.
