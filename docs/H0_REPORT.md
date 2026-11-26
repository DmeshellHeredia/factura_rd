# Informe H0 — FacturaRD

Fecha: **26 de noviembre de 2026**, America/Santo_Domingo. H0 prepara una base mínima de Android y documentación; **H1 no se ha iniciado**.

Este informe conserva el resultado histórico de H0, previo al commit inicial. En H0.1 se aprobó su publicación, se retiraron identificadores personales innecesarios y se excluyeron fuentes completas de terceros. El estado de auditoría posterior se documenta en [H0_1_AUDIT.md](H0_1_AUDIT.md); la visibilidad pública ya está autorizada.

## 1. Estado del entorno

Directorio existente y vacío antes de inicializar; no había proyecto ni repositorio local que sobrescribir. Se comprobó espacio suficiente para la base y su compilación. Vigilar crecimiento de cachés antes de siguientes hitos; los datos precisos del disco local no son necesarios en el repositorio público.

| Herramienta | Resultado observado |
|---|---|
| Flutter | Stable 3.47.7 |
| Dart | 3.13.5 |
| Git | 2.52.0.windows.1 |
| Android SDK | Build-tools 36.0.0; doctor enumera plataforma android-37.0 |
| Java | JBR Android Studio, OpenJDK 25.0.3; objetivo Java 17 |
| Doctor | `flutter doctor -v`: No issues found; licencias Android aceptadas |
| Dispositivos | Windows, Chrome y Edge; ningún Android conectado |
| Emuladores | Un emulador Android disponible, no iniciado por H0 |
| GitHub CLI | Autenticación comprobada sin guardar credenciales en documentos |

ADB no estaba en PATH, pero Flutter encuentra el SDK correctamente; no se cambió PATH global. No se reinstalaron herramientas. Las verificaciones necesarias finalizaron sin bloqueos técnicos.

## 2. Fuentes oficiales consultadas

