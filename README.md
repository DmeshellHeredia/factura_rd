# FacturaRD

## Configuración local

Copiar `config/local.example.json` a `config/local.dev.json` e introducir allí la matrícula propia. El archivo local está ignorado por Git. Ejecutar:

```powershell
flutter run --dart-define-from-file=config/local.dev.json
```

El cliente elimina sólo espacios externos; no prueba formatos alternativos. P01 confirmó que el servicio acepta la configuración local de ocho dígitos sin guion. Las pruebas automáticas usan respuestas simuladas.

Proyecto académico individual de Aplicaciones Móviles del ITLA para Android, con el API del curso en DGII TesteCF. Entrega prevista: **9 de diciembre de 2026**.

**Estado: H1–H4 publicados; H5–H7 aprobados físicamente.** El estudiante aprobó P01–P12 en un Xiaomi Redmi Note 12: navegación, RNC, catálogos y CRUD de clientes y productos. H3 se comprobó físicamente con una E31 aceptada por DGII y dos E32 recibidas por el API pero rechazadas posteriormente con el mismo error externo; la causa no está demostrada y no se autoriza otra E32. H4.1 aprobó historial, detalle, estado, PDF y ambos mapas. H4.C corrigió el enlace temporal y su hoja de compartir quedó aprobada físicamente, con un solo POST y reapertura desde memoria. La paginación con varias páginas y la caducidad del enlace carecen de evidencia física. UX03–UX06 se difieren a H7. Las pruebas automáticas usan mocks. [Evidencia H1](docs/H1_1_REPORT.md), [cierre H1.2](docs/H1_2_REPORT.md), [informe H2](docs/H2_REPORT.md), [correcciones H2.B](docs/H2_B_REPORT.md), [cierre H2.C](docs/H2_C_REPORT.md), [diagnóstico H2.D](docs/H2_D_REPORT.md), [corrección H2.E](docs/H2_E_REPORT.md), [validación H2.1](docs/H2_1_REPORT.md), [cierre H2.2](docs/H2_2_REPORT.md), [informe H3](docs/H3_REPORT.md) e [informe H4](docs/H4_REPORT.md).

## Entorno verificado

- Windows 11; Flutter stable **3.47.7**, Dart **3.13.5**.
- Android minSdk **24**, compile/target **36**; SDK existente.
- JDK Android Studio **25.0.3**, Gradle **9.3.1**, AGP **9.1.0**, Kotlin **2.4.0**; objetivo Java 17.
- Git **2.52.0**. Sin reinstalaciones ni cambios globales.
- Emulador disponible `Pixel_7_2`; ningún Android conectado en la auditoría.

Nombre técnico `factura_rd`; applicationId/namespace **com.dmeshell.facturard**; etiqueta Android **FacturaRD**. H1 añade dio, provider y flutter_secure_storage; H3 incorpora geolocator con permisos de ubicación foreground.

## Ejecución

```powershell
git clone https://github.com/DmeshellHeredia/factura_rd.git
cd factura_rd
flutter pub get
flutter doctor -v
flutter devices
flutter emulators
```

Con teléfono Android conectado y depuración USB autorizada:

```powershell
flutter run -d <id-del-dispositivo-android>
```

Opcionalmente iniciar el emulador existente y consultar su ID:

```powershell
flutter emulators --launch Pixel_7_2
flutter devices
flutter run -d <id-del-emulador>
```

## Validación

```powershell
flutter analyze
flutter test
flutter build apk --debug --dart-define-from-file=config/local.dev.json
git status
git diff --check
```

APK Android instalable: [Release v1.0.0](https://github.com/DmeshellHeredia/factura_rd/releases/tag/v1.0.0). El APK se distribuye como asset del Release y queda fuera de Git. La variante release utiliza la clave debug configurada actualmente; H7 confirmó su instalación.

## Documentación

- [Informe H0 y resultados reales](docs/H0_REPORT.md).
- [Auditoría previa a publicación H0.1](docs/H0_1_AUDIT.md).
- [Requisitos, rúbrica y penalizaciones](docs/REQUIREMENTS.md).
- [Contratos y pendientes](docs/API_CONTRACTS.md).
- [Inventario de operaciones y esquemas](docs/API_ENDPOINTS.md).
- [Arquitectura](docs/ARCHITECTURE.md).
- [Dependencias evaluadas](docs/DEPENDENCIES.md).
- [Plan H0–H9](docs/IMPLEMENTATION_PLAN.md).
- [Matriz de aceptación](docs/ACCEPTANCE_CRITERIA.md).
- [Fuentes y procedencia](docs/sources/README.md).
- [Implementación local H3](docs/H3_REPORT.md) y [correcciones H3.B con protocolo físico H3.1](docs/H3_B_REPORT.md).
- [H3.C: seguimiento DGII y evidencia física sanitizada](docs/H3_C_REPORT.md).
- [H4/H4.C: historial, detalle, PDF y mapas validados; corrección local del enlace](docs/H4_REPORT.md).
- [H5: dashboard, foto de perfil y adjuntos; cierre físico](docs/H5_REPORT.md).
- [H6: contenido y comunidad; cierre físico](docs/H6_REPORT.md).
- [H7: presentación, icono y APK release de revisión](docs/H7_REPORT.md).

## Repositorio y pendientes

Rama `main`, repositorio [DmeshellHeredia/factura_rd](https://github.com/DmeshellHeredia/factura_rd). Su visibilidad **pública fue autorizada en H0.1**, condicionada a la auditoría previa. El APK, secretos, configuración local y fuentes completas de terceros quedan fuera del repositorio.

Existe una discrepancia académica: el mandato descuenta **3 puntos por trabajo individual** (máximo teórico 17/20); el aviso del foro transcrito por el estudiante fija un máximo de **15/20** y declaración **antes del 5 de diciembre de 2026**. También difieren las reglas de penalización por no declarar. Ver [disposiciones y evidencia](docs/REQUIREMENTS.md#discrepancia-con-el-aviso-del-foro). La confirmación del profesor está pendiente y no altera el alcance técnico. P01 confirmó el formato de transporte local de ocho dígitos; el cliente no elimina el guion silenciosamente. No se ha publicado en el foro.

## Reglas

[Mandato](https://factura.ia3x.com/final/), [Swagger](https://factura.ia3x.com/apix/docs/) y [OpenAPI](https://factura.ia3x.com/apix/docs/openapi.yaml).

No incluir secretos en código/logs, desactivar HTTPS, usar GPS ficticio en emisiones reales, reintentar emisiones automáticamente ni automatizar TesteCF. Futuras pruebas de negocio con mocks. Sin backend propio, servicios de pago ni dependencias de módulos futuros hasta su hito.
