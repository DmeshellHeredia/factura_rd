# Inventario derivado de endpoints — H0

## Estado de implementación H2

Los endpoints de clientes, productos, consulta RNC y catálogos individuales están conectados en H2 y probados con mocks. H2.1 añadió evidencia física del estudiante para GET de listados y detalles, POST, PUT y DELETE de clientes/productos; véase [H2_1_REPORT.md](H2_1_REPORT.md). El agente no ejecutó solicitudes autenticadas contra el API. Las fichas separan OpenAPI de lo observado y conservan los huecos del contrato.

Fuente: [OpenAPI oficial](https://factura.ia3x.com/apix/docs/openapi.yaml), consultada el 26 de noviembre de 2026 (versión documental 1.5.0). Base `https://factura.ia3x.com/apix`.

Se conserva un resumen de hechos necesarios para planificar la integración: **59 operaciones en 42 rutas** y cuatro alias PATCH. No se redistribuyen el YAML, ejemplos de credenciales, descripciones literales extensas ni esquemas completos. Los nombres de esquemas remiten a `components/schemas` de la fuente oficial, no a un archivo de este repositorio.

Estado general de las fichas: **verificado documentalmente**. Las seis rutas de autenticación se observaron en H1.1/H1.2 por el estudiante; las demás siguen sin ejecución real en este proyecto. «Pendiente» en una respuesta significa que la fuente no ofrece su estructura completa, no que el body esté vacío. Los campos sin required explícito no se elevan a obligatorios. Reglas de negocio, restricciones y dependencias del alcance inicial: [API_CONTRACTS.md](API_CONTRACTS.md).

Headers comunes: Authorization según cada ficha, sin Bearer en FacturaRD; Content-Type solo según el cuerpo declarado (boundary generado por el cliente para multipart). Los tipos de respuesta se indican por código. Política general de errores/rate limit: [contratos](API_CONTRACTS.md#errores-y-límites); no asumir que una operación enumera todos los errores globales.

Los módulos I–VIII y sus puntos están en [requisitos](REQUIREMENTS.md). H1 implementó autenticación; los módulos de negocio siguen pendientes al cierre H1.2.

## Operaciones

### POST /usuarios

- Módulo: I. Fuente: `paths` → `/usuarios` → `post` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `correo` obligatorio: string; `nombre` obligatorio: string; `apellido` obligatorio: string; `clave` obligatorio: string; minLength=6.
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `usuario`: Usuario (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 401, `application/json`: Error (esquema oficial).
  - HTTP 422, `application/json`: Error (esquema oficial).
- Observado H1.2: dos 201 con los tipos documentados; `usuario.id`, `correo`, `nombre`, `apellido`, `matricula` string y cuatro campos no identificados. Dos 409 con `ok` bool, `mensaje` y `usuario` ausentes. No se conservan valores.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); otros campos y errores siguen sin validación real.

### POST /auth/reset

- Módulo: I. Fuente: `paths` → `/auth/reset` → `post` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `correo` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `mensaje`: string; `clave_temporal`: string.
  - HTTP 404: estructura pendiente de especificación.
- Observado H1.2: un 200; `ok` bool, `mensaje` y `clave_temporal` string. No se conserva el valor temporal.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); 404 y otros errores siguen sin validación real.

### POST /auth/login

- Módulo: I. Fuente: `paths` → `/auth/login` → `post` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `correo` obligatorio: string; `clave` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `mensaje`: string; `token`: string; `expira`: string / date-time; `debe_cambiar_clave`: boolean; `usuario`: Usuario (esquema oficial).
  - HTTP 401: estructura pendiente de especificación.
- Observado H1.2: cinco 200; `ok` bool, `mensaje`, `token`, `expira` string, `debe_cambiar_clave` bool, `usuario` objeto. No se conserva el token.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); 401 y otros errores siguen sin validación real.

### GET /auth/me

- Módulo: I. Fuente: `paths` → `/auth/me` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 401, `application/json`: Error (esquema oficial).
- Observado H1.2: cuatro 200; `ok` bool y `usuario` objeto; los cinco campos conocidos de usuario son string. Otros campos no identificados.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); 401 autenticado real y campos adicionales siguen sin confirmar.

