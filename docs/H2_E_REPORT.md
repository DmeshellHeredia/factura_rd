# H2.E — Corrección de catálogos según evidencia real

> Informe histórico de H2.E antes de la prueba física. El estudiante comprobó después P03/P08 y CRUD en [H2_1_REPORT.md](H2_1_REPORT.md); las tareas aquí indicadas como pendientes pertenecen al cierre de H2.E.

Fecha: 2 de diciembre de 2026 (America/Santo_Domingo). Rama `main`; base `fdca077a25bef563aaef59a3b59cd817aad35988`. H2 permanece local, sin staging, commit ni push. Todas las pruebas automáticas utilizaron mocks; el agente no hizo solicitudes autenticadas ni mutaciones contra el API del curso.

## Evidencia y alcance

El estudiante suministró diagnósticos sanitizados obtenidos en un Xiaomi Redmi Note 12. GET de los cinco catálogos respondió HTTP 200: 32 provincias con códigos geográficos string `010000`–`090000` e integer desde `100000`; un municipio para `provincia=010000`, con código string `010100`; tres tasas ITBIS con códigos integer 18/16/0; 48 unidades con códigos integer 1–48; y dos opciones bien/servicio con códigos integer 1/2. Todos los nombres observados fueron strings. Los ejemplos del prompt reconstruyen la estructura; no son cuerpos completos capturados. No se infiere el tipo de todos los municipios a partir de una sola provincia.

El estudiante también confirmó GET `/clientes` y `/productos` HTTP 200 con listas vacías, y GET `/rnc/{rnc}` HTTP 200 con token y autocompletado. P01/P02 de esa validación física quedaron aprobados según su informe. No se crearon clientes ni productos reales. P03 y P08 requieren inspección física del APK corregido.

## Corrección

La causa era `CatalogOption.fromJson`, que exigía `codigo` string para todas las opciones. `normalizeCatalogCode` centraliza ahora las reglas para los cinco catálogos de H2: acepta strings numéricos válidos y enteros, conserva los ceros iniciales de strings geográficos y convierte enteros a strings decimales internos. En geografía exige exactamente seis dígitos y excluye `000000`; en producto valida las tasas 0/16/18, unidades enteras positivas y bien/servicio 1/2. Rechaza null, boolean, objetos, listas, decimales, formatos inválidos, nombres no string o vacíos y códigos duplicados. No hace `toString()` indiscriminado ni rellena códigos con ceros. El formato geográfico estricto, la exclusión de `000000` y la unicidad son validaciones defensivas; los tipos mixtos y valores enumerados proceden de la observación física. El parser rechaza la respuesta completa ante cualquier elemento inválido, sin filtrar opciones silenciosamente ni cachear respuestas fallidas.

Los formularios reciben todas las opciones válidas del parser. El cliente conserva `provincia` y `municipio` como strings, consulta municipios al elegir provincia, permite limpiar selecciones y descarta respuestas obsoletas. Producto muestra las tasas, unidades y tipos recibidos, elige 18/47/1 solo cuando existen y envía enteros para los tres campos; conserva un valor guardado al editar. El botón y la lógica temporal «Diagnosticar municipios (010000)» se retiraron. El diagnóstico sanitizado H2 comparte las reglas del parser y sigue deshabilitado en release; H1.1 permanece intacto.

La [OpenAPI oficial 1.5.0](https://factura.ia3x.com/apix/docs/openapi.yaml) declara `codigo` string; el servicio observado devuelve también integers. El repositorio conserva únicamente la referencia y documentación derivada, sin redistribuir el YAML completo ni datos privados.

## Verificación

- `dart format lib test`: 29 archivos revisados, cinco formateados.
- `flutter analyze`: sin incidencias.
- `flutter test`: **105/105 pruebas aprobadas en una sola ejecución** sobre el código final. H2.D tenía 102; se añadieron tres pruebas netas y se reemplazó la prueba del botón temporal por el flujo normal.
- Las pruebas cubren los 32 códigos mixtos de provincia, `010000`/`010100`, 100000 como string, municipio dependiente, 3 tasas integer, 48 unidades integer, 2 tipos integer, defaults sin depender del orden, rechazo/caché de datos inválidos, desplegables, payloads, respuesta municipal obsoleta, reintento y diagnóstico. Todo mediante mocks.
- `git diff --check`: correcto; Git solo avisó de normalización futura CRLF/LF. No se hizo staging, commit ni push.

Antes de compilar había **17,196,777,472 bytes (16.02 GiB)** libres, por encima del mínimo de 8 GiB. `flutter build apk --debug --dart-define-from-file=config/local.dev.json` terminó correctamente, sin `flutter clean`. APK: `C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk`, **190,457,061 bytes**, modificado **2026-12-02 04:49:57 UTC** (00:49:57 en Santo Domingo), SHA-256 **`5CC5E9FF5F22288C9356D2B55BA30EE03BBB1A5D5B7D0FB6F3962CE1A0665A6C`**. `aapt dump badging` confirmó `com.dmeshell.facturard`, versionCode 1 y versionName 0.1.0. El espacio libre posterior fue **17,189,171,200 bytes (16.01 GiB)**. Git ignora el APK y `config/local.dev.json`. No se instaló automáticamente ni se borraron datos de la aplicación.

## Validación física pendiente

Instalar manualmente el APK debug en el teléfono conservando los datos de la app; abrir Clientes → Nuevo, comprobar las 32 provincias, elegir Distrito Nacional y el municipio devuelto; abrir Productos → Nuevo y comprobar 3 tasas, 48 unidades y 2 opciones bien/servicio. Solo después de esa comprobación se podrán cerrar P03/P08. Antes de crear clientes o productos reales, confirmar los formularios y continuar la validación CRUD prevista; siguen sin observarse los cuerpos reales de detalle, PUT y DELETE, la semántica de vaciado opcional y errores de esas rutas. H3 no se inició.
