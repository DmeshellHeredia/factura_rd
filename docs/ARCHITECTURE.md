# Arquitectura propuesta

> H1.D: `ApiClient` encapsula Dio e informa 401 autenticados por generación; `SessionController` concentra estado, cola de persistencia, expiración y esperas locales ante 429. `SessionStore` persiste un registro único en almacenamiento seguro; una marca independiente en el mismo almacén señala eliminaciones locales pendientes y bloquea la restauración. `app.dart` compone dependencias y `features/auth/auth_pages.dart` contiene las pantallas. La UI no conserva tokens y descarta la clave temporal al salir de su pantalla.

H1.2: P01–P09 se verificaron manualmente por el estudiante en Android físico. Los 401 autenticados y la expiración real no ocurrieron en esa secuencia; siguen cubiertos por mocks. La marca independiente bloquea restauración tras eliminación pendiente, pero si fallan a la vez su escritura y el borrado del token no se garantiza el bloqueo después de reiniciar. UX02 (márgenes de validación y distinción visual de logout local/remoto), N5 (comparaciones frágiles de mensajes) y revisión visual integral se difieren a H7.

H2: `AuthSessionGate` ofrecía tres destinos solo cuando la sesión estaba autenticada; cada pestaña se inicializa al abrirla. `PrivateApi` deja el token en `SessionController`. Este cancela solicitudes Dio cuando cambia la generación; `PrivateListController` descarta respuestas tardías, limpia datos al cambiar de sesión y aplica espera local tras 429. Repositorios concretos interpretan clientes, productos, RNC y catálogos; formularios cargan catálogos individuales en memoria. Las rutas de formulario se cierran al invalidarse la sesión. Las búsquedas son explícitas y las mutaciones no se reintentan automáticamente. El estudiante validó físicamente los flujos CRUD, RNC y catálogos en H2.1. El diagnóstico H2 se emite solo en debug; la consulta temporal de municipios se retiró. UX03/UX04 quedan para H7.

H3 local: la navegación autenticada incorpora un cuarto destino Facturas con `IndexedStack`, que conserva el formulario al visitar Clientes/Productos. `InvoicePage` compone repositorios H2, catálogos y `InvoiceController` por pestaña. `InvoiceRepository` usa `PrivateApi` para cálculo, un único POST de emisión y lecturas de estado/recuperación; `DeviceInvoiceLocation` pide solo ubicación en primer plano después de la confirmación. `SecureUncertainEmissionStore` guarda únicamente el UID aleatorio antes del POST. El controlador invalida cálculos al editar, descarta respuestas tardías, conserva resultados inciertos, limita polling a una solicitud y lo pausa por pestaña, ciclo de vida, sesión o 429. El diagnóstico H3 se emite solo en debug con ruta parametrizada, tipos y cardinalidades, nunca valores privados. H3.1 física está pendiente.

## Decisión y alcance

Flutter para Android, modular por funcionalidad, con widgets → controlador de estado → repositorio concreto → cliente HTTP. Evitar capas de casos de uso, interfaces genéricas, generación de código y servicios localizadores que no resuelvan una necesidad real. H0 incluye únicamente `main.dart`, `app.dart`, tema básico y prueba de arranque; no implementa red, sesión ni funcionalidades.

Alternativas evaluadas: una aplicación monolítica reduce arranque pero mezcla nueve áreas; una arquitectura con dominio/casos de uso/data por cada operación agrega trabajo innecesario para un proyecto individual. Se propone modularidad ligera con repositorios concretos e inyección por constructor, coherente con el alcance solicitado.

## Estructura que crecerá por hitos

```text
lib/
  main.dart                  # Arranque; ninguna lógica de negocio
  app.dart                   # MaterialApp, tema y composición global
  core/
    api/                     # Dio, auth, conversión de fallos y cancelación
    storage/                 # Almacén seguro de sesión
    theme/                   # Tema compartido al crecer el diseño
    routing/                 # Navegación y bloqueo por sesión/cambio de clave
    widgets/                 # Carga, vacío y errores realmente reutilizados
  features/
    auth/ dashboard/ clients/ products/ invoices/
    profile/ news/ videos/ forum/
test/                        # Unitarias y widgets, fixtures sintéticos
integration_test/            # Flujos con servicios simulados
assets/                      # Icono/avatar y recursos cuando existan
docs/                        # Contratos, requisitos, decisiones y evidencias
```

Es estructura objetivo, no lista de directorios vacíos a crear. Dentro de cada feature agregar models, repository, controller y screens solo cuando el volumen lo justifique. Facturas comparte sus modelos entre emisión, detalle, PDF y mapa; no duplicar DTOs. Los modelos toman tipos/nullable de contratos y marcan explícitamente campos cuya especificación esté pendiente.

## Estado y navegación

Propuesta para H1: `provider` con `ChangeNotifier` de sesión global y controladores por funcionalidad. Estados explícitos inicial/cargando/datos/vacío/error, separados del estado de envío para deshabilitar doble toque. Los controladores reciben repositorios y cancelan solicitudes/timers al liberarse. `ChangeNotifierProvider(create: ...)` gestiona ciclo de vida; no crear instancias nuevas con `.value`.

Usar `Navigator` de Flutter y rutas tipadas mediante argumentos/modelos, sin dependencia adicional de routing mientras no existan deep links complejos. La raíz observa sesión: restaurando → login / cambio obligatorio / aplicación autenticada. Cambios de sesión reemplazan la pila; logout impide regresar a pantallas privadas. El estado de obligación de cambio se conserva junto con sesión y se limpia solo tras éxito del cambio. No crear pantallas en H0.

## Red, errores y almacenamiento

