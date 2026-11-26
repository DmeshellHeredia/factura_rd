# FacturaRD

Proyecto académico individual de Aplicaciones Móviles del ITLA para Android, con el API del curso en DGII TesteCF. Entrega prevista: **9 de diciembre de 2026**.

**Estado: base H0, auditada para publicación en H0.1.** Solo muestra la identidad de la aplicación; no registra usuarios, inicia sesiones ni emite facturas. **H1 está pendiente** y requiere autorización posterior.

## Entorno verificado

- Windows 11; Flutter stable **3.47.7**, Dart **3.13.5**.
- Android minSdk **24**, compile/target **36**; SDK existente.
- JDK Android Studio **25.0.3**, Gradle **9.3.1**, AGP **9.1.0**, Kotlin **2.4.0**; objetivo Java 17.
- Git **2.52.0**. Sin reinstalaciones ni cambios globales.
- Emulador disponible `Pixel_7_2`; ningún Android conectado en la auditoría.

Nombre técnico `factura_rd`; applicationId/namespace **com.dmeshell.facturard**; etiqueta Android **FacturaRD**. Dependencias directas: Flutter SDK, flutter_test y flutter_lints.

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
flutter build apk --debug
git status
git diff --check
```

APK: `build/app/outputs/flutter-apk/app-debug.apk`, ignorado por Git. Es revisión H0, no entrega final. Firma release, avatar e instalación en otro teléfono se planifican en H7/H9.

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

## Repositorio y pendientes

Rama `main`, repositorio [DmeshellHeredia/factura_rd](https://github.com/DmeshellHeredia/factura_rd). Su visibilidad **pública fue autorizada en H0.1**, condicionada a la auditoría previa. El APK, secretos, configuración local y fuentes completas de terceros quedan fuera del repositorio.

Existe una discrepancia académica: el mandato descuenta **3 puntos por trabajo individual** (máximo teórico 17/20); el aviso del foro transcrito por el estudiante fija un máximo de **15/20** y declaración **antes del 5 de diciembre de 2026**. También difieren las reglas de penalización por no declarar. Ver [disposiciones y evidencia](docs/REQUIREMENTS.md#discrepancia-con-el-aviso-del-foro). La confirmación del profesor está pendiente y no altera el alcance técnico. Confirmar el formato de matrícula de transporte antes de H1; no eliminar el guion silenciosamente. No se ha publicado en el foro.

## Reglas

[Mandato](https://factura.ia3x.com/final/), [Swagger](https://factura.ia3x.com/apix/docs/) y [OpenAPI](https://factura.ia3x.com/apix/docs/openapi.yaml).

No incluir secretos en código/logs, desactivar HTTPS, usar GPS ficticio en emisiones reales, reintentar emisiones automáticamente ni automatizar TesteCF. Futuras pruebas de negocio con mocks. Sin backend propio, servicios de pago ni dependencias de módulos futuros hasta su hito.
