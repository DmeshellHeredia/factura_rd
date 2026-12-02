# H2.1 — Validación física de clientes y productos

Fecha: 2 de diciembre de 2026. Evidencia comunicada por el estudiante tras probar el APK H2.E en un Xiaomi Redmi Note 12. El agente no inició sesión ni hizo solicitudes autenticadas al API. Los tipos y estados siguientes proceden del diagnóstico sanitizado y la comprobación visual del estudiante; no se conservan IDs, RNC, correos, matrícula, credenciales ni cuerpos completos.

## Resultado

P01–P12 se aprobaron en sus flujos funcionales: navegación entre Clientes, Productos y Cuenta; listados iniciales vacíos; consulta RNC HTTP 200 con token y autocompletado; catálogos funcionales; creación, búsqueda, detalle, edición y eliminación de clientes y productos. Las operaciones aparecieron en la bitácora académica. El portal mostraba 96 llamadas acumuladas, 76 más que al cierre H1; estas incluyen revalidaciones de sesión y no se atribuyen exclusivamente a H2. Al cierre mostraba 2 usuarios, 0 clientes, 0 productos, 0 borradores y 0 facturas.

Los cinco catálogos respondieron HTTP 200 con `rechazo=ninguno` después de instalar H2.E. Provincias: 32 códigos string/integer mixtos. Distrito Nacional: un municipio con código `010100`; Santo Domingo: siete, `320100`–`320700`. Tasas ITBIS: integer 18/16/0; unidades: 48 integers, 1–48; bien/servicio: integer 1/2. El estudiante comprobó los desplegables y el cambio de provincia. La OpenAPI 1.5.0 declara `codigo` string; el parser H2.E resuelve la diferencia observada.

## Contratos observados

| Ruta | Respuesta observada |
|---|---|
| POST `/clientes` | HTTP 201; `ok: boolean`, `cliente: object`. Se aceptó un cliente sin RNC. |
| GET `/clientes` | HTTP 200; `ok: boolean`, `total`/`pagina`/`por_pagina: integer`, `clientes: list`. |
| GET `/clientes/{id}` | HTTP 200; `ok: boolean`, `cliente: object`; `id`/`nombre: string`, `rnc` nullable, `latitud`/`longitud: number|null`. |
| PUT `/clientes/{id}` | HTTP 200; cliente actualizado. Enviar null para latitud/longitud los vació; el GET posterior devolvió null. El vaciado de nombre comercial se comprobó visualmente. |
| DELETE `/clientes/{id}` | HTTP 200; `ok: boolean`, sin objeto `cliente`. |
| POST `/productos` | HTTP 201; `ok: boolean`, `producto: object`. Se aceptó omitir `codigo`. |
| GET `/productos` | HTTP 200; `ok: boolean`, `total`/`pagina`/`por_pagina: integer`, `productos: list`. |
| GET `/productos/{id}` | HTTP 200; `ok: boolean`, `producto: object`; `id`/`nombre: string`, `precio: number` incluso integer, `codigo` nullable, `tasa_itbis: integer`. |
| PUT `/productos/{id}` | HTTP 200; producto actualizado. |
| DELETE `/productos/{id}` | HTTP 200; `ok: boolean`, sin objeto `producto`. |

Se completaron dos ciclos CRUD de productos. La creación sin código se observó, pero el primer producto se eliminó antes de crear el segundo: no se probó que puedan coexistir dos sin código. El cliente usado para CRUD no tenía RNC, así que tampoco se probó el borrado de un RNC existente. Los PUT enviados por la app incluían campos obligatorios: la aceptación de PUT estrictamente parcial queda pendiente. Los tipos de respuesta resumidos no certifican todos los campos opcionales ni todos los errores posibles.

## HTTP 422 y hallazgos UX

En el segundo ciclo de productos hubo cuatro POST HTTP 422 antes de una creación HTTP 201. El estudiante aportó el detalle sanitizado de uno: `nombre` de un carácter, HTTP 422 con `ok:false`, `error` string que identifica `nombre` y máximo 80 caracteres, y `codigo:"NOMBRE_REQUERIDO"`. Esto identifica el campo de ese rechazo. La [OpenAPI 1.5.0](https://factura.ia3x.com/apix/docs/openapi.yaml) describe `nombre` obligatorio y máximo 80, pero no especifica mínimo; no se infiere una longitud mínima ni la causa de los otros tres rechazos. `ApiClient` convierte 422 a `ApiFailureKind.validation` sin conservar `error`/`codigo`; la UI muestra «Revisa los datos ingresados.» y mantiene el formulario. UX04 queda para H7: feedback específico y seguro, con validaciones locales solo para reglas confirmadas.

UX03: al girar el teléfono tras eliminar un cliente, el listado mostró `BOTTOM OVERFLOWED BY 20 PIXELS`. H7 debe revisar altura reducida, confirmaciones, controles y paginación, además de orientación horizontal, teclado y tamaños pequeños; no bloquear la rotación para ocultarlo. Permanecen también UX02, N5 y B9.
