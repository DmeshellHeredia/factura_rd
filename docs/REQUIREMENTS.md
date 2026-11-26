# Requisitos de FacturaRD

Auditoría H0: 2026-11-26. Fuente de autoridad: [mandato](https://factura.ia3x.com/final/), [rúbrica](https://factura.ia3x.com/final/#rubrica) y [OpenAPI](https://factura.ia3x.com/apix/docs/openapi.yaml). El mandato prevalece sobre la muestra y las propuestas técnicas. Los requisitos siguientes se expresan en paráfrasis; los puntos y penalizaciones se conservan exactamente.

## Identidad y alcance

- Aplicación comercial **FacturaRD**, paquete Dart `factura_rd`, Android `com.dmeshell.facturard`.
- Proyecto individual de Aplicaciones Móviles del ITLA; matrícula reservada para la configuración académica y la entrega, no repetida en el repositorio público.
- Directorio de trabajo `factura_rd`, repositorio `DmeshellHeredia/factura_rd`, rama `main`.
- Fecha objetivo proporcionada por el estudiante: **9 de diciembre de 2026**, zona America/Santo_Domingo. El mandato consultado no especifica esa fecha ni la de inscripción: confirmar calendario del profesor.
- Visibilidad pública autorizada en H0.1 después de auditoría, sustituyendo la preferencia privada inicial. El remoto ya existía y estaba vacío en la comprobación previa a publicación.
- H0 solo prepara, documenta e inicializa una base compilable. H1–H9 están planificados, no implementados.

## Rúbrica completa y requisitos funcionales

Los puntos corresponden al módulo completo; no se inventa un reparto entre subrequisitos. La evaluación exige funcionamiento en el APK, defensa y llamadas visibles en la bitácora del portal.

| Módulo | Puntos | Requisitos obligatorios |
|---|---:|---|
| I Cuenta y sesión | 3 | Registro; login; recuperación mostrando clave temporal y forzando su cambio; cambio ordinario de clave; logout; persistencia de sesión entre aperturas; regreso al login ante token expirado/401. |
| II Clientes y productos | 3 | Listar y buscar ambos catálogos; crear, editar y eliminar; botón de consulta de RNC DGII al crear cliente. |
| III Emisión | 4 | Tipos 31 y 32; selección de cliente y productos/cantidades; totales calculados por API antes de emitir; GPS real; emisión; resultado DGII y consulta periódica hasta estado final. |
| IV Mis facturas | 3 | Historial con carga/paginación; detalle con items y estado; abrir PDF; compartir enlace/WhatsApp; mapa con marcador por factura. |
| V Dashboard | 2 | Inicio con total, ITBIS, cantidad y al menos un gráfico por día, mes o tipo. |
| VI Cámara y notas | 2 | Foto de perfil desde cámara o galería **y** al menos una alternativa: adjunto de foto/firma, nota de crédito o verificación QR. Se eligen **foto de perfil + fotografía adjunta a factura**, compatibles con OpenAPI. |
| VII Contenido y comunidad | 2 | Noticias con imagen, lista y detalle; videos con miniatura y reproducción; foro con lectura, preguntas y respuestas. |
| VIII Calidad y presentación | 1 | Diseño consistente y usable; icono con cara/avatar de cada integrante (uno en modalidad individual); carga visible; errores claros usando error del API; validación de formularios. |
| Total | **20** | Sujeto a penalizaciones y evaluación del profesor. |

La matriz detallada con pruebas y evidencias está en [ACCEPTANCE_CRITERIA.md](ACCEPTANCE_CRITERIA.md).

## Requisitos no funcionales y seguridad

1. Entrega Android instalable en teléfono del profesor; tecnología Flutter elegida por el estudiante, no impuesta por mandato.
2. Consumir exclusivamente el backend del curso para el negocio. Sin backend propio, servicios de pago ni funciones ajenas al alcance.
3. Autenticación con matrícula previa a login; token posterior en Authorization sin Bearer. Obtener token mediante login, almacenarlo de forma segura y excluirlo de código, logs y URLs.
4. Tratar contraseñas, clave temporal, datos personales y coordenadas como información sensible. HTTPS con validación normal de certificados.
5. Solicitar permisos de ubicación y obtener coordenadas reales al emitir; negar emisión si no se pueden obtener. No usar las coordenadas de ejemplo de la documentación.
6. Respetar 120 llamadas/min generales, 20/min de autenticación, fotos y RNC, 10 emisiones/min y 200/día; 429 exige mostrar espera. Detalles en contratos.
7. No automatizar emisiones ni reintentar emisiones automáticamente. TesteCF emite documentos reales de prueba, sin validez fiscal.
8. Interfaz con carga, vacío, error, cancelación y validación; tolerar desconexión, token vencido y permiso denegado sin perder control ni duplicar operaciones.
9. Pruebas automatizadas aisladas mediante mocks, nunca contra TesteCF. Evidencias manuales de bitácora en futuros hitos autorizados.
10. Código propio, entendible por el estudiante; se permite inspirarse en la muestra, no copiar su aplicación. Documentación y versiones reproducibles con lockfile.

## Reglas académicas y entregables

- El mandato admite equipos de **2, 3, 5 o 7** integrantes y contempla declarar trabajo individual. No se cambian integrantes después del plazo salvo autorización del profesor.
- Inscribir la modalidad en el Foro del Proyecto Final antes de la fecha anunciada. Tema con nombre del grupo y contenido con matrícula/nombre completo de cada participante. En modalidad individual también es obligatorio. **H0 no realiza esa publicación.**
- Usar matrícula del capitán inscrito; la demo no aporta evidencia para calificación.
- Mantener código en repositorio y copias de respaldo. En H0 no hay commit ni push por instrucción expresa.
- **APK** descargable mediante enlace público y QR, instalable en un teléfono distinto al del desarrollador. Si no se descarga o instala, no puede evaluarse.
- **Video** con emisión, respuesta DGII, PDF, mapa y demás módulos; cada integrante aparece y explica su contribución. Para este proyecto corresponde al estudiante individual.
- **PDF de entrega** con matrícula, nombre completo, fotografía y enlaces con QR al repositorio, APK compilado y video. Todos los enlaces deben funcionar el día de evaluación. Nombre legal, fotografía/avatar y destinos públicos definitivos aún no se han proporcionado.
- **Defensa presencial** en última clase del horario correspondiente, aun existiendo video. Poder explicar funcionamiento, organización, aportes, problemas, código y bitácora; puede exigirse emisión en vivo con ubicación real. Los miembros de otros horarios tienen la excepción de asistencia señalada en el mandato.

## Penalizaciones oficiales

| Causa | Descuento |
|---|---:|
| No declarar en el foro cómo trabajará dentro del plazo | −6 puntos |
| Realizar el proyecto solo, por cualquier motivo | −3 puntos |
| Abandonar un grupo para trabajar solo o cambiarse a otro | −4 puntos |

La elección individual solicitada expone al descuento de 3 puntos. No se supone una dispensa ni se inventa cómo acumula el profesor las penalizaciones. La falta de declaración es un riesgo independiente que debe resolver el estudiante antes de la fecha oficial.

### Discrepancia con el aviso del foro

En H0.1 el estudiante proporcionó la transcripción de un aviso del «Foro del final», atribuido al profesor, y señaló que la evidencia disponible es una captura de pantalla sin enlace público. **No se accedió al portal ni se inspeccionó esa captura en esta auditoría**; se documenta la información aportada, sin publicar datos privados ni la imagen.

| Asunto | Mandato público consultado | Aviso del foro transcrito por el estudiante |
|---|---|---|
| Trabajo individual | −3 puntos; máximo teórico 17/20 sin otras penalizaciones | Máximo 15/20 si todo está bien |
| Falta de declaración | −6 puntos | −4 puntos para un grupo no declarado |
| Separación de un grupo | −4 puntos por abandonarlo para trabajar solo o cambiarse | −4 puntos si el grupo se separa |
| Plazo de declaración | Fecha por anunciar en la página consultada | Antes del 5 de diciembre de 2026; no se aportó hora límite |

**Pendiente confirmar con el profesor qué disposición prevalece y a quién aplica cada penalización.** No se promedian ni acumulan por inferencia. El mandato sigue siendo la referencia funcional; la discrepancia no modifica el alcance técnico ni bloquea H0.1. Planificar la declaración antes del plazo comunicado, sin realizarla automáticamente desde este trabajo.

## Contradicciones y decisiones

| Hallazgo | Tratamiento |
|---|---|
| Encabezado prescribe trabajo en equipo, pero artículos permiten declarar trabajo solo y lo penalizan | Mantener modalidad individual solicitada; comunicar −3 y obligación de declaración. |
| Muestra usa GPS aproximado predeterminado cuando falla permiso/ubicación; mandato exige GPS real | Bloquear emisión sin ubicación real; no copiar fallback. |
| Mandato pide token sin Bearer; OpenAPI dice que Bearer también se acepta | Enviar token sin prefijo. |
| Introducción del API dice siempre JSON; PDF/archivos devuelven binarios | Manejar content-type por endpoint. |
| PUT parcial en descripciones reutiliza esquemas con required de creación | Documentar ambigüedad; confirmar antes de actualizaciones parciales. |
| GET raíz anuncia 1.0.0 y OpenAPI 1.5.0 | Conservar ambas evidencias; no interpretar la diferencia como fallo ni inventar un contrato. |
| Matrícula entregada contiene guion y ejemplos oficiales no | Confirmar formato aceptado antes de H1. |
| Privacidad inicial solicitada, remoto preexistente público | Resuelto en H0.1: el estudiante autorizó mantenerlo público tras auditoría. |
| Penalización individual del foro distinta del mandato | Ambas disposiciones documentadas arriba; confirmación del profesor pendiente, sin bloquear H0.1. |
| Muestra exhibe borradores, empresa y otros extras en recorrido sugerido | La rúbrica obligatoria guía el alcance; recorrido no convierte extras en requisitos. |

## Extras excluidos

Oscuro, caché offline, QR por cámara, conversiones monetarias, borradores/proformas, distinción avanzada productos/servicios, Mi empresa/logo, visor PDF interno, tipos 44/45, notas de débito y firma dibujada. Son puntos adicionales discrecionales sin superar 20. H8 contiene validación final obligatoria; implementar extras necesitará autorización posterior y solo tras cubrir la rúbrica.
