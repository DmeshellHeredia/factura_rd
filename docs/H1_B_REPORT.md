# H1.B — informe de corrección y segunda auditoría

Fecha: 2026-11-26. Base `bcb1cc33925ba936789f9fcad329289706cd7099`, rama `main`. Todo H1 sigue local, sin staging, commit ni push. No hubo solicitudes al API real ni uso de credenciales.

## Veredicto técnico

La autenticación simulada compila y sus pruebas pasan. **Aún no está validada para pruebas reales H1.1**: el contrato de `/auth/me` y la vigencia del token después del cambio de clave requieren observación controlada. La segunda auditoría debe revisar especialmente los estados marcados parcialmente corregidos.

## Matriz de los 18 hallazgos

| Hallazgo | Estado | Código y prueba de regresión |
|---|---|---|
| A1 401 desconectado | Corregido | `lib/core/api/api_client.dart:47,218,236`, `session_controller.dart:30`; `h1b_regression_test.dart`: 401 autenticado, login 401, dos 401, 401 tardío. |
| A2 cambio voluntario | Corregido | `lib/features/auth/auth_pages.dart:329,421`; `app_test.dart`: navegación, confirmación, payload y fallo remoto. El resultado exitoso vuelve a cuenta; error permanece en formulario. |
| A3 restauración destructiva | Corregido | `lib/features/auth/session_controller.dart:104-160`; pruebas 429, 500 y `/auth/me` ambiguo. |
| M1 expiración en uso | Corregido | `session_controller.dart:74-93`, `auth_pages.dart:24-33`, `api_client.dart:190`; pruebas con reloj/temporizador inyectados y regreso a primer plano. La ejecución en dispositivo queda para H1.1. |
| M2 rate limit | Parcialmente corregido | `session_controller.dart:405-436`, `auth_pages.dart:140-160`; pruebas de reloj y UI. Bloqueo local por acción y espera conservadora 60 s sin demora válida; el ámbito compartido del servidor aún no está especificado. |
| M3 doble envío | Corregido | Guardas `_busy` y `_closing` en `session_controller.dart:168-367`, botones en `auth_pages.dart`; pruebas de login, registro, reset, cambio y logout simultáneo. |
| M4 resurrección | Corregido | `session_controller.dart:93,330-394`; pruebas restore/logout, escritura lenta/logout, cambio pendiente/logout, login anterior, 401 tardío y dispose. |
| M5 errores | Corregido | `session_controller.dart:405-443`; clasificación española por HTTP y contexto, pruebas de 401 login, matrícula 401, reset 404, 429 UI y validación de cambio. Se ignora texto libre del servidor para evitar filtraciones. |
| M6 salida obligatoria | Corregido | `auth_pages.dart:397-405`; prueba UI `M6: cambio obligatorio...`. |
| B1 persistencia parcial | Corregido | `session_store.dart:23-70`, `session_controller.dart:366-380`; `secure_store_test.dart` prueba registro único, corrupto y no resurrección; prueba de borrado fallido en controlador. |
| B2 extracción Android | Corregido | `AndroidManifest.xml:3-7`, `res/xml/data_extraction_rules.xml`; `allowBackup=false` y exclusión `root` en cloud/transferencia. Basado en [Android Developers](https://developer.android.com/identity/data/autobackup). |
| B3 temporal | Corregido | `auth_pages.dart:70,306-325`; prueba UI temporal descartada. Se eliminó copia/selección para no dejar datos sensibles en portapapeles. |
| B4 matrícula | Corregido | `app_config.dart:10-15`, `.gitignore`, `config/local.example.json`, README. Sólo trim externo; ejemplo ficticio; ninguna matrícula real versionada. |
| B5 credenciales en errores | Corregido | `api_failure.dart:17-26`, `api_client.dart:265-289`; prueba B5 verifica que `toString` y `message` no revelan token ni cuerpo libre. |
| B6 formulario login | Corregido | `auth_pages.dart:95-175`, `session_controller.dart:168-213`; prueba UI conserva correo ante 401 y bloquea doble envío. |
| B7 documentación | Corregido | README, API_CONTRACTS, ARCHITECTURE, ACCEPTANCE_CRITERIA, IMPLEMENTATION_PLAN, DEPENDENCIES, H1_REPORT y este informe. |
| B8 mantenibilidad | Corregido | `app.dart` sólo compone dependencias y tema; widgets en `features/auth/auth_pages.dart`. `dart format lib test` ejecutado. |
| B9 validaciones | Corregido | `auth_pages.dart:200-245,370-405,510-570`; pruebas de confirmación registro/cambio y correo básico. Mínimo de seis caracteres conservado. |

## Evidencia RED → GREEN

- A1: prueba HTTP autenticada falló con estado `authenticated`; pasó al enlazar callback de 401 por generación.
- A2: prueba de cuenta falló al no hallar `Cambiar contraseña`; pasó al añadir navegación y confirmación.
- A3: pruebas 429/500/me ambiguo fallaron con `unauthenticated`; pasaron al conservar `validationPending`.
- M4: prueba de restore tardío falló al resucitar `authenticated`; pasó al invalidar resultados de generaciones antiguas. La carrera de escritura lenta y 401 tardío también pasan.

## Cobertura de módulo I

| Requisito | Estado |
|---|---|
| Registro, login, recuperación y clave temporal | UI y contrato simulado; sin operación real. |
| Cambio obligatorio y voluntario | UI y controlador; se revalida `/auth/me` después del cambio antes de conceder acceso. |
| Sesión, expiración, restauración y logout | Almacenamiento seguro, generación y bloqueo conservador; pruebas de carrera principales. |
| Manejo de errores, 429 y formularios | Implementación local; pruebas de rutas principales; pendientes de cobertura fina indicados arriba. |
| Android | Permiso Internet, backup y extracción; APK debug compilado. |

## Validación y estado

- `dart format lib test`: aplicado.
- `flutter analyze`: **sin hallazgos**.
- `flutter test`: **42/42**, corrida final después de `dart format`.
- `flutter build apk --debug`: **correcto**, `build/app/outputs/flutter-apk/app-debug.apk` ignorado.
- Espacio libre C: antes 7,765,045,248 bytes; después de la compilación final 3,525,763,072 bytes.
- Git: modificaciones de H1/H1.B sin staging; `main` sobre commit base; no push.

## Riesgos y contratos pendientes

- `/auth/me`: esquema de usuario no completo. Una respuesta ambigua deja la sesión pendiente, sin acceso privado.
- Cambio de clave: cuerpo exitoso y vigencia del token no documentados. Se consulta `/auth/me` tras el cambio; fallos conservan bloqueo.
- Matrícula: ejemplos oficiales muestran ocho dígitos sin guion, pero la aceptación concreta se confirmará con la primera prueba autorizada. No se prueban variantes automáticamente.
- El bloqueo 429 por acción es decisión local; no se presupone que refleje el ámbito de cuota del servidor.
- La compilación debug carece de matrícula real por diseño. No se probó un emulador/Android con autenticación remota.

## H1.1: observación manual controlada propuesta

1. Revisar que `config/local.dev.json` contiene sólo el valor local autorizado y está ignorado. Ejecutar en Android con `--dart-define-from-file=config/local.dev.json` después de autorización específica para llamadas reales.
2. Para cada operación autorizada registrar únicamente método, ruta, HTTP, nombres de campos, tipos y presencia/ausencia; nunca tokens, matrícula, contraseñas, temporal, headers completos ni datos personales.
3. Observar estructura de `GET /auth/me` tras login y tras reinicio; registrar tipos, no valores. Confirmar expiración y bandera obligatoria.
4. Observar status y estructura del cambio de clave; comprobar si el token previo sigue válido mediante `GET /auth/me` sólo cuando esté autorizado. Detenerse ante contradicción.
5. Probar cierre y error de red con cuenta de prueba autorizada; redactar hallazgos sin credenciales. Ningún endpoint de emisión pertenece a H1.1.
