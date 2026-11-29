# H1.1 — Preparación y registro de validación manual

Inicio: 26 de noviembre de 2026; actualización UX01 y cierre manual P01–P09: 29 de noviembre de 2026 (America/Santo_Domingo). Rama `main`, base `bcb1cc33925ba936789f9fcad329289706cd7099`. El estudiante realizó las pruebas desde un Xiaomi Redmi Note 12 físico; el agente no ejecutó operaciones contra el API real ni accedió al portal académico. Las secciones de preparación y UX01 conservan su evidencia histórica; el cierre manual se resume a continuación.

## Cierre manual comunicado por el estudiante

El portal académico registró **20 llamadas**: POST `/usuarios` 4 (dos 201 y dos 409), POST `/auth/login` 5 (200), GET `/auth/me` 4 (200), POST `/auth/logout` 4 (200), POST `/auth/cambiar-clave` 2 (200) y POST `/auth/reset` 1 (200). Son **18 respuestas exitosas y dos conflictos**. El portal muestra dos usuarios registrados y cero clientes, productos, borradores y facturas. Dos intentos sin conexión carecieron de respuesta HTTP y no aparecen en la bitácora.

P01–P09 fueron aprobadas según la evidencia comunicada por el estudiante: login, restauración tras force-stop, cambio voluntario, recuperación, cambio obligatorio que persistió tras reinicio, logout sin restauración posterior, bloqueo privado sin conexión y asociación de las seis rutas en el portal. GET `/auth/me` 200 inmediatamente después de los cambios voluntario y obligatorio confirmó que el token utilizado continuó válido en esas observaciones. No se comprobó expiración real ni 401 autenticado real; ambos siguen probados sólo con mocks. Tampoco se confirmó físicamente toda la experiencia visual de UX01. Se mantienen los pendientes UX02/N5 y la limitación residual de almacenamiento para H7/H1.2.

## Preparación completada

| Verificación | Resultado |
|---|---|
| Espacio C: inmediatamente antes de compilar | 11,125,530,624 bytes libres (más de 8 GiB). |
| Espacio C: después de compilar | 11,052,654,592 bytes libres. |
| `config/local.dev.json` | Creado con la única clave `FACTURARD_MATRICULA`; ocho dígitos sin guion. Coincide con `AppConfig.fromEnvironment`. Git lo ignora mediante `/config/local.*.json`; no está staged. P01 confirmó que el servidor acepta este formato configurado. |
| `config/local.example.json` | Sólo contiene la clave esperada y un valor ficticio. |
| Datos en configuración | No hay correos, contraseñas ni tokens en los archivos de configuración. No se imprime el valor local en este informe. |
| Diagnóstico de contratos | `AuthContractDiagnostics` resume en debug únicamente método, ruta fija, HTTP, tipos/presencia de campos conocidos y validez estructural. No imprime cuerpos, valores, headers ni nombres de campos desconocidos. Se inyecta en `ApiClient` sólo cuando `kDebugMode` es true; release queda sin callback. No se instaló interceptor de logging genérico. |
| Regresión local | `flutter analyze`: sin incidencias. `flutter test`: **56/56** después de corregir un redondeo de segundos en el mensaje 429 detectado por la primera corrida. La prueba nueva comprueba que el diagnóstico no emite valores sensibles. |
| Compilación | `flutter build apk --debug --dart-define-from-file=config/local.dev.json`: correcta. No se ejecutó `flutter clean`. |

La bitácora de debug usa el prefijo `H1.1` y sólo las seis rutas de autenticación previstas: `POST /usuarios`, `POST /auth/login`, `GET /auth/me`, `POST /auth/reset`, `POST /auth/cambiar-clave` y `POST /auth/logout`. `valida` describe la forma mínima documentada y el código HTTP, no demuestra que el parser acepte todos los valores ni que el contrato del servidor esté completo. Si la interfaz indica respuesta inesperada aunque la forma aparezca válida, detener la secuencia y registrar esa divergencia sin valores.

