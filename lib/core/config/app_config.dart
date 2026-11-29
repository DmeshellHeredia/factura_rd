/// Configuración que se inyecta en compilación o ejecución local, nunca se
/// guarda en el repositorio. La matrícula no se registra en logs.
class AppConfig {
  const AppConfig({required this.matricula});

  const AppConfig.fromEnvironment()
    : matricula = const String.fromEnvironment('FACTURARD_MATRICULA');

  final String matricula;
  String get transportMatricula => matricula.trim();

  bool get isConfigured => transportMatricula.isNotEmpty;
}