[Mandato](https://factura.ia3x.com/final/), [rúbrica](https://factura.ia3x.com/final/#rubrica), [API](https://factura.ia3x.com/apix), [Swagger](https://factura.ia3x.com/apix/docs/), [OpenAPI](https://factura.ia3x.com/apix/docs/openapi.yaml), [muestra](https://factura.ia3x.com/final/app/) y su JavaScript público. Inspección estática, sin login. Hashes y alcance en [sources/README.md](sources/README.md).

## 3. Endpoints identificados y verificados

**59 operaciones formales sobre 42 rutas**, cuatro alias PATCH mencionados en prosa y la entrada pública GET `/apix` observada por separado. Se cubren autenticación, CRUD, RNC, catálogos, cálculo, emisión, historial, PDF, compartir, estado, fotografías, estadisticas, noticias, videos y foro; extras se catalogan sin implementarlos.

[API_ENDPOINTS.md](API_ENDPOINTS.md) conserva un inventario derivado por operación; los esquemas completos remiten a la fuente oficial. [API_CONTRACTS.md](API_CONTRACTS.md) explica reglas y decisiones. «Verificado» significa cotejado con documentación oficial, no ejecutado contra cuentas reales. No se realizaron registros, sesiones, reset, publicaciones, emisiones ni mutaciones contra el API del curso.

## 4. Contratos pendientes

Prioridad H1: formato aceptado de matrícula (con o sin guion), respuesta completa `/auth/me` y persistencia del cambio obligatorio. Luego: respuestas CRUD sin schema, required en PUT parcial, envoltura de catálogos, detalles de redondeo/cálculo, uid ante resultado incierto, paginación del foro y respuestas POST/noticia detalle. Errores o tipos no publicados permanecen pendientes; no se inventan.

## 5. Decisiones arquitectónicas

Modularidad por funcionalidad, controladores ChangeNotifier/provider y repositorios concretos propuestos; navegación Flutter y cliente Dio en H1; token en secure storage. Sin capas innecesarias ni carpetas vacías de futuro. H0 solo incluye raíz MaterialApp y arranque. Para VI se eligen foto perfil y fotografía adjunta; sus contratos sí están publicados. Pruebas futuras con mocks, GPS real para emisiones manuales y ningún retry automático de emisión.

## 6. Archivos creados o modificados

Todo es nuevo respecto al directorio inicial vacío; se ajustaron archivos recién generados por Flutter:

- `lib/main.dart`, `lib/app.dart`, `test/app_test.dart`: arranque, identidad y prueba mínima.
- `android/`: plantilla Android, MainActivity bajo `com/dmeshell/facturard`, namespace/applicationId `com.dmeshell.facturard`, etiqueta FacturaRD; configuración Gradle de la plantilla instalada.
- `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `.metadata`, `.gitignore`, `.gitattributes`: proyecto, dependencias básicas y exclusiones.
- `README.md` y ocho documentos de docs: REQUIREMENTS, API_CONTRACTS, API_ENDPOINTS, ARCHITECTURE, IMPLEMENTATION_PLAN, ACCEPTANCE_CRITERIA, DEPENDENCIES y este H0_REPORT.
- `docs/sources/README.md`: procedencia y referencias públicas. El YAML completo y su generador original se conservaron solo localmente, excluidos de publicación en H0.1 por no identificar autorización clara de redistribución.
- `.git/` inicializado, configuración local de origin; artefactos build, cachés, IDE y copias HTML/JS de muestra ignorados.

No se crearon módulos funcionales, integration_test vacío ni assets ficticios. Icono sigue siendo el generado por Flutter; avatar final es requisito H7.

## 7. Dependencias evaluadas

Los diez paquetes solicitados fueron evaluados mediante Context7 y fuentes primarias: dio, provider, flutter_secure_storage, geolocator, flutter_map, latlong2, image_picker, fl_chart, share_plus, url_launcher. [DEPENDENCIES.md](DEPENDENCIES.md) compara requisitos con SDK instalado y explica restricciones. Solo Flutter, flutter_test y flutter_lints están instalados como dependencias directas. Compatibilidad conjunta/binaria de plugins se verificará al integrarlos; no se presenta como probada ahora.

## 8. Análisis, pruebas y compilación

| Comando | Resultado real |
|---|---|
| `flutter analyze` | Sin incidencias, «No issues found!», 64.5 s reportados |
| `flutter test` | Una prueba de arranque, «All tests passed!» |
| `flutter build apk --debug` | Éxito, assembleDebug 104.1 s; APK generado |
| `git status` | Rama main, sin commits, archivos nuevos sin staging |
| `git diff --check` | Exit 0, sin salida; como no hay archivos tracked, complementado con revisión de whitespace de archivos nuevos |

Revisión adicional: 40 archivos nuevos revisables por Git, sin espacios finales; enlaces locales de Markdown válidos; cobertura de las 59 operaciones comprobada contra YAML. `aapt dump badging` confirma dentro del APK `com.dmeshell.facturard`, etiqueta FacturaRD, versión 0.1.0+1, minSdk 24 y targetSdk 36.

Advertencias no bloqueantes: Java 25 informa acceso nativo restringido futuro; herramientas Android detectan XML SDK v4 con lector que anuncia hasta v3. Pub informa cuatro dependencias transitivas con versiones más nuevas fuera de sus restricciones. No se actualizaron dependencias del SDK ni se ocultaron advertencias: la compilación terminó correctamente.

APK debug: `build/app/outputs/flutter-apk/app-debug.apk`, **150,360,382 bytes (~143.4 MiB)**. Tamaño de debug no es objetivo de release. SHA-256:

```text
5AB173D5A90C3053760CC7EEBA74E880D2CBB733589E8694C6361A7AFE38EF7C
```

No se instaló ni ejecutó en un teléfono Android durante H0. Compilar y probar widget no demuestra aún GPS/cámara/PDF físicos.

## 9. Repositorio local y remoto

Al cierre histórico de H0: `main`, sin commits ni staging; origin apunta a `https://github.com/DmeshellHeredia/factura_rd.git`. El remoto existía público y vacío. H0 no creó remoto ni hizo commit/push. **En H0.1 el estudiante autorizó mantenerlo público y publicar el commit inicial tras auditoría**; ya no queda pendiente la decisión de privacidad.

## 10. Riesgos y bloqueos

- Trabajo individual: mandato aplica **−3 puntos**. No declarar modalidad antes del plazo: **−6**. Cambiar/abandonar grupo: **−4**. No se presume excepción.
- Actualización H0.1: el estudiante transcribió un aviso del foro que limita el trabajo individual a **15/20** y fija **−4** por grupo no declarado o separación, con declaración antes del **5/12/2026**. No se inspeccionó la captura ni se accedió al portal; ambas disposiciones y su discrepancia quedan en REQUIREMENTS.md, pendientes del profesor. Esto no bloquea H0.1.
- La fecha de entrega 9/12/2026 procede del usuario; confirmar calendario oficial. Atender la declaración antes del plazo comunicado sin esperar a H9.
- Confirmar matrícula antes de H1; no iniciar sesión con una normalización supuesta.
- Publicación pública autorizada en H0.1; contratos parcialmente especificados siguen pendientes.
- Se necesita teléfono Android para validación real y acceso al servicio/certificado del curso en H3.
- Espacio de disco limitado y advertencias de toolchain; actualmente no impiden el APK.
- Pub.dev interrumpió varias consultas; fuentes primarias/Context7 completaron evaluación documental. Integración futura todavía debe comprobar resolución y compilación.

No hay un bloqueo técnico que impida revisar la base H0. Los pendientes anteriores condicionan hitos posteriores y decisiones académicas, no se resuelven mediante operaciones remotas no autorizadas.

## 11. Criterios de cierre H0

Entorno auditado antes de inicializar; requisitos/rúbrica/contratos/arquitectura/plan/matriz/README preparados; aplicación mínima Android compilable; analyze/test/build satisfactorios; Git main sin commit/push; remoto conservado; cero mutaciones en API; dependencias futuras no instaladas; pendientes explícitos. El cierre no implica puntos de rúbrica ya obtenidos ni implementación H1.

## 12. Recomendaciones para H1

Confirmar formato de matrícula y contrato de restauración; atender declaración individual, discrepancia de evaluación y plazo del profesor. Después de autorización H1, incorporar solo Dio/provider/secure storage, preparar mocks de sesión (401, 429, clave temporal, reinicio y errores), implementar autenticación y validar en Android. No saltar a facturación ni realizar emisiones como prueba de login.
