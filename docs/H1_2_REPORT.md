# H1.2 — Cierre de autenticación y auditoría de publicación

Fecha: 29 de noviembre de 2026 (America/Santo_Domingo). Base previa `bcb1cc33925ba936789f9fcad329289706cd7099`, rama `main`. Este documento forma parte del cambio H1.2. El SHA final y el resultado del push se verifican en la ejecución de publicación; un documento dentro de su propio commit no puede contener de antemano ese SHA.

## Evidencia manual comunicada por el estudiante

P01–P09 fueron realizadas desde un Xiaomi Redmi Note 12 físico. La bitácora académica registró 20 llamadas: POST `/usuarios` 4 (dos 201, dos 409), POST `/auth/login` 5 (200), GET `/auth/me` 4 (200), POST `/auth/logout` 4 (200), POST `/auth/cambiar-clave` 2 (200) y POST `/auth/reset` 1 (200). Son 18 respuestas exitosas y dos conflictos. El portal muestra dos usuarios y cero clientes, productos, borradores y facturas. Dos intentos sin conexión no recibieron HTTP y no aparecen en el portal.

Se observaron registro, login, restauración tras force-stop, cambio voluntario, recuperación y cambio obligatorio con bloqueo persistente, logout sin restauración posterior y bloqueo privado sin conexión. El token usado continuó válido inmediatamente después de ambos cambios de clave, comprobado por GET `/auth/me` 200. La estructura y los tipos observados, sin valores, se detallan en [API_CONTRACTS.md](API_CONTRACTS.md) y [API_ENDPOINTS.md](API_ENDPOINTS.md). El formato configurado de matrícula de ocho dígitos sin guion fue aceptado.

No se verificaron expiración real del token, 401 autenticado real, ámbito exacto de cuotas ni respuesta ante contraseña actual incorrecta. Esos escenarios permanecen sin afirmaciones de validación física; las rutas de fallo relevantes tienen pruebas simuladas. UX01 se corrigió y probó con mocks, sin confirmación visual física integral aportada.

## Pendientes diferidos a H7

- UX02: revisar márgenes y alineación del mensaje de validación de sesión pendiente.
- UX02: distinguir visualmente logout local de invalidación remota no confirmada cuando no hay conexión.
- N5: reemplazar comparaciones frágiles de textos de mensajes por estados tipados.
- Revisión visual integral de autenticación, incluida la confirmación física completa de UX01.

La marca de invalidación del almacenamiento seguro bloquea la restauración tras un borrado pendiente. Si fallan simultáneamente la escritura de la marca y la eliminación del token, no se puede garantizar el bloqueo después de reiniciar; la ejecución actual conserva el acceso bloqueado. Esta limitación residual sigue documentada.

## Auditoría antes de publicación

Se revisaron los cambios tracked y untracked propuestos para H1.2, incluidos código, pruebas, configuración de ejemplo, Android y documentación. La lista de candidatos previa a este informe contenía 59 archivos y aproximadamente 305 KB. La búsqueda de patrones de matrícula local, credenciales GitHub, claves privadas, rutas personales y tokens reales no produjo coincidencias. Los correos de pruebas usan dominios ficticios. No se incorporan capturas ni logs del portal con datos personales.

`config/local.dev.json` y el APK debug están ignorados por Git. `config/local.example.json` contiene sólo un valor ficticio. Los patrones de ignore excluyen `.env`, keystores, claves, build y cachés. La especificación OpenAPI completa y el código de la muestra permanecen en copias locales ignoradas; el repositorio sólo conserva referencias y resúmenes derivados. No se detectaron binarios nuevos destinados al commit.

`origin` apunta a `https://github.com/DmeshellHeredia/factura_rd.git`. Antes del staging y nuevamente antes del commit, `origin/main` permanecía en la base previa exacta. No se utilizará force push. Se inspeccionaron nombres, estadísticas y contenido del diff staged; la búsqueda de patrones sensibles sobre el índice no encontró coincidencias.

## Validación local

- `flutter analyze`: sin incidencias.
- `flutter test`: **59/59** pruebas correctas, sin solicitudes al API real.
- `git diff --check`: sin errores de espacios; Git avisó conversiones de finales de línea en archivos existentes.
- Configuración local, APK y OpenAPI completo: fuera del staging.

H2 sólo comenzará tras confirmar commit, push, sincronización con `origin/main` y worktree limpio. Su código y documentación posteriores quedarán locales sin staging, commit ni push.
