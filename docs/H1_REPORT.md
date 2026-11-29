# H1 — autenticación y sesión

Implementación local, sin llamadas al API académico real ni credenciales.

- Cliente Dio limitado a `https://factura.ia3x.com/apix/`, sin `Bearer`, sin redireccionamientos y sin reintentos automáticos.
- La matrícula se configura con `--dart-define-from-file=config/local.dev.json`; el archivo local está ignorado y el ejemplo versionado es ficticio.
- Token, expiración y obligación de cambiar clave se almacenan con `flutter_secure_storage`; Android desactiva backups.
- La restauración exige `GET /auth/me` y bloquea áreas privadas ante red no validada. Los 401 obsoletos no cierran una sesión nueva.
- Las pruebas usan adaptadores y gateways locales; no se ejecutó registro, login, reset ni otra mutación remota.

H1.B agregó invalidación automática de 401 autenticado, generación de sesión, conservación de sesiones pendientes ante errores ambiguos y reglas Android de extracción. Pendientes de confirmación externa: aceptación de matrícula, esquema completo de `/auth/me`, cuerpo de cambio exitoso y vigencia de token tras cambio. Véase H1_B_REPORT.md.
