# H2.C — Validación final local y APK para H2.1

> Informe histórico de H2.C. La validación física de clientes/productos y el cierre posterior se documentan en [H2_1_REPORT.md](H2_1_REPORT.md) y [H2_2_REPORT.md](H2_2_REPORT.md).

Fecha: 1 de diciembre de 2026 (America/Santo_Domingo). Rama `main`, commit base `fdca077a25bef563aaef59a3b59cd817aad35988`. H2 sigue local, sin staging, commit ni push. No se hicieron llamadas autenticadas al API real ni se instaló el APK.

## Limpieza adicional y respaldos

Solo existe el volumen C: con espacio útil. Antes de copiar había **7,100,448,768 bytes libres**. Se revisaron las rutas literales, la ausencia de junctions/enlaces y los procesos accesibles: ninguno tenía abiertos estos `build`. Se conservaron seis variantes release distintas; las copias duplicadas dentro de `build` compartían SHA-256. Los cuatro respaldos nuevos ocuparon **156,098,002 bytes**. El APK final de CieloRD y la variante arm64 de One Piece ya tenían copias externas idénticas.

Las rutas exactas, tamaños, SHA-256 original y SHA-256 del respaldo de las seis variantes están en el manifiesto local **`C:\ProyectosFlutter\_artifact_backups\H2_C_manifest.csv`**, fuera de Git; sus seis entradas se verificaron de nuevo después de eliminar los originales. El nombre del APK académico final de CieloRD se omite aquí por privacidad. Resumen público:

| Variante | Origen dentro de `build` | Respaldo | Bytes | SHA-256 original = respaldo |
|---|---|---|---:|---|
| CieloRD final | `cielo_rd/build/app/outputs/flutter-apk/app-release.apk` | Copia preexistente en Downloads; ruta exacta en manifiesto privado | 66,484,844 | `1F77A0762E133141E1A51BD13179FBC89E453847A46A8404A55BEB9CDA1E339B` |
| CieloRD release candidate | `cielo_rd/build/app/outputs/flutter-apk/CieloRD-1.0.0+1-release-universal-rc.apk` | `_artifact_backups/cielo_rd/CieloRD-1.0.0+1-release-universal-rc.apk` | 66,210,773 | `94C8608A0A0F3468F69F366CD2E63A2E8C563360BF9A255A5E6BC8424459CF49` |
| One Piece arm64 | `one_piece_grand_line/build/app/outputs/apk/release/app-arm64-v8a-release.apk` | Copia preexistente `one_piece_grand_line/OnePiece-GrandLineAdventure.apk` | 19,782,579 | `E4B9F18B4165F749DBA68592773EBE583765D4E5B9A59C872043B80DBEF05075` |
| One Piece armeabi-v7a | `one_piece_grand_line/build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk` | `_artifact_backups/one_piece_grand_line/app-armeabi-v7a-release.apk` | 17,125,755 | `009DED7A08F44C2D5CC50534FEC9F0109FE42088A6037BCAD8B8A79D3DB5E074` |
| One Piece x86_64 | `one_piece_grand_line/build/app/outputs/flutter-apk/app-x86_64-release.apk` | `_artifact_backups/one_piece_grand_line/app-x86_64-release.apk` | 21,282,741 | `62668F210BEDEB9DC86C59DBED6112A08292B4BBC09360366075C8EDE9DF86B3` |
| One Piece universal | `one_piece_grand_line/build/app/outputs/flutter-apk/app-release.apk` | `_artifact_backups/one_piece_grand_line/app-release.apk` | 51,478,733 | `F22D2935A9B9802F7F2153B71F328CF79731DC52210EB8A334171A9C5B22C1DA` |

Se eliminaron exclusivamente `C:\ProyectosFlutter\cielo_rd\build` y `C:\ProyectosFlutter\one_piece_grand_line\build`. Se confirmó que ambas rutas dejaron de existir. Su contenido sumaba **6,916,094,406 bytes nominales**; descontados los respaldos nuevos, la liberación nominal es **6,759,996,404 bytes**. El espacio libre medido después de limpiar fue **14,495,588,352 bytes**. La diferencia observada respecto al inicio también incluye actividad concurrente del sistema y no se atribuye íntegramente a estas eliminaciones. No hubo otras limpiezas.

## Tres regresiones de interfaz

`test/h2/pages_test.dart` añade pruebas con `UiApi` estricto para método y ruta; también comprueban el parámetro `provincia` y el payload RNC relevante:

