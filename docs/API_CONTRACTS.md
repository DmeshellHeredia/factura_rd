# Contratos del API — auditoría H0

## Estado H1.2 tras P01–P09

El cliente conserva `/apix`, usa matrícula local antes del login y token exacto después, sin `Bearer`, redirecciones ni reintentos automáticos. H1.D bloquea localmente registro, login y recuperación como grupo conservador tras un 429 en cualquiera de ellas; también bloquea revalidación manual tras 429 de `/auth/me`. Usa `Retry-After` o `reintentar_en`; si falta demora válida aplica 60 segundos locales. El ámbito exacto de la cuota del servidor sigue sin especificarse. P01–P09 fueron ejecutadas por el estudiante desde Android físico: 20 llamadas en el portal, 18 respuestas exitosas y dos 409 de registro duplicado. El formato local de ocho dígitos sin guion fue aceptado. Las pruebas automáticas siguen usando mocks; expiración y 401 autenticado reales no se comprobaron.

Consulta: 26 de noviembre de 2026 (America/Santo_Domingo). Base: `https://factura.ia3x.com/apix`.

## Fuentes y significado de «verificado»

- [Mandato y rúbrica](https://factura.ia3x.com/final/#rubrica).
- [Entrada del API](https://factura.ia3x.com/apix): GET público devuelve `ok`, `mensaje`, `version: 1.0.0`, `docs`, `hora`. No representa necesariamente la versión de contrato.
- [Swagger](https://factura.ia3x.com/apix/docs/) referencia [OpenAPI](https://factura.ia3x.com/apix/docs/openapi.yaml): OpenAPI 3.0.3, contrato 1.5.0.
- [Muestra](https://factura.ia3x.com/final/app/) y su [JavaScript público](https://factura.ia3x.com/final/app/app.js), inspeccionados estáticamente sin ejecutarlos ni iniciar sesión.
- La especificación completa no se redistribuye: no se identificó autorización clara en la fuente consultada. La documentación pública mantiene referencias y resúmenes derivados necesarios, sin ejemplos de credenciales.

El [inventario derivado](API_ENDPOINTS.md) resume las **59 operaciones sobre 42 rutas** declaradas en OpenAPI, además de cuatro alias PATCH documentados en prosa. Cada ficha identifica método, ruta, módulo, autenticación, headers, parámetros, cuerpo, respuestas, errores, paginación, referencias y pendientes. Las restricciones del alcance inicial se desarrollan aquí; los esquemas anidados y extras remiten a la fuente oficial, sin reproducirla íntegramente. La entrada GET `/apix` se comprobó por separado, sin autenticación; no tiene paginación ni cuerpo y sus errores no están documentados.

Verificado en la auditoría H0 significa que está documentado por la fuente oficial; **no** que se probó en una sesión real. En H1.1/H1.2, el estudiante comprobó las seis rutas de autenticación descritas abajo. No se ejecutaron emisión, consultas de facturas ni creación de enlaces públicos. Incluso GET `/facturas/{id}` y GET `/facturas/{id}/estado` pueden actualizar el estado en el servidor: no se invocaron. Las fuentes de muestra son evidencia auxiliar, nunca sustituyen el mandato.

## Autenticación y sesión

Un único header `Authorization`: matrícula antes del login y token exacto después, **sin Bearer**, conforme al mandato. OpenAPI acepta Bearer opcionalmente; no se utilizará. No enviar ese header a imágenes públicas, tiles, YouTube ni otros hosts.

La matrícula del estudiante se conserva fuera de esta documentación pública. No es un token secreto, pero su publicación no es necesaria para desarrollar la base. P01 confirmó que el servidor acepta el formato configurado de ocho dígitos sin guion para POST `/usuarios`; no se probaron otros formatos ni se normaliza silenciosamente el valor.

| Operación | Contrato comprobado |
|---|---|
| Registro | POST `/usuarios`, JSON `correo`, `nombre`, `apellido`, `clave` obligatorios; clave mínimo 6. Observado 201: `ok` bool, `mensaje` string, `usuario` objeto con `id`, `correo`, `nombre`, `apellido`, `matricula` string y cuatro campos adicionales no identificados. Observado 409 duplicado: `ok` bool, `mensaje` y `usuario` ausentes. 401/422 documentados, no observados. |
| Login | POST `/auth/login`, `correo`, `clave`; observado 200: `ok` bool, `mensaje`, `token`, `expira` string, `debe_cambiar_clave` bool y `usuario` objeto. 401 de credenciales documentado, no observado. |
| Recuperación | POST `/auth/reset`, `correo`; observado 200: `ok` bool, `mensaje` y `clave_temporal` string. 404 correo no registrado documentado, no observado. Temporal válida una hora y un solo uso según la fuente; mostrarla solo en la pantalla correspondiente, nunca en logs. |
| Cambio | POST `/auth/cambiar-clave`, `nueva` obligatoria mínimo 6, `actual` salvo sesión temporal. Observado 200: `ok` bool y `mensaje` string. El token usado continuó válido inmediatamente después de los cambios voluntario y obligatorio, según GET `/auth/me` 200 posterior. 401 documentado, no observado. |
| Restauración | GET `/auth/me`, observado 200: `ok` bool y `usuario` objeto con los cinco campos de usuario conocidos como string; otros campos sin nombre ni tipo confirmado. 401 inválido documentado, no observado. |
| Salida | POST `/auth/logout`, sin cuerpo documentado; observado 200: `ok` bool, `mensaje` y `cerrado` string. La aplicación permaneció en login tras reiniciar. |

Persistir token y marca de cambio obligatorio de forma segura. Al restaurar validar sesión; ningún módulo privado será accesible mientras `debe_cambiar_clave` sea true. La duración fija del token no está documentada: usar `expira` y 401. No hay endpoint refresh documentado. Un 401 de login es error de credenciales; uno de sesión elimina estado local y vuelve al login. P06 confirmó físicamente el bloqueo de cambio obligatorio después de reiniciar y la revalidación posterior; 401 autenticado real y expiración real continúan sin observarse.

## Clientes, productos y catálogos

**H2 validado físicamente por el estudiante:** `SessionController.requestPrivate` conserva el token dentro de la sesión, agrega consultas `q`, `pagina` y `por_pagina=20`, y cancela solicitudes pendientes al invalidar la generación. GET de listados de clientes/productos respondió HTTP 200 con `ok`, `total`, `pagina`, `por_pagina` y la lista correspondiente; se comprobaron los estados vacíos y los flujos de búsqueda. POST respondió HTTP 201 con `ok` y `cliente`/`producto`; GET detalle respondió HTTP 200 con `ok` y el objeto; PUT respondió HTTP 200 con el objeto actualizado; DELETE respondió HTTP 200 con `ok` sin objeto. Se completaron los flujos CRUD de ambas entidades. No hay fallback a matrícula para RNC. Los catálogos individuales se cargan bajo demanda y se conservan solo en memoria. Las formas de error no observadas continúan pendientes.

Los formularios de edición envían los obligatorios y omiten los textos opcionales sin cambio. Un texto opcional existente vaciado se envía como `""`; el vaciado de nombre comercial se comprobó visualmente, pero no el borrado de un RNC previamente existente. Las coordenadas de cliente se leen y editan; vaciarlas envía `null`, aceptado en PUT y confirmado nulo en el GET posterior. El servidor acepta crear clientes sin RNC. El alcance exacto de PUT parcial sigue pendiente porque el cliente envía los campos obligatorios. Los registros creados durante la validación fueron eliminados.

H2.E selecciona los valores predeterminados documentados de producto (`tasa_itbis: 18`, `unidad_medida: 47`, `bien_servicio: 1`) solo si esos códigos aparecen en sus catálogos; de lo contrario exige elección. Los tres códigos aparecieron en las respuestas reales y se completaron dos ciclos CRUD de productos. El formulario envía enteros para estos campos, conforme a `ProductoNuevo`. Los indicadores fiscales no se reinterpretan como porcentajes. Un POST sin `codigo` fue aceptado; no se comprobó la coexistencia simultánea de dos productos sin código.

Listas con `q`, `pagina` (1), `por_pagina` (20, máximo 100), orden y filtros específicos detallados en inventario. RNC es string, nunca número: conservar ceros. POST cliente requiere `nombre`; producto `nombre`, `precio` sin ITBIS. Actualizaciones PUT se describen parciales, pero reutilizan esquemas con campos required: contradicción pendiente; inicialmente enviar formularios completos. PATCH solo se menciona en prosa para clientes/productos/borradores/empresa; no hay operaciones formales PATCH.

GET `/rnc/{rnc}` devuelve `contribuyente` con rnc, nombre, nombre_comercial, categoria, regimen_pagos, estado, actividad_economica y facturador_electronico nullable; 404 no encontrado. Aunque OpenAPI lo describe con matrícula, **H2.D confirmó físicamente HTTP 200 con el token de sesión** y autocompletado de los campos conocidos. No se expone el RNC consultado.

GET `/catalogos` describe listas de `{codigo,nombre}` sin envoltura formal. GET `/catalogos/{nombre}` sí declara `ok`, `catalogo`, `total`, `items`. Catálogos: tipos_ecf, formas_pago, tipos_pago, tasas_itbis, bien_servicio, unidades_medida, estados_dgii, provincias, municipios, monedas. Municipios acepta `provincia`; la documentación aclara cobertura parcial de municipios. No inventar códigos ni suponer que todo código es numérico.

H2.E recibió diagnósticos físicos sanitizados de los cinco catálogos. Provincias: 32 opciones, códigos geográficos de seis dígitos mezclados entre string (`010000`–`090000`) e integer (desde `100000`); municipios: una opción para `provincia=010000`, código string `010100`, y siete para Santo Domingo, códigos `320100`–`320700`. Tasas ITBIS: enteros 18, 16 y 0; unidades: enteros 1–48; bien/servicio: enteros 1 y 2. `nombre` fue string. **OpenAPI 1.5.0 declara `codigo` string, pero el servicio también entrega integer.** El parser H2.E normaliza únicamente estos cinco dominios: conserva ceros iniciales de strings geográficos, transforma enteros válidos a strings decimales internos y rechaza tipos, formatos, nombres vacíos y códigos duplicados inválidos. Exigir seis dígitos también a códigos integer geográficos es validación defensiva; no se aplica padding ni se codifican listas completas. El diagnóstico debug comparte esas reglas y permanece deshabilitado en release. El estudiante comprobó visualmente los desplegables y el cambio de provincia con H2.E.

POST `/productos` devolvió además un HTTP 422 observado con `{ok:false,error:string,codigo:"NOMBRE_REQUERIDO"}` para `nombre` de un carácter. El mensaje del servidor identifica **nombre** como campo rechazado y declara máximo 80 caracteres; el esquema `ProductoNuevo` de OpenAPI 1.5.0 documenta ese máximo en su descripción, pero **no documenta longitud mínima**. No se infiere una regla mínima ni se atribuyen los otros rechazos a un campo sin evidencia. Actualmente `ApiClient` clasifica 422 como `validation` y descarta `error`/`codigo`; la UI muestra «Revisa los datos ingresados.» y conserva el formulario. UX04 difiere el mensaje específico y las validaciones locales confirmadas a H7.

## Emisión y estado DGII

Solo tipos string `31` y `32` en alcance inicial. `FacturaNueva` requiere `tipo_ecf`, `items`, `latitud`, `longitud`. Para 31 requiere RNC de 9 u 11 dígitos y razón social; `cliente_id` puede completarlos. Items: `cantidad` y producto existente o descripción/precio unitario; tasas ITBIS 18, 16, 0; detalles y tipos completos en inventario. No imponer límites numéricos como si fueran oficiales cuando el esquema no los declara.

POST `/facturas/calcular` requiere `items`; acepta `tipo_ecf`, `rnc_receptor`, `cliente_id`, `moneda`. Los IDs de cliente/producto requieren token. No toca DGII ni consume NCF. Responde `ok`, `calculo`: subtotal, descuentos, bases por tasa, ITBIS por tasa, total, cantidad_items, items, envio_dgii, valida_para_emitir y avisos. Mostrar estos totales; no reemplazar el cálculo del servidor por una fórmula local supuesta. La forma de cada item calculado y reglas exactas de redondeo/descuento no están completamente especificadas.

POST `/facturas` devuelve 201 `ok`, `factura`. 201 no implica aceptación DGII: revisar `estado_dgii`. Manejar 401, 422, 429, 502 y 503 documentados. `uid` opcional, máximo 40, descrito como prevención de duplicados; esto **no autoriza reintentos automáticos**, y su semántica detallada está pendiente. Ante timeout, resultado incierto y revisión manual del historial; no reemitir automáticamente.

GET `/facturas/{id}/estado`: `ok`, `ncf`, `track_id` nullable, `estado_dgii` (`enviado`, `aceptado`, `aceptado_obs`, `rechazado`), `nombre_estado`, `cambio`, `es_final`, `mensaje_dgii` nullable, `consultado_en`, `sugerencia` nullable. Consultar cada 3 s hasta `es_final: true`, pausar por 429, cancelar al salir/logout/background; nunca superponer consultas. La 32 inferior a RD$250,000 se envía como RFCE. No asumir aceptación ni resultado final ante un error de transporte.

## Historial, PDF y mapa

GET `/facturas`: filtros tipo_ecf, pagina default 1, por_pagina default 50 máximo 100; `ok`, `total`, `pagina`, `facturas`. No hay `next` documentado: avanzar página y detener por cantidad acumulada/total; contemplar lista vacía y cambios concurrentes. El mapa debe cargar las páginas necesarias, no solo las primeras 50 facturas. Usar `ubicacion` real devuelta, sin inventar marcadores.

GET `/facturas/{id}` entrega `ok`, `factura` con items; puede actualizar estado DGII. GET `/facturas/{id}/pdf` retorna **bytes application/pdf**, con token: contradice la afirmación general «siempre JSON». Descargar con autenticación; un navegador externo no agrega el header. Para compartir, POST `/facturas/{id}/compartir` crea un enlace público (mutación autorizada solo en hitos futuros), `horas` 1–168, default 24; 201 con `url`, `expira`, `horas`, `whatsapp_url`, `mailto_url`, `ok`. GET `/archivos/{token}` no lleva auth, devuelve binario; 404 revocado/no existe y 410 vencido. Nunca incluir token de sesión en URLs. La apertura local del PDF requiere elegir y validar un mecanismo Android en H4 (url_launcher por sí solo no garantiza apertura de un archivo privado).

## Fotografías, dashboard y comunidad

- Foto perfil: POST `/auth/me/foto`, multipart `foto` o JSON `imagen_base64`, JPG/PNG/WebP hasta 6 MB, servidor reduce a 512 px y retira EXIF/GPS. 201 `ok`, `mensaje`, `foto_url`, `ancho`, `alto`; 413 y 422. URL pública, no usar información sensible en fotos de prueba.
- Adjunto: POST `/facturas/{id}/adjuntos`, multipart `archivo`, `categoria` (`recibo`, `firma`, `foto`, `otro`, default otro), `descripcion`; alternativa JSON base64. Máximo 5 por factura, 6 MB por archivo, reducción a 1600 px; 201 `ok`, `mensaje`, `adjunto`; 409 y 413. Adjuntos tienen id, categoria, descripcion, url, mime, tamano, ancho, alto, creado. H5 elegirá `categoria: foto`.
- GET `/estadisticas`: filtros desde/hasta date; resumen con facturas, total, itbis, promedio, factura_mayor, clientes, productos, borradores; por_estado, por_tipo, por_forma_pago, por_dia, por_mes, top_clientes y top_productos. Excluye rechazadas de totales. Algunas subestructuras son objetos abiertos: no asumir campos.
- Noticias: lista paginada, foto nullable; detalle devuelve contenido según descripción/muestra, pero esquema completo pendiente. Videos: miniatura, url, embed, codigo_youtube, nombre, id. Elegir reproducción mediante URL oficial en H6 y validar en teléfono.
- Foro: GET lista con buscar, alcance todos/matricula y pagina; GET detalle con respuestas; POST pregunta titulo/contenido y POST respuesta contenido con sesión. Los POST no especifican estructuras de respuesta; pendiente. No publicar inscripción académica mediante H0.

## Errores y límites

Error común documentado: objeto con `ok` boolean, `error` string, `codigo` string; las propiedades no están marcadas required. No extrapolar un código específico a una operación si no aparece en su ficha. Muchas respuestas solo tienen descripción: no inventar body. Mostrar `error` de forma segura, y un mensaje local si falta JSON o falla red/TLS.

| Grupo | Límite oficial |
|---|---|
| Emisiones, notas y emitir borrador | 10/min y 200/día |
| Login, reset, registro | 20/min |
| Fotos/adjuntos | 20/min |
| RNC | 20/min |
| Otras llamadas | 120/min |
| Archivos públicos | 300/min por IP |

429: `codigo: RATE_LIMIT`, `reintentar_en` en segundos, header `Retry-After`; ejemplo incluye grupo, limite, ventana_segundos. Headers anunciados: X-RateLimit-Limit, X-RateLimit-Remaining, X-RateLimit-Reset; unidades exactas de Reset no especificadas. Mostrar espera y bloquear nueva acción hasta entonces; sin bucles ni reintento automático de emisión. Los ámbitos de cuota por usuario/matrícula y acumulación de límites no quedan definidos salvo archivos por IP.

## Pendientes priorizados

1. **H1.2/H7:** expiración real del token, 401 autenticado real, ámbito de cuotas, respuesta ante contraseña actual incorrecta y campos adicionales no identificados en `usuario`. Mantener documentada la limitación residual de secure storage si fallan simultáneamente marca y borrado. UX02/N5 se difieren a H7.
2. **H2/H7:** alcance real de PUT parcial y borrado de RNC existente; coexistencia de productos sin código; mínimos de longitud y otros errores de validación; envoltura de `/catalogos` sin nombre; límites de registros y autenticación en rutas no comprobadas. UX04 requiere aprovechar `error`/`codigo` sin exponer cuerpos privados.
3. **H3:** redondeo, cantidades/precios/descuentos válidos, estructura de items calculados, reglas de receptor de 32 de monto alto, garantías de uid y recuperación de emisión incierta; límites de GPS no detallados.
4. **H4–H6:** apertura PDF local, tamaño de página del foro, respuesta noticia detalle y respuestas POST del foro, objetos estadísticos no tipados y errores ausentes.
5. **Transversal:** fidelidad runtime respecto a Swagger, campos nullable no declarados, zonas horarias de fechas, límites exactos de tamaño en bytes, fallos de red y rate limit. Todas las pruebas automáticas usarán mocks; cualquier validación manual remota se hará en un hito posterior autorizado.

No son pendientes de implementación de H0: las operaciones están auditadas; estos huecos se mantienen explícitos porque las fuentes públicas no bastan para resolverlos sin acciones fuera del alcance.
