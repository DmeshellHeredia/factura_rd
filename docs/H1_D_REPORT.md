# H1.D — Correcciones residuales y preparación de H1.1

Fecha: 26 de noviembre de 2026 (America/Santo_Domingo). Rama `main`, commit base `bcb1cc33925ba936789f9fcad329289706cd7099`. H1/H1.B/H1.D permanecen como cambios locales sin staging, commit ni push. No se llamó al API real, no se compiló APK y no se borraron archivos.

## Resultado de los hallazgos

| Hallazgo | Estado | Corrección y evidencia |
|---|---|---|
| N1, prueba de cambio voluntario | Corregido | La prueba de fallo remoto exige el campo exclusivo `Contraseña actual`; la de éxito comprueba regreso a cuenta, desaparición del campo y mensaje de actualización. `test/app_test.dart`. |
| N2, 429 en `/auth/me` | Corregido localmente | Restauración, reintento manual y revalidación posterior al cambio respetan la espera. `Reintentar` queda deshabilitado durante ella; después requiere acción manual. Pruebas de controlador y widget con reloj controlado. |
| N3, eliminación local fallida | Corregido con límite explícito | Logout e invalidación marcan la eliminación pendiente antes de borrar el token. El reintento intenta únicamente el borrado; la restauración tras reinicio comprueba la marca antes de leer/revalidar la sesión. La interfaz distingue fallo de validación, lectura segura y eliminación. Pruebas de logout remoto fallido, borrado fallido, reintento y reinicio simulado. |
| M2, límite de autenticación | Corregido como política local conservadora | Un 429 en registro, login o recuperación bloquea las tres operaciones hasta el vencimiento. No se presupone que ésta sea la clave real de cuota del servidor. |

Se conservan `Retry-After`, `reintentar_en` y espera local predeterminada de 60 segundos cuando no hay demora válida. No hay reintentos automáticos ni dependencias nuevas. Un 401 durante cambio de contraseña se probó con `ApiClient` real y adaptador HTTP simulado. También se cubren cambio obligatorio exitoso con persistencia de `mustChangePassword=false`, revalidación 401 o ambigua, expiración previa a enviar solicitud autenticada, y lectura efectiva de `Retry-After`.

La marca de invalidación se almacena como clave separada dentro de `flutter_secure_storage`; no contiene token ni contraseña. Si fallan simultáneamente la escritura de esa marca y el borrado del token, la ejecución actual mantiene el acceso bloqueado, pero **no puede garantizarse** el bloqueo después de reiniciar. Si la marca se escribió y el borrado falla, el siguiente arranque bloquea la restauración e intenta completar la eliminación. Un fallo de eliminación se muestra como pendiente; no se informa que el cierre local persistente terminó bien.

## Validación

| Comando | Resultado |
|---|---|
| `dart format lib test` | 15 archivos revisados; 0 cambios adicionales. |
| `flutter analyze` | Sin hallazgos. |
| `flutter test` | **55/55 pruebas correctas**, sólo mocks y adaptadores simulados. |
| `git diff --check` | Sin errores; Git avisó conversiones CRLF/LF de cuatro archivos. |
| `git status --short` | Cambios locales H1/H1.B/H1.D; no hay staging. |

No se ejecutó `flutter build apk` ni `flutter clean`. El APK debug existente precede H1.D y está desactualizado respecto del código actual.

## Diagnóstico de almacenamiento

Espacio libre exacto de C: al iniciar la inspección: **2,407,157,760 bytes**. En la medición final: **11,139,231,744 bytes**. La variación ocurrió sin borrados de esta intervención; no se atribuye a una causa determinada. Los tamaños siguientes son inventario de lectura y estimaciones máximas de espacio que podría recuperarse tras evaluar dependencias y obtener autorización. No deben sumarse como una limpieza aprobada.

| Ruta | Tamaño (bytes) | ¿Regenerable? | Recuperación potencial y condición |
|---|---:|---|---|
| `C:\ProyectosFlutter\factura_rd\build` | 2,160,961,324 | Sí, compilación del proyecto | Hasta 2,160,961,324; candidato principal tras consentimiento. |
| `C:\ProyectosFlutter\factura_rd\.dart_tool` | 117,127,529 | Sí, herramientas de Dart | Hasta 117,127,529; se recrea al resolver/analizar. |
| `%LOCALAPPDATA%\Pub\Cache` | 347,279,895 | Sí, con descarga posterior | Hasta 347,279,895; cache compartida. |
| `%USERPROFILE%\.gradle\caches` | 5,996,713,758 | Sí, con descarga posterior | Hasta 5,996,713,758; cache compartida. |
| `%USERPROFILE%\.gradle\wrapper` | 1,346,109,341 | Sí, con descarga posterior | Hasta 1,346,109,341; distribuciones compartidas. |
| `C:\flutter\bin\cache` | 1,828,389,093 | Sí, con descarga y reinstalación de binarios | Hasta 1,828,389,093; no recomendado para este paso. |
| `%USERPROFILE%\.android\avd\Pixel_7_2.avd` | 12,415,272,748 | **No íntegramente**: contiene datos de usuario del emulador | 0 recomendado sin revisión individual y copia de datos. |
| Android SDK `system-images` | 14,298,470,450 | Sí, con descarga posterior | Potencial condicionado a qué imágenes requieren los emuladores: Android 34, 3,257,678,932; 35, 2,266,184,850; 37.2, 8,774,606,668. |
| `C:\ProyectosFlutter\*\build` de otros 12 proyectos | 14,923,847,878 | Generalmente sí, al recompilar cada proyecto | Hasta 14,923,847,878; sólo inspeccionados, fuera del alcance de H1.D. |

Ninguna ruta de la tabla se modificó ni eliminó. El inventario de otros proyectos se presenta agregado para evitar publicar nombres locales ajenos a FacturaRD.

## Estado Git y preparación de H1.1

`main` continúa en el commit base indicado. `git diff --cached --name-only` está vacío. Las modificaciones de H1 y sus correcciones se preservaron sin staging. No hubo commit ni push en H1.D.

Antes de H1.1: revisar espacio disponible y, con autorización para una limpieza concreta si hiciera falta, liberar espacio; recompilar el APK para incluir H1.D; verificar la configuración local ignorada y preparar cuenta/dispositivo de prueba. Las operaciones reales de autenticación necesitan autorización específica de H1.1 y un registro de evidencia sin credenciales ni valores personales. Siguen sin confirmar el formato de matrícula aceptado, la estructura completa de `/auth/me`, el cuerpo exitoso del cambio de clave y la vigencia del token después del cambio. N4 queda fuera del alcance porque las versiones anteriores nunca almacenaron tokens reales; N5 se difiere a H7. H2 no se ha iniciado.
