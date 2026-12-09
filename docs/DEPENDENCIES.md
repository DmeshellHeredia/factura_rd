# Evaluación de dependencias — H0

> H1 añade solamente `dio`, `provider` y `flutter_secure_storage`, fijadas en `pubspec.lock`.

Fecha: 2026-11-26. H0 no instaló dependencias de módulos futuros. H1 añadió solamente dio, provider y flutter_secure_storage; versiones exactas en pubspec.lock. Desarrollo: flutter_test y flutter_lints 6.0.0.

Entorno: Flutter 3.47.7, Dart 3.13.5, minSdk 24, compile/target 36, AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0, Java host 25.0.3 y objetivo Java 17. Las versiones observadas no son versiones fijadas ni una afirmación de última publicación.

| Paquete | Uso / hito | Evidencia y compatibilidad documental | Decisión |
|---|---|---|---|
| [dio](https://pub.dev/packages/dio) | HTTP, multipart, PDF / H1 | Pub.dev respondió 5.11.1, Dart >=2.18 <4: satisfecho. Context7 confirma interceptores/cancelación. | Propuesto; sin logs sensibles ni retries de emisión. |
| [provider](https://github.com/rrousselgit/provider) | Sesión/controladores / H1 | Context7 identifica 6.1.5+1, Dart >=2.12 <4, Flutter >=1.16: satisfechos. | Propuesto; único paquete de gestión de estado. |
| [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) | Token / H1 | Pub.dev respondió 11.2.0, Dart >=3.8 <4 y Flutter >=3.19: satisfechos. Context7 indica Android mínimo 23 para cifrado; proyecto min 24. | Propuesto; revisar backup/reinicio. Sin biometría fuera de alcance. |
| [geolocator](https://github.com/Baseflow/flutter-geolocator) | GPS / H3 | 14.1.2 resuelto por `flutter pub get`; Dart ^3.13.5 y AndroidX/compileSdk 36 satisfacen los requisitos consultados en Context7 (compileSdk ≥35). | Integrado y comprobado físicamente en E31/E32; permisos foreground coarse/fine, sin ubicación en segundo plano ni fallback ficticio. |
| [flutter_map](https://github.com/fleaflet/flutter_map) | Mapa / H4 | Versión estable 8.4.0 resuelta; compatible con Flutter y latlong2 del proyecto. | Integrado con atribución OpenStreetMap; ambos mapas comprobados físicamente. |
| [latlong2](https://pub.dev/packages/latlong2/versions) | Coordenadas / H4 | Versión 0.10.1 resuelta y compatible con flutter_map 8.4.0. | Integrado para coordenadas registradas por el servidor. |
| [image_picker](https://pub.dev/packages/image_picker/changelog) | Cámara/galería / H5 | Context7 enumera 1.2.4; cambio 1.2.1 exige Flutter >=3.29, Dart >=3.7, Android 24+, satisfechos. Confirmar release elegida. | Propuesto; recuperar lost data, validar cancelación/tamaño. |
| [fl_chart](https://github.com/imanneo/fl_chart) | Gráfico / H5 | Pubspec oficial obtenido mediante GitHub: 1.3.1, Dart >=3.6.2 <4 / Flutter >=3.27.4; satisfechos. Context7 no recuperó esos mínimos y se usó fuente primaria directa. | Propuesto; confirmar versión publicada/resolución conjunta al integrar. |
| [share_plus](https://pub.dev/packages/share_plus) | Compartir / H4 | Versión 13.3.1 resuelta; compiló en el APK debug H4.C. | Hoja nativa comprobada físicamente para PDF y enlace temporal; reapertura del enlace desde memoria. |
| [url_launcher](https://pub.dev/packages/url_launcher) | URLs / H4/H6 | Pub.dev respondió 6.3.3, Dart ^3.11 / Flutter >=3.41: satisfechos. Context7 advierte queries Android para canLaunchUrl y mínimo 24 en versiones Android recientes. | Propuesto; no garantiza abrir un PDF privado local por sí solo. |

## Límites de la verificación

Se consultó Context7 (resolve-library-id y query-docs) para Flutter y los diez paquetes. Tres consultas iniciales de metadatos pub.dev respondieron; las restantes y una repetición se interrumpieron por conexión. No se usan valores arrastrados de una consulta fallida como versiones verificadas. Cada fila identifica su fuente; datos no recuperados quedan pendientes.

Comparar mínimos no equivale a resolver/compilar plugins. Se pospone deliberadamente esa instalación para respetar H0. Por hito: escoger release estable, resolver pubspec/lock, revisar transitivas y AGP, analizar, probar y compilar Android. Si hay incompatibilidad con AGP 9, evaluar versión compatible o ajuste local mínimo con evidencia, sin reinstalar herramientas globales.

No añadir ahora paquetes de apertura PDF, reproducción embebida, compresión adicional ni mapas de pago. H4 decidirá mecanismo mínimo de apertura local autenticada; H6 probará reproducción por URL oficial; H5 evaluará dimensiones/calidad de image_picker antes de justificar otro paquete.

Actualización H5: pub resolvió image_picker 1.2.4, fl_chart 1.3.2 y http_parser 4.1.2 como dependencia directa para MIME multipart. Se usan dimensiones/calidad de image_picker; no se agregó compresor ni permisos amplios. Validación física aprobada posteriormente.

Actualización H6: `url_launcher 6.3.3` quedó resuelto para abrir la URL HTTPS oficial de videos en una aplicación externa. La reproducción real en Android fue aprobada posteriormente.
