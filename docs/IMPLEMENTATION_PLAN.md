# Plan de implementación de FacturaRD

> H1 y H2 se publicaron. H2.1 recibió validación física P01–P12 del estudiante. H3 y H4 se implementaron localmente: una E31 fue aceptada por DGII, dos E32 fueron recibidas y rechazadas posteriormente, y H4.C confirmó físicamente el enlace temporal. Cualquier emisión adicional requiere autorización separada; no se autoriza una tercera E32.

**Objetivo:** cubrir los ocho módulos de la rúbrica y entregar APK, video, PDF y defensa antes del 9 de diciembre de 2026.

**Arquitectura:** Flutter Android modular, controladores por funcionalidad y repositorios concretos. Red y sesión compartidas; sin backend propio.

**Base:** [REQUIREMENTS.md](REQUIREMENTS.md), [API_CONTRACTS.md](API_CONTRACTS.md), [ARCHITECTURE.md](ARCHITECTURE.md). Pila: Flutter/Dart; dependencias se incorporan por hito según [evaluación](DEPENDENCIES.md).

**Ejecución:** H0 y H0.1 están cerrados. H1.2 reúne P01–P09 aprobados según evidencia comunicada por el estudiante y UX01 probado con mocks. H2.1 reúne P01–P12 de clientes/productos aprobados en el teléfono y H2.2 consolida la evidencia. H3.C quedó validado físicamente; la E31 alcanzó aceptación DGII y la aceptación E32 sigue bloqueada por el resultado externo observado. H4.1 aprobó historial, detalle, PDF y ambos mapas; H4.C resolvió H4-LINK-01 y confirmó un solo POST con reapertura de la hoja desde memoria. Paginación real con varias páginas y caducidad del enlace siguen pendientes. H5 aprobado físicamente; H6 aprobado física y automáticamente. H7 aprobado físicamente; H8–H9 no han comenzado. UX02–UX06, N5, B9 y revisión visual de autenticación se difieren a H7. Antes de cada hito actualizar contratos pendientes y revisar criterios. Fechas propuestas, no calendario oficial confirmado; zona America/Santo_Domingo.

## Restricciones globales

- Android `com.dmeshell.facturard`; matrícula académica fuera del repositorio público, formato de ocho dígitos sin guion confirmado en P01.
- Mandato prevalece; usar Authorization sin Bearer, sesiones seguras y GPS real.
- Pruebas automáticas con mocks; sin emisiones automatizadas ni retries de emisión.
- No servicios de pago, backend propio ni extras iniciales.
- No copiar la muestra; no registrar secretos; mantener validación HTTPS.
- No publicar/cambiar privacidad del remoto sin la instrucción correspondiente.

**Acción académica temprana, fuera de las mutaciones de H0.1:** el estudiante debe atender la declaración antes del 5 de diciembre de 2026 según el aviso del foro que transcribió. No esperar a H9 para declararse. Confirmar con el profesor la discrepancia 15/20 frente al máximo teórico 17/20 del mandato; ver REQUIREMENTS.md.

## Foco de revisión y pruebas

| Riesgo | Hito que lo verifica | Resultado esperado |
|---|---|---|
| 401 simultáneos y sesión temporal tras reinicio | H1 | Una transición al login; ninguna ruta privada si debe cambiar clave. |
| RNC/códigos con ceros, resultados vacíos y respuestas parciales | H2 | Strings intactos; estados vacíos explícitos; sin cast inseguro. |
| Doble toque, timeout tras envío, permiso GPS negado | H3 | Una sola emisión; incertidumbre visible; no reintento ni coordenadas ficticias. |
| Historial supera una página, PDF binario, enlace 410 | H4 | Todas las páginas consultables; PDF abre; expiración manejada sin filtrar token. |
| Cámara cancelada/Activity destruida y adjunto demasiado grande | H5 | Recuperación/cancelación segura; tamaño validado antes de upload. |

## H0 — Preparación y auditoría (26 noviembre)

