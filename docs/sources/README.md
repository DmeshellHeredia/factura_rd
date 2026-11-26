# Procedencia de fuentes H0

Consultadas el **26 de noviembre de 2026**, America/Santo_Domingo, mediante GET de documentación pública. Sin Authorization académico, login, registro ni operaciones de negocio. Las fechas no se toman del reloj UTC del host para la planificación.

| Fuente | URL | Evidencia local |
|---|---|---|
| Mandato/rúbrica | https://factura.ia3x.com/final/ y fragmento #rubrica | REQUIREMENTS.md y ACCEPTANCE_CRITERIA.md; HTML original local excluido de Git |
| Entrada pública API | https://factura.ia3x.com/apix | API_CONTRACTS.md registra los campos observados y versión 1.0.0 |
| Swagger UI | https://factura.ia3x.com/apix/docs/ | Su configuración apunta a /apix/docs/openapi.yaml |
| OpenAPI | https://factura.ia3x.com/apix/docs/openapi.yaml | Referencia oficial y resumen derivado; OpenAPI 3.0.3 / versión 1.5.0 consultada |
| Muestra web | https://factura.ia3x.com/final/app/ | HTML leído; referencia app.js |
| Código público muestra | https://factura.ia3x.com/final/app/app.js | Inspección estática; copia local excluida de Git |

El original OpenAPI contiene ejemplos públicos de usuarios, claves, tokens y coordenadas; se distinguieron de credenciales reales durante la auditoría y se omitieron del resumen publicado. El HTML/JS de la muestra contiene una cuenta demo pública y código ajeno: no se incluye en el repositorio ni se utiliza como código de la app.

**Decisión de publicación H0.1:** no se identificó licencia ni autorización clara de redistribución en la especificación consultada (`info` solo contiene title, version y description). No se deduce permiso de copia del acceso público. Se excluyen el YAML completo, la reproducción integral de sus schemas y el generador que los copiaba. Se mantienen únicamente los enlaces oficiales, hechos técnicos necesarios y documentación derivada. La copia local y el generador quedan ignorados; no son requisitos para clonar, compilar ni ejecutar FacturaRD.

SHA-256 de las descargas consultadas (trazabilidad, sin redistribuir su contenido):

```text
openapi.yaml  E198B050B253E1E3C981B3066AE8A78957E3310AA56C0C03FB1AE37796BED738
mandato.html  463B7FFE158F243F46915C99876B90286F469DEC5A40C331406FD5531F62BA0C
demo-app.js   DD5C1958E8372E5F60E2FC97947D54C4C50859FC8AE538EF4CD4AA3596F4449E
```

La muestra usa Authorization token/matrícula en `api()` (línea 40), lee `me.usuario` (332), maneja PDF como blob (456) y contiene ubicación fallback (11, 83–90). Estas observaciones informan los pendientes y contradicciones; no prueban contratos de servidor. No se ejecutó la muestra ni se pulsó «Usar cuenta demo».

El inventario público resume las 59 operaciones formales y distingue cuatro alias PATCH. Antes de implementar un hito, consultar su contrato en la fuente oficial y revisar diferencias; no asumir que este resumen reemplaza los schemas completos. No hay generador de código ni dependencia Python/PyYAML necesaria para la aplicación publicada.

Documentación técnica: Flutter y diez paquetes consultados con Context7. Cuando el índice no recuperó mínimos o difería, se usó pubspec del repositorio oficial. Ver [DEPENDENCIES.md](../DEPENDENCIES.md). Varias conexiones a pub.dev/raw GitHub fueron interrumpidas; las restricciones no obtenidas por esa vía no se inventaron. La consulta por GitHub de fl_chart y las lecturas directas de geolocator/flutter_map completaron la evaluación documental.
