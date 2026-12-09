# H7 — Presentación y calidad local

H6 fue aprobado física y automáticamente según evidencia comunicada por el estudiante. Esta intervención no realizó publicaciones ni llamadas reales.

Se redujo la altura de la navegación inferior en horizontal y se añadió espacio al final de las listas de Inicio, Cuenta, facturas y detalles. El contenido sigue bajo `SafeArea` y permite desplazar gráficos y controles hasta quedar por encima de la navegación. En Contenido, las filas de Noticias, Videos y Foro usan espaciado consistente, miniaturas de tamaño uniforme y títulos de dos líneas con puntos suspensivos; el selector de sección se desplaza horizontalmente con texto ampliado.

La carga y el bloqueo de doble envío existentes se conservaron. El error HTTP 422 puede presentar el mensaje del API cuando pasa una validación conservadora que excluye direcciones, identificadores y texto sospechoso; de lo contrario se muestra el mensaje genérico. El diagnóstico H4 identifica `POST /facturas/calcular` con su ruta propia, sin clasificarlo como detalle ni incluir datos privados.

El icono usa la foto cuadrada autorizada del único integrante, recortada como retrato sin texto ni otros datos. El archivo fuente y los mipmaps se guardan localmente. La configuración `release` existente todavía firma con la clave debug: el APK resultante sirve para revisión y debe identificarse como **release con firma debug**, no como entrega firmada definitivamente. No se modificó la configuración de firma.

Se agregaron pruebas puntuales del layout horizontal, títulos con texto ampliado, mensaje seguro y ruta del diagnóstico. La prueba física en el teléfono sigue siendo necesaria para confirmar rotación y visibilidad en todos los módulos.

Validación local: `dart format lib test` sin cambios pendientes, `flutter analyze` sin incidencias, `flutter test` con **201 pruebas aprobadas**, y `git diff --check` sin errores (solo avisos de normalización de finales de línea). Antes de compilar release había **22.77 GiB** libres.

APK de revisión: `build/app/outputs/flutter-apk/app-release.apk`, **57,276,152 bytes**, SHA-256 `849EEF28E0B4C5A04860C9AC28FAF9522D4EFFF86532E4DB2174CFBAD5C70B4A`. `aapt` confirmó `com.dmeshell.facturard`, minSdk **24** y targetSdk **36**. Quedaron **21.29 GiB** libres. La firma continúa siendo la clave debug por la configuración release vigente; el APK aún no se había instalado en esta etapa. Estos resultados preceden a la publicación.

## Cierre físico comunicado

El estudiante aprobó el diseño horizontal, la presentación compacta de Contenido y el icono con retrato. El APK release indicado se instaló correctamente. Esta confirmación posterior reemplaza únicamente los pendientes físicos de esos elementos descritos arriba; la firma sigue siendo debug según la configuración existente. No se adjuntan capturas ni datos reales.