Dependencias: fuentes oficiales públicas y herramientas existentes. Archivos: documentación `docs/`, README, plantilla Android, `lib/main.dart`, `lib/app.dart`, `test/app_test.dart`, configuración de análisis/Git. Interfaces: `FacturaRdApp` como raíz mínima, sin servicios de negocio.

- [x] Auditar disco, herramientas, doctor, dispositivos, directorio y GitHub.
- [x] Consultar mandato, rúbrica, API, OpenAPI y código público de muestra sin login.
- [x] Documentar contratos y huecos, requisitos, decisiones, matriz y plan.
- [x] Inicializar Android, nombre/identificador, rama main, ignore y aplicación mínima.
- [x] Ejecutar analyze, test y build debug; registrar resultados reales.
- [x] Revisar estado Git y whitespace final, sin commit/push; dejar informe H0.

Riesgos: 9 GB libres iniciales, remoto público preexistente, documentación incompleta, restricciones de red de la sesión. Cierre: base compilable + documentos revisables + pendientes explícitos, cero mutaciones API. No requiere resolver contratos privados ni comenzar H1.

## H1 — Autenticación (H1.2 validado manualmente)

Depende de H0. Confirmar matrícula de transporte y esquema `/auth/me`. Agregar dio/provider/flutter_secure_storage tras resolver compatibilidad. Crear `core/api/`, `core/storage/`, `features/auth/`, composición de sesión en `app.dart` y guardas en `core/routing/` cuando sean necesarias. Producir estado de sesión y cliente API inyectables para H2–H6.

- [x] Implementar fixtures de registro/login/reset/cambio/logout/me y tests de 401/429, error de transporte, temporal de un uso y expiración.
- [x] Implementar registro y login con Authorization matrícula; guardar token seguro, restaurar sesión y limpiar en logout/401.
- [x] Implementar recuperación que muestra temporal y bloqueo de módulos hasta cambio exitoso, incluso tras reinicio.
- [x] Validar formularios, navegación atrás, error del servidor y logout sin conexión; verificar en Android físico mediante P01–P09.

Riesgos: matrícula con guion, respuesta me no tipada, backups/restauración de secure storage. Cierre: todos los criterios I pasan con mocks y evidencia manual autorizada; ningún secreto en logs, ninguna ruta privada accesible sin sesión válida.

## H2 — Clientes y productos (validación H2.1 completada)

Depende de H1; catálogos, RNC y schemas CRUD revisados. Crear `features/clients/`, `features/products/`, modelos de catálogos compartidos solo donde se utilicen. Produce selección de clientes/productos para H3.

- [x] Modelar IDs/RNC como strings, nulos documentados, búsquedas vacías y paginación inicial 20 con mocks.
- [x] Implementar listas con búsqueda explícita, crear/editar/eliminar, formularios y confirmación de borrado.
- [x] Añadir búsqueda RNC por acción del usuario y catálogos oficiales sin códigos locales inventados.
- [x] Validar P01–P12, catálogos y CRUD de ambas entidades en el dispositivo; documentar POST/GET/PUT/DELETE observados y el HTTP 422 `NOMBRE_REQUERIDO`.

Riesgos residuales: PUT estrictamente parcial, borrado de RNC existente, coexistencia de dos productos sin código, paginación no vacía y otros errores no comprobados. La longitud mínima de `nombre` no está documentada; UX04 mostrará el motivo de 422 en H7. CRUD de ambas entidades, RNC y llamadas de bitácora fueron comprobados por el estudiante; las 76 llamadas adicionales incluyen revalidaciones de sesión.

## H3 — Emisión (implementación local 2 diciembre)

Depende de H1/H2, GPS físico y contratos de cálculo. Crear `features/invoices/` con modelos, repositorio y controladores de composición/seguimiento. Añadir geolocator. Produce factura/id y estado para H4/H5.

