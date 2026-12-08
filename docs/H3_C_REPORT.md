# H3.C — Seguimiento DGII

Fecha: 6 de diciembre de 2026. Trabajo local en `main`, base `ad2823815b370826ec02659b944e38ee2be1eb94`. La evidencia física fue comunicada por el estudiante; esta corrección no hizo solicitudes autenticadas ni emitió facturas.

## Evidencia y causa

La emisión E32 devolvió HTTP 201 y la consulta de estado HTTP 200 dos veces. El diagnóstico sanitario indicó `estado_documentado=true`, `final=true`, `estructura=ninguna`, `faltantes=ninguno`; `nombre_estado` y `mensaje_dgii` eran strings, mientras `track_id` y `consultado_en` estaban ausentes. La interfaz mostró «rechazado», «Seguimiento pendiente» y un error genérico.

`InvoiceStatus.fromJson` admitía `track_id` ausente, pero exigía `consultado_en` mediante `requireString`. Esa excepción descartaba la respuesta HTTP 200 antes de que `InvoiceController` actualizara `status`. La pantalla conservaba el estado inicial de la factura y clasificaba la excepción como fallo de consulta. El diagnóstico solo evaluaba unos campos y por eso no detectó esta exigencia interna del parser. HTTP 201 confirma recepción de la factura; `estado_dgii: rechazado` y `es_final: true` son el resultado fiscal de la consulta, no un error de transporte.

## Corrección

- `invoice_models.dart`: `consultado_en` es opcional, como `track_id`. Los campos `estado_dgii`, `es_final` y `nombre_estado` siguen validados. La ausencia de fecha no invalida un estado final.
- `invoice_controller.dart`: la lógica existente asigna el estado válido, borra errores de consulta anteriores y detiene el polling al recibir `es_final: true`; la regresión cubre ese flujo y confirma que no hay otro POST.
- `invoice_page.dart`: distingue «Rechazada por DGII (estado final)» de «Seguimiento pendiente», muestra el motivo de `mensaje_dgii` con redacción de enlaces, correos, identificadores, credenciales etiquetadas y números extensos, y ofrece un aviso seguro si no hay motivo. No imprime cuerpos ni credenciales en logs. El mensaje queda limitado a 240 caracteres.
- `h3_contract_diagnostics.dart`: se eliminó `envio_dgii_documentado=false`. OpenAPI 1.5.0 describe `envio_dgii` como `string` y menciona RFCE o e-CF completo, pero **no declara un enum ni una grafía exacta**. El booleano anterior era un falso negativo de una lista local de textos. Se registra el tipo sin publicar el valor real; su significado exacto sigue pendiente de evidencia sanitizada.

Las protecciones de UID persistente, recuperación por coincidencia exacta y bloqueo de reemisión incierta se mantienen. Un rechazo DGII final no borra una factura recibida ni se interpreta como permiso para reemitirla.

## Regresiones y validación

Se añadieron respuestas simuladas con la forma observada para repositorio, controlador e interfaz, más una comprobación del diagnóstico de `envio_dgii`. No contienen datos reales. `dart format lib test` finalizó, `flutter analyze` no halló incidencias, `flutter test --reporter compact` aprobó **147/147** pruebas en una sola ejecución y `git diff --check` salió 0 (solo avisos de normalización CRLF/LF de archivos ya modificados).

Antes del build había **33.4 GiB** libres. `flutter build apk --debug --dart-define-from-file=config/local.dev.json` terminó correctamente. El APK final es `build/app/outputs/flutter-apk/app-debug.apk`, 190 459 134 bytes (181.64 MiB), fecha local 2026-12-06 01:45:31, SHA-256 `C6DE37B1D5AE446444B99B26CF5BFD3BF61D63A9675713459975F0965BA73E0C`. `aapt` confirmó `com.dmeshell.facturard`, Internet y ubicación coarse/fine; sin ubicación en segundo plano. Quedaban **33.4 GiB** libres después. Los avisos Java/SDK del build no impidieron compilar.

Git: rama `main`, HEAD y `origin/main` en `ad2823815b370826ec02659b944e38ee2be1eb94`. Los cambios de H3 siguen locales y sin staging. No se borraron datos de la aplicación.

## Pendientes de H7

| ID | Hallazgo | Trabajo diferido |
|---|---|
| UX05 | El error de GPS se muestra poco visible. | Aviso destacado cerca de la acción, con instrucción concreta y accesible; no disparar una emisión para probarlo. |
| UX06 | La presentación del rechazo DGII necesita jerarquía visual clara. | Diferenciar recepción HTTP, rechazo fiscal final y error de consulta; destacar motivo sanitizado y evitar mensajes simultáneos contradictorios. |
| Formato monetario | Algunas cifras se muestran con precisión variable. | Presentar importes en RD$ con dos decimales sin cambiar el cálculo del servidor. |
| Descuento | La unidad aún requiere confirmación contractual. | Preparar la etiqueta «Descuento (RD$)» solicitada para H7 y verificar primero su semántica con `/facturas/calcular`, sin emitir. OpenAPI no declara la unidad. |

La forma exacta de `envio_dgii`, las reglas fiscales del rechazo y los campos opcionales observados deben contrastarse con más evidencia autorizada en H3.1. H4 no se inició. No se instalará automáticamente el APK, ni se hará staging, commit o push.

Actualización posterior H4.1 (6 de diciembre de 2026): el estudiante recuperó la E32 existente con GET de historial y detalle. Confirmó físicamente que el rechazo DGII final muestra el motivo, no presenta «Seguimiento pendiente» y no inicia polling; las consultas adicionales fueron manuales. Esta validación corresponde a H3.C en la factura observada, no a las emisiones aceptadas aún pendientes de H3.1.
