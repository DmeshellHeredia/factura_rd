# H1 — autenticación y sesión

Base: `bcb1cc33925ba936789f9fcad329289706cd7099` en `main`.

## Restricciones globales

- No realizar llamadas al API académico real ni usar credenciales reales.
- Configurar la matrícula exclusivamente mediante `--dart-define`; no versionar valores locales.
- Mantener el trabajo sin staging, commit ni push al finalizar H1.
- No iniciar H2.

## Tareas

1. Añadir las tres dependencias autorizadas y una configuración local explícita; crear pruebas RED para el contrato HTTP y sus errores.
2. Implementar cliente Dio, modelos, almacenamiento seguro y controlador de sesión; llevar las pruebas de contrato y restauración a GREEN.
3. Sustituir la aplicación de muestra por el flujo Material 3 de registro, acceso, recuperación, cambio obligatorio y sesión, con pruebas de formularios y anti doble envío.
4. Aplicar hardening Android (Internet en release y exclusión de backup), actualizar la documentación H1 y ejecutar validación final.

## Rulings

- La matrícula se inyecta con `--dart-define=FACTURARD_MATRICULA=...`: es configuración local explícita y evita exponerla en el repositorio; si faltara, la aplicación bloquea operaciones remotas.
- La URL base se fija al host oficial y las rutas se limitan a `/apix/`; los redireccionamientos están desactivados para no reenviar autorización a otro host.