- [x] Implementar cálculo simulado con tasas 18/16/0, cantidades, descuentos y errores de validación; mostrar totales del API.
- [x] Construir selección 31/32, cliente/productos, cantidades y resumen previo.
- [x] Integrar GPS foreground con manejo de permisos/GPS desactivado y bloqueo sin coordenadas válidas; pendiente comprobarlo físicamente.
- [x] Proteger doble envío; conservar resultado incierto sin retries; polling cada 3 s con pausa por 429.
- [ ] Validar en teléfono 201 con estado DGII, 502/503 si ocurren naturalmente y salida de pantalla; emitir solo después de autorización específica H3.1. Los casos se cubren con mocks.

Riesgos: disponibilidad DGII/certificado del curso, duplicación, redondeo no documentado y aceptación del receptor. Cierre: 31 y 32 con total previo, ubicación real, resultado final y evidencia en bitácora; pruebas automatizadas sin red real.

## H4 — Historial, PDF y mapa (1 diciembre)

Depende de H3 y sesión H1. Extender invoices con listado, detalle, mapa y manejo PDF. Añadir flutter_map/latlong2/share_plus/url_launcher cuando se validen versiones; elegir mecanismo local Android para abrir PDF autenticado sin introducir un visor interno extra.

- [ ] Probar dos o más páginas, detalle con items, vacíos, 404 y cancelación de carga.
- [ ] Descargar PDF como bytes con token; verificar apertura en dispositivo y manejo de archivo inválido/sin lector.
- [ ] Crear enlace temporal solo por acción explícita del usuario y compartirlo sin token de sesión; probar 410.
- [ ] Mostrar marcador por factura cargando páginas necesarias; validar coordenadas y atribución/proveedor gratuito de tiles.

Riesgos: apertura de PDF privado, disponibilidad de lector, políticas de tiles, enlaces públicos expirados. Cierre: historial completo navegable, PDF abre, compartir funciona y mapa refleja ubicaciones reales; evidencia correspondiente.

## H5 — Dashboard y fotografías (2 diciembre)

Depende de H1/H3/H4. Crear `features/dashboard/`, `features/profile/`; adjuntos en invoices. Agregar fl_chart e image_picker.

- [ ] Presentar resumen total/ITBIS/cantidad y un gráfico con datos de estadisticas; probar cero facturas.
- [ ] Seleccionar/capturar foto perfil, comprimir y subir campo foto; actualizar avatar.
- [ ] Adjuntar foto en factura con campo archivo y categoria foto; listar resultado.
- [ ] Probar cancelación, Activity destruida, MIME inválido, tamaño 6 MB, límite de 5 adjuntos y 413/409/429.

Riesgos: memoria/cámara Android, URLs públicas y tamaños. Cierre: módulos V y VI completos con prueba física; no se necesita nota de crédito, firma ni QR para esta elección.

## H6 — Contenido y comunidad (3 diciembre)

Depende de H1. Crear news/videos/forum por funcionalidad; reutilizar API y widgets existentes.

- [ ] Noticias lista/foto/detalle; probar foto nullable, vacío, 404 y paginación.
- [ ] Videos miniatura y reproducción de URL oficial; comprobar comportamiento con/sin aplicación externa.
- [ ] Foro lista/detalle/respuestas, formulario de pregunta y respuesta, validación y errores.
- [ ] Completar contratos de respuestas POST aún abiertos antes de depender de campos devueltos.

Riesgos: servicios externos de video/noticias, paginación de foro incompleta. Cierre: los cuatro flujos de VII son demostrables, sin publicaciones de prueba automáticas.

## H7 — Calidad y presentación (4–5 diciembre)

Depende de H1–H6. Revisar todas las pantallas; producir iconos finales en recursos Android, pruebas en test/integration_test y evidencia de accesibilidad/errores.