### POST /auth/cambiar-clave

- Módulo: I. Fuente: `paths` → `/auth/cambiar-clave` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `actual`: string; `nueva` obligatorio: string; minLength=6.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 401, `application/json`: Error (esquema oficial).
- Observado H1.2: dos 200; `ok` bool y `mensaje` string. GET `/auth/me` 200 posterior a ambos cambios confirmó vigencia inmediata del token utilizado.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); rechazo de contraseña actual incorrecta y vigencia prolongada siguen sin validar.

### POST /auth/logout

- Módulo: I. Fuente: `paths` → `/auth/logout` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `mensaje`: string; `cerrado`: string / date-time.
- Observado H1.2: cuatro 200; `ok` bool, `mensaje` y `cerrado` string.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); invalidación remota sin conexión no puede confirmarse.

### POST /facturas

H3: un POST tras confirmación, GPS actual y UID aleatorio persistido antes del envío; sin reintento automático. HTTP 201 exige identificar la factura y nunca equivale por sí mismo a aceptación DGII. HTTP 502/503 y transporte dudoso permanecen inciertos. E31 aceptada y E32 rechazada tras recepción HTTP 201 en la comprobación física.

- Módulo: III. Fuente: `paths` → `/facturas` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: FacturaNueva (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 429, `application/json`: Error (esquema oficial).
  - HTTP 201, `application/json`: `ok`: boolean; `factura`: Factura (esquema oficial).
  - HTTP 401, `application/json`: Error (esquema oficial).
  - HTTP 422, `application/json`: Error (esquema oficial).
  - HTTP 502: estructura pendiente de especificación.
  - HTTP 503: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas

H3 usa esta lectura paginada para buscar un UID exacto de emisión incierta; si no aparece, conserva el bloqueo. H4 implementa el historial completo.

- Módulo: IV (archivos también VI). Fuente: `paths` → `/facturas` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `tipo_ecf` (query): string {31, 32, 33, 34, 44, 45}; `pagina` (query): integer; default=1; `por_pagina` (query): integer; default=50; maximum=100
- Paginación/límite: pagina, por_pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `pagina`: integer; `facturas`: lista de Factura (esquema oficial).
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas/{id}

H3 usa este detalle solo después de hallar un UID exacto en el listado; exige que coincida también en el detalle. H4 permite abrir cualquier factura del historial.

- Módulo: IV (archivos también VI). Fuente: `paths` → `/facturas/{id}` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `factura`: Factura (esquema oficial).
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas/{id}/pdf

- Módulo: IV (archivos también VI). Fuente: `paths` → `/facturas/{id}/pdf` → `get` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/pdf`: string / binary.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /clientes

- Módulo: II. Fuente: `paths` → `/clientes` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `q` (query): string; `orden` (query): string {nombre, creado, actualizado}; default=nombre; `pagina` (query): integer; default=1; `por_pagina` (query): integer; default=20; maximum=100
- Paginación/límite: pagina, por_pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `pagina`: integer; `por_pagina`: integer; `clientes`: lista de Cliente (esquema oficial).
  - HTTP 401, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 200 con `ok`, `total`, `pagina`, `por_pagina` y `clientes`; listado vacío y búsqueda funcionales.
- Restricciones/dependencias: paginación no vacía, límites y errores reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### POST /clientes

- Módulo: II. Fuente: `paths` → `/clientes` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: ClienteNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `cliente`: Cliente (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 201 con `ok: boolean` y `cliente: object`; se aceptó un cliente sin RNC.
- Restricciones/dependencias: otros errores y límites reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### GET /clientes/{id}

- Módulo: II. Fuente: `paths` → `/clientes/{id}` → `get` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Observado H2.1: HTTP 200 con `ok: boolean` y `cliente: object`; `id` y `nombre` string, `rnc` nullable, `latitud`/`longitud` number o null.
- Restricciones/dependencias: errores y campos adicionales reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### PUT /clientes/{id}

- Módulo: II. Fuente: `paths` → `/clientes/{id}` → `put` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: ClienteNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 200 con cliente actualizado. `latitud`/`longitud` aceptaron null y el GET posterior devolvió null; borrado de nombre comercial comprobado visualmente. PUT realmente parcial y borrado de RNC existente no probados.
- Restricciones/dependencias: alcance de PUT parcial y otros borrados opcionales pendientes; véanse [contratos](API_CONTRACTS.md).

### DELETE /clientes/{id}

- Módulo: II. Fuente: `paths` → `/clientes/{id}` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Observado H2.1: HTTP 200 con `ok: boolean`, sin objeto `cliente`.
- Restricciones/dependencias: errores de borrado reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### GET /productos

- Módulo: II. Fuente: `paths` → `/productos` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `q` (query): string; `categoria` (query): string; `tipo` (query): string {producto, servicio}; `activo` (query): boolean; `orden` (query): string {nombre, precio, -precio, creado}; default=nombre; `pagina` (query): integer; default=1; `por_pagina` (query): integer; default=20; maximum=100
- Paginación/límite: pagina, por_pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `pagina`: integer; `por_pagina`: integer; `categorias`: lista de string; `productos`: lista de Producto (esquema oficial).
  - HTTP 401, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 200 con `ok`, `total`, `pagina`, `por_pagina` y `productos`; listado vacío y búsqueda funcionales.
- Restricciones/dependencias: paginación no vacía, filtros y errores reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### POST /productos

- Módulo: II. Fuente: `paths` → `/productos` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: ProductoNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `producto`: Producto (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 201 con `ok: boolean` y `producto: object`, también al omitir `codigo`. Un HTTP 422 para `nombre` de un carácter devolvió `ok:false`, `error:string` y `codigo:"NOMBRE_REQUERIDO"`; el mensaje identificó `nombre` y declaró máximo 80 caracteres. OpenAPI 1.5.0 no declara longitud mínima; no se extrapola una. Coexistencia simultánea de dos productos sin código no comprobada.
- Restricciones/dependencias: reglas mínimas de nombre y otros errores pendientes; véanse [contratos](API_CONTRACTS.md).

### GET /productos/{id}

- Módulo: II. Fuente: `paths` → `/productos/{id}` → `get` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Observado H2.1: HTTP 200 con `ok: boolean` y `producto: object`; `id` y `nombre` string, `precio` number incluso integer, `codigo` nullable y `tasa_itbis` integer.
- Restricciones/dependencias: errores y campos adicionales reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### PUT /productos/{id}

- Módulo: II. Fuente: `paths` → `/productos/{id}` → `put` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: ProductoNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Observado H2.1: HTTP 200 con producto actualizado; la aceptación de un PUT estrictamente parcial no se comprobó.
- Restricciones/dependencias: alcance de PUT parcial y errores reales pendientes; véanse [contratos](API_CONTRACTS.md).

### DELETE /productos/{id}

- Módulo: II. Fuente: `paths` → `/productos/{id}` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Observado H2.1: HTTP 200 con `ok: boolean`, sin objeto `producto`.
- Restricciones/dependencias: errores de borrado reales siguen pendientes; véanse [contratos](API_CONTRACTS.md).

### GET /borradores

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `pagina` (query): integer; default=1; `por_pagina` (query): integer; default=20; maximum=100
- Paginación/límite: pagina, por_pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `pagina`: integer; `por_pagina`: integer; `borradores`: lista de Borrador (esquema oficial).
  - HTTP 401, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /borradores

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: BorradorNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `borrador`: Borrador (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /borradores/{id}

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores/{id}` → `get` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### PUT /borradores/{id}

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores/{id}` → `put` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: BorradorNuevo (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### DELETE /borradores/{id}

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores/{id}` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /borradores/{id}/emitir

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores/{id}/emitir` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo opcional según OpenAPI:
  - `application/json`: `latitud`: number; `longitud`: number.
- Respuestas/errores documentados:
  - HTTP 429, `application/json`: Error (esquema oficial).
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `factura`: Factura (esquema oficial).
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /borradores/{id}/pdf

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/borradores/{id}/pdf` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/pdf`: string / binary.
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 422: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /facturas/calcular

H3: `cliente_id`/`producto_id` viajan con token de sesión, sin GPS; cada edición invalida el resumen. El servidor decide totales, `valida_para_emitir` y RFCE. Los cálculos E31/E32 se comprobaron físicamente.

- Módulo: III. Fuente: `paths` → `/facturas/calcular` → `post` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `tipo_ecf`: string {31, 32}; default=32; `rnc_receptor`: string; `cliente_id`: string; `moneda`: string; `items` obligatorio: lista de Item (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `calculo`: Calculo (esquema oficial).
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas/cercanas

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/facturas/cercanas` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `latitud` (query, obligatorio): number; `longitud` (query, obligatorio): number; `km` (query): number; default=5; `limite` (query): integer; default=50; maximum=100
- Paginación/límite: limite según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `centro`: object; `km`: number; `total`: integer; `facturas`: lista de Factura (esquema oficial) + object.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /estadisticas

- Módulo: V. Fuente: `paths` → `/estadisticas` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `desde` (query): string / date; `hasta` (query): string / date
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `rango`: object; `resumen`: object; `por_estado`: object; `por_tipo`: lista de object; `por_forma_pago`: lista de object; `por_dia`: lista de object; `por_mes`: lista de object; `top_clientes`: lista de object; `top_productos`: lista de object.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /catalogos

- Módulo: II/III. Fuente: `paths` → `/catalogos` → `get` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /catalogos/{nombre}

- Módulo: II/III. Fuente: `paths` → `/catalogos/{nombre}` → `get` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: `nombre` (path, obligatorio): string {tipos_ecf, formas_pago, tipos_pago, tasas_itbis, bien_servicio, unidades_medida, estados_dgii, provincias, municipios, monedas}; `provincia` (query): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `catalogo`: string; `total`: integer; `items`: lista de object.
  - HTTP 404: estructura pendiente de especificación.
- Evidencia H2.E/H2.1 del estudiante: los cinco catálogos usados por clientes/productos respondieron HTTP 200. `codigo` es string o integer en provincias (32), string en el municipio observado para `provincia=010000` (una opción), integer en tasas ITBIS (18/16/0), unidades (1–48) y bien/servicio (1/2); `nombre` es string. También se observaron siete municipios `320100`–`320700` para Santo Domingo. OpenAPI 1.5.0 declara `codigo` string para todos, en discrepancia con el servicio. El estudiante comprobó visualmente P03/P08 con el parser corregido.
- Restricciones/dependencias: municipios acepta `provincia` como string de seis dígitos. El parser conserva ceros iniciales y rechaza códigos inválidos; no extrapolar el único municipio observado a todas las provincias. Otros catálogos y errores reales continúan pendientes. Véanse [contratos](API_CONTRACTS.md).

### GET /tasas

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/tasas` → `get` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: `monto` (query): number; `de` (query): string; default=USD; `a` (query): string; default=DOP
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `base`: string; `actualizado`: string / date-time; `fuente`: string; `tasas`: lista de object; `conversion`: object.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /auth/me/foto

- Módulo: VI. Fuente: `paths` → `/auth/me/foto` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `multipart/form-data`: `foto` obligatorio: string / binary.
  - `application/json`: `imagen_base64` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `foto_url`: string; `ancho`: integer; `alto`: integer.
  - HTTP 413: estructura pendiente de especificación.
  - HTTP 422: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### DELETE /auth/me/foto

- Módulo: VI. Fuente: `paths` → `/auth/me/foto` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas/{id}/adjuntos

- Módulo: VI. Fuente: `paths` → `/facturas/{id}/adjuntos` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `factura_id`: string; `ncf`: string; `adjuntos`: lista de Adjunto (esquema oficial).
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### POST /facturas/{id}/adjuntos

- Módulo: VI. Fuente: `paths` → `/facturas/{id}/adjuntos` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `multipart/form-data`: `archivo` obligatorio: string / binary; `categoria`: string {recibo, firma, foto, otro}; default=otro; `descripcion`: string.
  - `application/json`: `imagen_base64` obligatorio: string; `categoria`: string {recibo, firma, foto, otro}; `descripcion`: string.
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `adjunto`: Adjunto (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 413: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### DELETE /facturas/{id}/adjuntos/{adjunto_id}

- Módulo: VI. Fuente: `paths` → `/facturas/{id}/adjuntos/{adjunto_id}` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string; `adjunto_id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### POST /facturas/{id}/compartir

- Módulo: IV (archivos también VI). Fuente: `paths` → `/facturas/{id}/compartir` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo opcional según OpenAPI:
  - `application/json`: `horas`: integer; default=24; minimum=1; maximum=168.
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `url`: string; `expira`: string / date-time; `horas`: integer; `whatsapp_url`: string; `mailto_url`: string.
- Restricciones/dependencias: H4.1 observó dos HTTP 201 tras un reintento manual. H4.C corrigió el prefijo de URL y confirmó apertura y reapertura de la hoja con un solo POST nuevo. Expiración 410 pendiente. Ver [contratos](API_CONTRACTS.md).

### DELETE /facturas/{id}/compartir

- Módulo: IV (archivos también VI). Fuente: `paths` → `/facturas/{id}/compartir` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /archivos/{token}

- Módulo: IV (archivos también VI). Fuente: `paths` → `/archivos/{token}` → `get` en OpenAPI oficial.
- Autenticación: Público, sin Authorization.
- Parámetros: `token` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `image/jpeg`: string / binary.
  - HTTP 200, `image/png`: string / binary.
  - HTTP 200, `application/pdf`: string / binary.
  - HTTP 404: estructura pendiente de especificación.
  - HTTP 410: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /facturas/verificar

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/facturas/verificar` → `get` en OpenAPI oficial.
- Autenticación: Matrícula o token.
- Parámetros: `qr` (query): string; `ncf` (query): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `ncf`: string; `encontrada`: boolean; `valida`: boolean; `mensaje`: string; `coincidencias`: object; `es_mia`: boolean; `consulta_dgii_url`: string; `factura`: object.
  - HTTP 422: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /facturas/{id}/nota-credito

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/facturas/{id}/nota-credito` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: NotaNueva (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 429, `application/json`: Error (esquema oficial).
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `nota`: Factura (esquema oficial); `factura_original`: Factura (esquema oficial).
  - HTTP 409: estructura pendiente de especificación.
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /facturas/{id}/nota-debito

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/facturas/{id}/nota-debito` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: NotaNueva (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 429, `application/json`: Error (esquema oficial).
  - HTTP 201, `application/json`: `ok`: boolean; `mensaje`: string; `nota`: Factura (esquema oficial).
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /facturas/{id}/estado

H3 local: polling cada 3 segundos desde un 201 `enviado`, sin solapamiento, pausa en segundo plano/pestaña oculta/logout y espera `Retry-After` tras 429. No se reemite para recuperar una consulta fallida.

- Módulo: III. Fuente: `paths` → `/facturas/{id}/estado` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `ncf`: string; `track_id`: string nullable; `estado_dgii`: string {enviado, aceptado, aceptado_obs, rechazado}; `nombre_estado`: string; `cambio`: boolean; `es_final`: boolean; `mensaje_dgii`: string nullable; `consultado_en`: string / date-time; `sugerencia`: string nullable.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /empresa

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa` → `get` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `empresa`: MiEmpresa (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### PUT /empresa

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa` → `put` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: MiEmpresaCambios (esquema oficial).
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `mensaje`: string; `empresa`: MiEmpresa (esquema oficial).
  - HTTP 422, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### DELETE /empresa

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### POST /empresa/logo

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa/logo` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `multipart/form-data`: `logo` obligatorio: string / binary.
  - `application/json`: `imagen_base64` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 201, `application/json`: `ok`: boolean; `logo_url`: string; `ancho`: integer; `alto`: integer; `bytes`: integer; `formato`: string.
  - HTTP 413: estructura pendiente de especificación.
  - HTTP 422: estructura pendiente de especificación.
  - HTTP 429, `application/json`: Error (esquema oficial).
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### DELETE /empresa/logo

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa/logo` → `delete` en OpenAPI oficial.
- Autenticación: Authorization heredado; exigencia específica de matrícula/token pendiente.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /empresa/logo-por-defecto

- Módulo: Extra / alternativa no elegida. Fuente: `paths` → `/empresa/logo-por-defecto` → `get` en OpenAPI oficial.
- Autenticación: Público, sin Authorization.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `image/png`: string / binary.
- Restricciones/dependencias: fuera de alcance inicial; consultar la operación oficial antes de planificarla.

### GET /rnc/{rnc}

- Módulo: II. Fuente: `paths` → `/rnc/{rnc}` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: `rnc` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `contribuyente`: object.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /noticias

- Módulo: VII. Fuente: `paths` → `/noticias` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: `pagina` (query): integer; default=1; `por_pagina` (query): integer; default=10
- Paginación/límite: pagina, por_pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `pagina`: integer; `noticias`: lista de object.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /noticias/{id}

- Módulo: VII. Fuente: `paths` → `/noticias/{id}` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: `id` (path, obligatorio): integer
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200: estructura pendiente de especificación.
  - HTTP 404: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /videos

- Módulo: VII. Fuente: `paths` → `/videos` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `videos`: lista de object.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /foro/preguntas

- Módulo: VII. Fuente: `paths` → `/foro/preguntas` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: `buscar` (query): string; `alcance` (query): string {todos, matricula}; `pagina` (query): integer; default=1
- Paginación/límite: pagina según valores anteriores.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `total`: integer; `preguntas`: lista de Pregunta (esquema oficial).
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### POST /foro/preguntas

- Módulo: VII. Fuente: `paths` → `/foro/preguntas` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: ninguno documentado.
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `titulo` obligatorio: string; `contenido` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 201: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### GET /foro/preguntas/{id}

- Módulo: VII. Fuente: `paths` → `/foro/preguntas/{id}` → `get` en OpenAPI oficial.
- Autenticación: Matrícula según descripción; uso de token pendiente de confirmar.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo: no documentado; no inventar campos.
- Respuestas/errores documentados:
  - HTTP 200, `application/json`: `ok`: boolean; `pregunta`: Pregunta (esquema oficial).
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

### POST /foro/preguntas/{id}/respuestas

- Módulo: VII. Fuente: `paths` → `/foro/preguntas/{id}/respuestas` → `post` en OpenAPI oficial.
- Autenticación: Token de sesión.
- Parámetros: `id` (path, obligatorio): string
- Paginación/límite: no documentada/no aplicable.
- Cuerpo obligatorio:
  - `application/json`: `contenido` obligatorio: string.
- Respuestas/errores documentados:
  - HTTP 201: estructura pendiente de especificación.
- Restricciones/dependencias: reglas del módulo en [contratos](API_CONTRACTS.md); detalles no publicados y ejecución real siguen pendientes.

## Alias PATCH descritos, sin operación formal independiente

Se identificaron `PATCH /clientes/{id}`, `PATCH /productos/{id}`, `PATCH /borradores/{id}` y `PATCH /empresa` en las descripciones/sumarios de PUT. Autenticación, headers, parámetros, cuerpo y respuestas remiten a la ficha PUT correspondiente, pero su equivalencia completa no se ha probado. Required en actualización parcial y respuestas exactas quedan pendientes. No se usarán inicialmente.

## Límites del resumen

Las estructuras anidadas y reglas condicionales se consultan en los esquemas oficiales antes de implementar cada hito; este inventario no es un reemplazo de OpenAPI ni un cliente generado. La aplicación no requiere una copia local de la especificación. Los contratos pendientes prioritarios permanecen en [API_CONTRACTS.md](API_CONTRACTS.md#pendientes-priorizados).