## APK inicial verificado el 26 de noviembre

| Atributo | Resultado |
|---|---|
| Ruta | `C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk` |
| Tamaño | 190,457,061 bytes |
| SHA-256 | `76860563E9A5008EFB657A45DA7A3AA98C43BDF3CE79F09E0B7EBE966FBE0E7D` |
| Fecha de archivo | 2026-11-27 03:55:31 UTC (26 de noviembre, 23:55:31 en Santo Domingo) |
| Identificador Android | `com.dmeshell.facturard`, versión 0.1.0; etiqueta `FacturaRD`; minSdk 24, targetSdk 36. Verificado con `aapt dump badging`. |
| Git | `/build/` lo excluye; el APK no está staged. |

## Dispositivos e instalación

En la preparación inicial del 26 de noviembre, `flutter devices --machine` enumeró Windows, Chrome y Edge, sin Android. El ADB del SDK (`%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe`) confirmó una lista vacía. El 29 de noviembre, el estudiante confirmó P01 desde un Xiaomi Redmi Note 12 físico, lo que acredita ejecución en el teléfono. Esta intervención no borró datos de ninguna aplicación.

Para conectar un único teléfono físico autorizado:

1. En el teléfono, activar *Opciones de desarrollador* y *Depuración USB*; conectar mediante un cable USB que permita datos, desbloquearlo y aceptar la huella de autorización RSA que muestra Android.
2. En PowerShell, desde la raíz del proyecto, ejecutar:

   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices -l
   flutter devices
   ```

3. Confirmar que aparece **un solo** teléfono Android con estado `device`. Si aparece `unauthorized`, desbloquear y aceptar la autorización USB; si no aparece, comprobar cable, modo USB y controlador del fabricante.
4. Con un único dispositivo físico autorizado, instalar sin borrar datos existentes:

   ```powershell
   & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r "C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk"
   ```

   `-r` reemplaza la versión de la aplicación y conserva sus datos. No abrir dos instancias simultáneas. Confirmar `Success` y abrir `FacturaRD` manualmente en el teléfono.

## P01 — procedimiento manual seguido por el estudiante

Con el teléfono conectado y la aplicación abierta, observar únicamente las líneas `H1.1` de Flutter en otra terminal:

```powershell
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" logcat -s 'flutter:I' '*:S' | Select-String 'H1.1'
```

El estudiante registró una cuenta de prueba autorizada desde la aplicación. El primer envío devolvió HTTP 201. El mensaje de éxito quedó parcialmente oculto por el teclado y el formulario permaneció visible; por eso el estudiante pulsó **Registrarme** una segunda vez y recibió HTTP 409. No se probaron otros formatos de matrícula ni se generó tráfico adicional desde esta intervención.

Evidencia de respuesta sanitizada comunicada por el estudiante: en HTTP 201, `ok` booleano, `mensaje` string, `usuario` mapa; en éste, `id`, `correo`, `nombre`, `apellido` y `matricula` son string, con cuatro campos adicionales cuyos nombres y valores no se registran. En HTTP 409, `ok` booleano, `mensaje` y `usuario` ausentes. P01 queda **aprobado** y confirma la aceptación del formato de matrícula configurado. Los valores personales y credenciales se omiten.

## UX01 — corrección local después de P01

El formulario de registro ahora cierra el teclado tras validar, muestra un indicador mientras espera, y presenta una confirmación centrada y exclusiva al recibir éxito. En ese momento limpia ambos controladores de contraseña y ya no ofrece el botón de registro. Después de aproximadamente 1.5 segundos regresa al login con el correo precargado sólo en memoria; no inicia sesión. El temporizador se cancela si se abandona la pantalla. Ante error, conserva el formulario editable. Para HTTP 409 muestra que ya existe una cuenta con ese correo y propone iniciar sesión o usar otro.

Pruebas de interfaz con gateway simulado: cierre del teclado, indicador y botón deshabilitado durante espera; confirmación, limpieza de contraseñas, ausencia de reenvío, regreso diferido, correo precargado, ausencia de login automático, permanencia editable ante 409 y cancelación segura del temporizador. No se aportó confirmación física completa de UX01. El APK inicial de la tabla anterior queda desactualizado; la compilación actualizada se registra abajo.

Archivos de implementación y prueba modificados en UX01: `lib/features/auth/auth_pages.dart`, `lib/features/auth/session_controller.dart` y `test/app_test.dart`. Se actualizaron README y documentos de contrato/plan para reflejar P01. No se modificaron otras pantallas ni se agregaron dependencias.

## Validación y APK actualizado de UX01

| Verificación | Resultado |
|---|---|
| `flutter analyze` | Sin incidencias. |
| `flutter test` | **59/59** pruebas correctas, con mocks; incluye tres pruebas nuevas de UX01. |
| `git diff --check` | Sin errores de espacios; avisos de conversión CRLF/LF en archivos existentes. |
| Espacio C: antes de compilar | 9,033,261,056 bytes libres, más de 8 GiB. |
| `flutter build apk --debug --dart-define-from-file=config/local.dev.json` | Correcto; no se ejecutó `flutter clean`. |
| Espacio C: después de compilar | 9,017,081,856 bytes libres. |
| APK | `C:\ProyectosFlutter\factura_rd\build\app\outputs\flutter-apk\app-debug.apk`, 190,457,061 bytes. |
| SHA-256 actualizado | `018AC4D57AD8D56B077602C1A49327E8874BCB057440E90F4575B1AE7D25B06E` |
| Fecha del APK actualizado | 2026-11-29 21:04:22 UTC; 17:04:22 en Santo Domingo. |
| Git | `main` en la base indicada; H1/H1.1/UX01 sin staging, commit ni push. La configuración local y el APK siguen ignorados. |

El APK actualizado no se instaló en el teléfono durante la intervención UX01. La validación manual posterior P02–P09 fue comunicada por el estudiante; no fue ejecutada por el agente. La confirmación visual completa de UX01 permanece pendiente para H7.

## Registro de pruebas manuales

| Paso | Estado inicial | Evidencia permitida cuando el estudiante lo ejecute |
|---|---|---|
| P01 Registro | **Aprobado** | POST `/usuarios` HTTP 201; segundo intento HTTP 409; tipos conocidos registrados arriba. |
| P02 Login | **Aprobado** | Cinco POST `/auth/login` 200 en bitácora; token y campos esperados presentes con tipos declarados. |
| P03 Persistencia | **Aprobado** | Cuatro GET `/auth/me` 200; restauración tras force-stop y nuevo proceso. |
| P04 Cambio voluntario | **Aprobado** | POST de cambio 200 y GET `/auth/me` 200 posterior; token observado válido. |
| P05 Recuperación | **Aprobado** | POST `/auth/reset` 200; clave temporal vista sólo en la app. |
| P06 Cambio obligatorio | **Aprobado** | Bloqueo persistente tras reinicio, cambio 200 y GET `/auth/me` 200 posterior. |
| P07 Logout | **Aprobado** | POST `/auth/logout` 200; login permanece tras reinicio. |
| P08 Sin conexión | **Aprobado** | Acceso privado bloqueado, logout local y ausencia de restauración; dos intentos sin HTTP. |
| P09 Bitácora académica | **Aprobado por el estudiante** | Seis endpoints asociados a la matrícula en el portal; sin acceso automático del agente. |

P01–P09 fueron realizadas por el estudiante desde la aplicación. No se realizaron registros, login, reset, cambio, logout ni consultas del portal mediante scripts. La evidencia aquí conserva sólo metadatos sanitizados.