- [ ] Unificar tema, espaciado, contraste, navegación y carga/errores/vacíos; validar teclado y tamaños de texto.
- [ ] Resolver UX03: overflow horizontal del listado de clientes tras borrar; probar alturas reducidas, teclado y orientación sin bloquear rotación.
- [ ] Resolver UX04: aprovechar `error` y `codigo` de 422 con mensajes seguros y validaciones locales solo para restricciones confirmadas; conservar el formulario.
- [ ] Resolver UX05: destacar los errores de GPS junto a la acción de emisión, con instrucciones accesibles y sin usar una emisión real como prueba del permiso.
- [ ] Resolver UX06: presentar claramente recepción HTTP, rechazo fiscal final y error de consulta; mostrar el motivo DGII sanitizado sin mensajes contradictorios.
- [ ] Formatear importes RD$ con dos decimales sin sustituir los valores calculados por el servidor.
- [ ] Preparar la etiqueta «Descuento (RD$)» y verificar su unidad mediante `/facturas/calcular` antes de declararla como contrato confirmado.
- [ ] Revisar UX02, N5 y B9 junto con las regresiones de autenticación.
- [ ] Incorporar cara/avatar del estudiante al icono con recurso suministrado/autorizado.
- [ ] Probar flujos simulados completos, reinicio, permisos, sin red y expiración; analyze/test/build.
- [ ] Ensayar APK en teléfono distinto, revisar permisos y preparar firma de entrega sin versionar claves.

Riesgos: icono aún no disponible, firma/instalación, regresiones entre módulos. Cierre: VIII completo y ocho módulos obligatorios aprobados en matriz; paquete instalable y demostración preparada.

## H8 — Extras y validación final (6–7 diciembre)

Depende de H7. **La parte de extras queda desactivada salvo autorización explícita.** No sacrificar criterios de rúbrica ni evidencia por extras.

- [ ] Reejecutar pruebas pertinentes y recorrido manual completo, comprobar bitácora y corregir defectos.
- [ ] Validar APK candidato, versión, nombre, icono y enlaces previstos; contrastar matriz con evidencia.
- [ ] Solo si se autoriza y sobra tiempo, escoger un extra con contrato/pruebas y revalidar regresiones; si no, cerrar sin extras.

Riesgos: ampliación de alcance, límites DGII, cambios de API. Cierre: candidato final estable y todos los criterios obligatorios/evidencias listos; extras no condicionan el cierre.

## H9 — Entrega académica (8–9 diciembre)

Depende de H8, datos personales, acceso del evaluador y autorización de publicación. Archivos futuros de entrega en directorio dedicado, separados de secretos.

- [ ] Comprobar la evidencia de la declaración realizada antes del 5 de diciembre, según aviso transcrito, y confirmar calendario oficial (la declaración debe atenderse antes de H9).
- [ ] Grabar video explicando aporte y demostrando módulos; preparar defensa y código.
- [ ] Preparar PDF con nombre, matrícula, foto y tres enlaces/QR: repositorio, APK y video.
- [ ] Verificar URLs desde sesión ajena, descargar e instalar APK en otro teléfono y probar QR.
- [ ] Entregar por canal indicado por profesor y asistir a defensa; confirmar recepción.

Riesgos: repositorio privado inaccesible o público antes de revisión, archivos sin permisos, enlace caído, falta de inscripción, penalización individual. Cierre: APK/video/PDF accesibles y entrega confirmada antes de la fecha; defensa según horario oficial.

## Ruta crítica y margen

H0 → H1 → H2 → H3 → H4 → H5 → H7 → H8 → H9. H6 depende de H1 y se integra antes de H7. La matrícula y `/auth/me` deben resolverse al abrir H1; el teléfono físico antes de H3. Usar 6–7 diciembre para correcciones, no comprometer extras. Si hay retraso, conservar los ocho módulos y la entrega; nunca eliminar un requisito para incorporar un extra.

Actualización H5 local: Inicio incorpora estadísticas y gráfico; Cuenta permite foto de perfil y el detalle de factura adjuntos con confirmación previa. H5.1 fue aprobada físicamente; ver [H5_REPORT.md](H5_REPORT.md). H6 fue aprobado física y automáticamente; ver [H6_REPORT.md](H6_REPORT.md). H7 fue aprobado físicamente; ver [H7_REPORT.md](H7_REPORT.md).
