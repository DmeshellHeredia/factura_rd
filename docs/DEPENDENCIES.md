# Evaluación de dependencias — H0

> H1 añade solamente `dio`, `provider` y `flutter_secure_storage`, fijadas en `pubspec.lock`.

Fecha: 2026-11-26. H0 no instaló dependencias de módulos futuros. H1 añadió solamente dio, provider y flutter_secure_storage; versiones exactas en pubspec.lock. Desarrollo: flutter_test y flutter_lints 6.0.0.

Entorno: Flutter 3.47.7, Dart 3.13.5, minSdk 24, compile/target 36, AGP 9.1.0, Gradle 9.3.1, Kotlin 2.4.0, Java host 25.0.3 y objetivo Java 17. Las versiones observadas no son versiones fijadas ni una afirmación de última publicación.

| Paquete | Uso / hito | Evidencia y compatibilidad documental | Decisión |
|---|---|---|---|
| [dio](https://pub.dev/packages/dio) | HTTP, multipart, PDF / H1 | Pub.dev respondió 5.11.1, Dart >=2.18 <4: satisfecho. Context7 confirma interceptores/cancelación. | Propuesto; sin logs sensibles ni retries de emisión. |
| [provider](https://github.com/rrousselgit/provider) | Sesión/controladores / H1 | Context7 identifica 6.1.5+1, Dart >=2.12 <4, Flutter >=1.16: satisfechos. | Propuesto; único paquete de gestión de estado. |
| [flutter_secure_storage](https://pub.dev/packages/flutter_secure_storage) | Token / H1 | Pub.dev respondió 11.2.0, Dart >=3.8 <4 y Flutter >=3.19: satisfechos. Context7 indica Android mínimo 23 para cifrado; proyecto min 24. | Propuesto; revisar backup/reinicio. Sin biometría fuera de alcance. |
| [geolocator](https://github.com/Baseflow/flutter-geolocator) | GPS / H3 | Pubspec oficial consultado directamente: 14.1.2, Dart ^3.5 / Flutter >=2.8; satisfechos. Context7 pide AndroidX y compileSdk 35; proyecto usa AndroidX/36. | Propuesto; permisos foreground, sin fallback ficticio; verificar transitivas al integrar. |
| [flutter_map](https://github.com/fleaflet/flutter_map) | Mapa / H4 | Pubspec directo 8.4.0-dev.1: Dart >=3.10 <4 / Flutter >=3.41, satisfechos; latlong2 >=0.9.1 <0.11. Difiere de mínimos indexados por Context7: prevalece fuente directa. No se selecciona esa prerelease. | Propuesto; elegir estable, tiles gratuitos y atribución en H4. |
| [latlong2](https://pub.dev/packages/latlong2/versions) | Coordenadas / H4 | Context7 identifica 0.10.1 con mínimo Dart 3.0, satisfecho. | Resolver conjuntamente con restricciones de flutter_map. |
| [image_picker](https://pub.dev/packages/image_picker/changelog) | Cámara/galería / H5 | Context7 enumera 1.2.4; cambio 1.2.1 exige Flutter >=3.29, Dart >=3.7, Android 24+, satisfechos. Confirmar release elegida. | Propuesto; recuperar lost data, validar cancelación/tamaño. |
| [fl_chart](https://github.com/imanneo/fl_chart) | Gráfico / H5 | Pubspec oficial obtenido mediante GitHub: 1.3.1, Dart >=3.6.2 <4 / Flutter >=3.27.4; satisfechos. Context7 no recuperó esos mínimos y se usó fuente primaria directa. | Propuesto; confirmar versión publicada/resolución conjunta al integrar. |
| [share_plus](https://pub.dev/packages/share_plus) | Compartir / H4 | Context7 13.3.1: Flutter >=3.38.1, Dart >=3.10 <4, Java 17, Kotlin 2.2.0, AGP >=8.12.1, Gradle >=8.13. Entorno supera mínimos. | Propuesto; compatibilidad real con AGP 9/Java 25 requiere compilar plugin. |
| [url_launcher](https://pub.dev/packages/url_launcher) | URLs / H4/H6 | Pub.dev respondió 6.3.3, Dart ^3.11 / Flutter >=3.41: satisfechos. Context7 advierte queries Android para canLaunchUrl y mínimo 24 en versiones Android recientes. | Propuesto; no garantiza abrir un PDF privado local por sí solo. |

## Límites de la verificación

Se consultó Context7 (resolve-library-id y query-docs) para Flutter y los diez paquetes. Tres consultas iniciales de metadatos pub.dev respondieron; las restantes y una repetición se interrumpieron por conexión. No se usan valores arrastrados de una consulta fallida como versiones verificadas. Cada fila identifica su fuente; datos no recuperados quedan pendientes.

Comparar mínimos no equivale a resolver/compilar plugins. Se pospone deliberadamente esa instalación para respetar H0. Por hito: escoger release estable, resolver pubspec/lock, revisar transitivas y AGP, analizar, probar y compilar Android. Si hay incompatibilidad con AGP 9, evaluar versión compatible o ajuste local mínimo con evidencia, sin reinstalar herramientas globales.

No añadir ahora paquetes de apertura PDF, reproducción embebida, compresión adicional ni mapas de pago. H4 decidirá mecanismo mínimo de apertura local autenticada; H6 probará reproducción por URL oficial; H5 evaluará dimensiones/calidad de image_picker antes de justificar otro paquete.