1. Tras autocompletar desde RNC, un cambio posterior muestra advertencia e impide POST hasta que el usuario reconoce la discrepancia. El nombre autocompletado se conserva.
2. Cambiar provincia invalida municipio; una respuesta tardía de la provincia anterior se descarta. La selección vacía vuelve a dejar municipio sin valor.
3. Un catálogo de producto que falla ofrece reintento manual. Los otros catálogos conservados en memoria no se solicitan otra vez ni se sustituyen por valores inventados.

Los tres casos pasaron. No se cambió código funcional de H2 en H2.C.

## Validación completa y APK

| Comprobación | Resultado |
|---|---|
| `dart format lib test` | Correcto; 28 archivos revisados. |
| `flutter analyze` | Sin incidencias. |
| `flutter test` | **98/98 pruebas aprobadas en una sola ejecución sobre el código final**. |
| `git diff --check` | Sin errores; solo avisos de normalización futura de finales de línea en archivos existentes. |
| `git status --short` | Cambios H2 locales esperados; índice vacío. |
| `flutter build apk --debug --dart-define-from-file=config/local.dev.json` | Correcto; no se ejecutó `flutter clean`. |

APK: `C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk`; **190,457,061 bytes**; SHA-256 **`7583DA60C0CF17250FC8E039713862B4B23355B32685E5FC3A1DACBB397A1676`**; modificación **2026-12-01 05:05:01 UTC**. `aapt dump badging` confirma `com.dmeshell.facturard`, versionCode 1 y versionName 0.1.0. Git ignora `/build/` y `/config/local.*.json`; el APK y `config/local.dev.json` no están staged.

## Diagnóstico y comandos para el estudiante

`ApiClient` llama a `AuthContractDiagnostics` y `H2ContractDiagnostics` solo cuando `kDebugMode` es true; `app.dart` proporciona `debugPrint` únicamente en debug. El diagnóstico H1.1 conserva sus seis rutas. H2 usa rutas parametrizadas como `/clientes/{id}` y `/rnc/{rnc}`; registra método, HTTP, tipos/presencia, cantidades, paginación y códigos oficiales numéricos de catálogo. No imprime tokens, RNC reales, nombres, IDs de rutas, correos, precios, coordenadas, headers ni cuerpos completos. `api_client_h2_test.dart` comprueba la ausencia de valores señuelo. Release no emite estos diagnósticos.

Con el teléfono conectado y la aplicación debug abierta, visualizar a la vez las líneas H1.1 y H2 en PowerShell:

```powershell
& "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe" logcat -s 'flutter:I' '*:S' | Select-String 'H1\.1|H2 '
```

Para sustituir la instalación existente **sin solicitar borrado de datos**, ejecutar manualmente:

```powershell
& "$env:USERPROFILE\AppData\Local\Android\Sdk\platform-tools\adb.exe" install -r 'C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk'
```

`-r` solicita reemplazar la aplicación existente; no ejecutar `uninstall`, `pm clear` ni borrar datos. Si la firma instalada difiere, la instalación puede fallar y debe revisarse antes de tomar otra acción. [Referencia ADB](https://android.googlesource.com/platform/packages/modules/adb/blob/main/docs/user/adb.1.md).

## Secuencia física H2.1 y contratos pendientes

En el teléfono, con la sesión propia: revisar listados de clientes y productos; cargar catálogos; consultar un RNC de prueba permitido; crear, buscar, abrir detalle, editar y eliminar solo registros desechables de cliente y producto; comprobar vaciado de opcionales en un registro preparado para ello; cotejar método, ruta parametrizada, HTTP, cantidades y forma de respuesta en la bitácora académica. Ante una mutación incierta, consultar listado o detalle antes de repetir. Guardar solo evidencia sanitizada, sin matrícula, token, RNC real, correo ni valores comerciales. Esta secuencia no fue ejecutada por el agente.

Siguen pendientes de comprobación real: cuerpos de GET detalle, PUT y DELETE; semántica de borrado de textos y coordenadas opcionales; token en consulta RNC; correspondencia de códigos de catálogos con `ProductoNuevo`; unicidad del código de producto; errores reales 401/409/422/429 en H2. Las coordenadas de cliente no sustituyen el GPS de emisión H3. B9 permanece diferido a H7.

## Estado final

H2.C queda preparado localmente para la validación física H2.1. El espacio libre final en C: fue **14,995,468,288 bytes (13.96 GiB)**. `git status --short` confirmó los archivos H2 modificados/nuevos y `git diff --cached --name-only` no devolvió archivos: sin staging, commit ni push. No se inició H3 ni se instaló el APK.
