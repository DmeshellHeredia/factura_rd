# Auditoría previa a publicación — H0.1

Fecha: 26 de noviembre de 2026. Alcance autorizado: revisar la base H0 aprobada, preparar commit inicial y publicar en `main` de [DmeshellHeredia/factura_rd](https://github.com/DmeshellHeredia/factura_rd), sin force push. Se autoriza mantener visibilidad pública. **H1 no está iniciado.**

## Estado previo y contenido permitido

Se confirmó directorio correcto, rama main, origin esperado y remoto perteneciente a DmeshellHeredia, público y vacío (sin refs). No existía commit local ni staging previo. Los archivos candidatos corresponden a la base Flutter Android, prueba de arranque, configuración y documentación H0; no se identificó trabajo de otro módulo. Se comprobó espacio disponible antes de proceder.

## Seguridad y minimización

- Revisión de archivos candidatos, configuraciones Android/Dart, documentación y búsquedas de patrones de tokens GitHub/JWT, claves privadas, asignaciones de credenciales y rutas personales. Los hallazgos documentales se distinguieron de secretos reales, sin divulgar sus valores.
- No se identificaron credenciales reales en los candidatos. Los ejemplos de contraseñas/tokens del OpenAPI público no se reutilizan ni se publican en el inventario derivado.
- Matrícula omitida del repositorio público por minimización, aunque no se considera un token secreto. Conservado el pendiente funcional sobre formato con/sin guion.
- Rutas absolutas personales y detalles innecesarios del entorno retirados de README, requisitos e informe H0; instrucciones de clonación portables.
- `.env`, claves/firma, configuración local, cachés, APK/AAB y otros artefactos están excluidos. La configuración Gradle solo referencia la firma debug de desarrollo; no contiene una clave ni contraseña de firma. Firma definitiva queda para H7/H9.
- Los cinco PNG del launcher coinciden byte por byte con los de la plantilla Flutter instalada. No contienen fotos personales; el avatar final está pendiente.
- El commit debe usar identidad pública GitHub y correo noreply, sin exponer correo personal ni cambiar configuración global.

Esta es una auditoría de contenido y alcance, no una garantía absoluta contra todas las formas posibles de secretos. Antes del commit se revisan nuevamente los blobs staged; cualquier secreto real o cambio del remoto respecto al estado vacío obliga a detener la publicación.

## Exclusiones y documentación derivada

| Archivo o grupo | Tratamiento |
|---|---|
| `docs/sources/openapi.yaml` | Solo local e ignorado; no se identificó licencia/autorización clara para redistribuirlo |
| `docs/sources/generate_inventory.py` | Solo local e ignorado; producía una reproducción integral de schemas |
| HTML/JS de la muestra | Ignorados; código ajeno y ejemplos públicos innecesarios para la aplicación |
| `docs/API_ENDPOINTS.md` | Sustituida reproducción extensa por inventario derivado de 59 operaciones y cuatro alias PATCH, sin ejemplos de credenciales ni schemas completos |
| `docs/sources/README.md` | Referencias oficiales, procedencia y límites; no requiere archivos excluidos para clonar/compilar |
| README, REQUIREMENTS, API_CONTRACTS, H0_REPORT | Datos personales innecesarios retirados; estado de privacidad y alcance aclarados |
| IMPLEMENTATION_PLAN y ACCEPTANCE_CRITERIA | Distinción entre cierre histórico H0 y publicación H0.1; H1 pendiente; declaración académica antes de H9 |
| Build/IDE/SDK local/archivos de firma | Ignorados; no forman parte del commit |

No se interpreta que el acceso público a OpenAPI conceda permiso de redistribución. Se conserva el enlace oficial y los hechos técnicos necesarios para planificar el proyecto. Los campos y respuestas incompletos siguen explícitamente pendientes; no se sustituyen por contratos inventados.

## Coherencia académica

El estudiante aportó la transcripción de un aviso del foro, respaldado según su relato por una captura no pública. No se accedió al portal ni se inspeccionó/publicó la captura. REQUIREMENTS.md documenta máximo 15/20 individual según foro frente a −3 puntos (máximo teórico 17/20) según mandato; diferencias sobre no declaración/separación y declaración antes del 5 de diciembre de 2026. Confirmación del profesor pendiente. Esta discrepancia no modifica la rúbrica funcional ni bloquea H0.1.

## Validación técnica previa

| Comando | Resultado H0.1 |
|---|---|
| `flutter analyze` | Exit 0, sin incidencias; 7.1 s reportados |
| `flutter test` | Exit 0, una prueba aprobada |

Pub informa cuatro paquetes transitivos con versiones nuevas fuera de las restricciones actuales; no se alteraron dependencias para eliminar el aviso. No cambió el código de aplicación en H0.1, por lo que el APK debug compilado en H0 sigue siendo evidencia histórica; esta etapa no afirma una nueva compilación.

## Control del commit y publicación

Solo se permite staging de archivos revisados. Antes de commit: `git diff --cached --check`, `--stat`, `--name-only` y lectura del contenido staged, incluidas exclusiones y enlaces documentales. Se registra localmente el árbol auditado para comparar exactamente el commit y el árbol remoto después del push.

Mensaje autorizado: `chore: initialize FacturaRD and document project requirements`. Push autorizado: `git push -u origin main`, sin force. Volver a verificar remoto vacío inmediatamente antes de publicar. Tras el push: comparar SHA y árbol local/remoto, upstream, worktree limpio, README público y ausencia de artefactos. El SHA y el resultado final se entregan en el informe de la sesión, evitando una modificación posterior del commit solo para insertar su propio identificador.

## Pendientes para H1

Autorización de H1; formato de matrícula; contrato completo de `/auth/me` y persistencia de cambio obligatorio; selección/resolución de dependencias de sesión y pruebas Android. La confirmación académica del profesor queda pendiente por separado. No se registraron usuarios, iniciaron sesiones, recuperaron contraseñas ni realizaron mutaciones contra el API del curso.