- H1 incorpora Dio: URL base fija HTTPS, timeouts acotados, Authorization según estado, JSON y multipart por endpoint. PDF se procesa como bytes.
- Cliente público separado o requests sin auth para multimedia, archivos compartidos y URLs externas. No propagar token en redirecciones a otro origen.
- Fallo de dominio sencillo con tipo y espera opcional; distinguir red/TLS de error de negocio y 401 de login de 401 de sesión. H2.1 confirmó un 422 con `error` y `codigo: NOMBRE_REQUERIDO`, pero el cliente hoy descarta ambos y la UI muestra feedback genérico. UX04 en H7 debe aprovechar esos campos de forma segura, sin exponer cuerpos completos ni inventar mínimos. No exponer excepciones técnicas al usuario.
- `flutter_secure_storage` guarda token, expiración y marca de cambio obligatorio. No guardar contraseñas, clave temporal ni sesión en preferencias sin cifrar. Revisar exclusión de backups Android en H1.
- Salida invalida token remoto cuando sea posible y limpia siempre estado local, caches y navegación; si no hay conexión, dejar constancia de que la invalidación remota no se confirmó.
- Ningún interceptor reemite POST de facturas. 429 muestra mensaje y tiempo de espera. Polling de estado cada 3 s, una petición a la vez y cancelable; proponer límite de espera visible y reanudación manual sin volver a emitir.

## Reglas de módulos

- **Clientes/productos:** búsqueda explícita y descarte de respuestas obsoletas; formularios editables para evitar ambigüedad de PUT; confirmación de eliminación desde UI; búsqueda RNC no sustituye la validación del servidor. Vaciado de coordenadas con null confirmado físicamente; borrado de nombre comercial confirmado visualmente. PUT estrictamente parcial y borrado de RNC existente siguen sin probarse.
- **Emisión:** borrador solo en memoria durante el formulario (sin módulo de borradores remoto), cliente/productos de sesión, totales autoritativos de calcular, GPS del momento; bloquear si permiso/GPS faltan. El `uid` aleatorio se conserva cifrado si el resultado es incierto; la garantía de idempotencia del servidor sigue sin validar y no autoriza retries.
- **Historial:** paginación sin duplicados por id, detalle y marcador con datos reales. PDF autenticado primero; decidir mecanismo de apertura local Android en H4. Compartir usa endpoint público temporal y share sheet, sin filtrar sesión.
- **Dashboard:** resumen y un gráfico usando respuestas verificadas; estados de ausencia de datos, sin valores ficticios.
- **Fotos:** cámara/galería con cancelación y recuperación ante destrucción de Activity; validar MIME/tamaño, reducir resolución/calidad antes de subir; nunca declarar éxito sin respuesta. No solicitar permisos de cámara/ubicación en H0.
- **Contenido:** tolerar fotos faltantes; videos con URL oficial y reproducción comprobada; foro con lecturas y escrituras de sesión. No convertir publicación de prueba en declaración académica automática.

## Pruebas y evidencia

H0: smoke test de widget, análisis estático, compilación debug. H1+: unitarias para modelos/errores/controladores, widgets para validaciones y estados, integración con adaptador HTTP simulado y almacenamiento/GPS/cámara falsos. Probar 401, 429, timeout, JSON incompleto, GPS negado, doble toque, paginación y PDF binario. Las coordenadas ficticias solo pueden existir en mocks desconectados de red.

Las pruebas automatizadas nunca llaman a TesteCF. En hitos autorizados, el estudiante realiza pocas operaciones manuales desde Android físico y captura bitácora del portal con fecha, módulo, método/ruta, estado y evidencia visual, ocultando credenciales y datos sensibles. Compilar no demuestra que cámara/GPS funcionen; se exige teléfono antes de entrega. Release/firma definitiva y avatar quedan para H7/H9.

## Dependencias y compatibilidad

Ver [DEPENDENCIES.md](DEPENDENCIES.md). H0 conserva solo Flutter, flutter_test y flutter_lints 6.x. No hay paquetes de negocio instalados. SDK observado: Flutter 3.47.7/Dart 3.13.5; proyecto Android compile/target 36, min 24 heredados del SDK; AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0, Java host 25.0.3, bytecode objetivo 17. La plantilla ya compiló con estas versiones; plugins futuros necesitan su propia resolución/compilación.

Referencias consultadas mediante Context7: [Flutter CLI](https://docs.flutter.dev/reference/flutter-cli), [Provider](https://github.com/rrousselgit/provider), [Dio](https://github.com/cfug/dio), [Secure Storage](https://github.com/juliansteenbakker/flutter_secure_storage). Se usan como respaldo técnico, no como contrato del API académico.

H5 local: DashboardRepository consulta /estadisticas mediante PrivateApi y representa por_dia sin recomputar historial. El multipart restringido a foto y adjuntos pasa por SessionController y su generación; un cambio de sesión cancela solicitudes y descarta resultados tardíos. ImageSelection recupera lost data; la vista previa exige confirmación. Inicio se añade al IndexedStack sin destruir el borrador. La evidencia física de H5.1 fue aprobada posteriormente.

H6 local: `CourseContentApi` separa los GET de noticias, videos y foro, autenticados con la matrícula de transporte según OpenAPI; `PrivateApi` mantiene el token para los POST. `ContentRepository` interpreta listas y detalles. `ContentPage` se abre desde la barra superior y conserva cinco destinos inferiores. La generación de sesión descarta respuestas de otra sesión; los formularios bloquean doble envío y tratan un resultado incierto como posible publicación. H5.1 quedó aprobada físicamente; H6 fue aprobado física y automáticamente posteriormente.
