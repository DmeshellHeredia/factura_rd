import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/api/api_client.dart';
import 'core/api/private_api.dart';
import 'core/config/app_config.dart';
import 'features/auth/auth_pages.dart';
import 'features/auth/session_controller.dart';
import 'features/auth/session_store.dart';

class FacturaRdApp extends StatelessWidget {
  const FacturaRdApp({super.key, this.controller, this.privateApi});
  final SessionController? controller;
  final PrivateApi? privateApi;

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<SessionController>(
        create: (_) => controller ?? _newController(),
        child: Builder(
          builder: (context) => ListenableProvider<PrivateApi>.value(
            value: privateApi ?? context.read<SessionController>(),
            child: MaterialApp(
              title: 'FacturaRD',
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                colorSchemeSeed: const Color(0xff156b57),
                useMaterial3: true,
              ),
              home: const AuthSessionGate(),
            ),
          ),
        ),
      );

  SessionController _newController() => SessionController(
    gateway: ApiClient(
      dio: Dio(),
      configuration: const AppConfig.fromEnvironment(),
      diagnostics: kDebugMode ? debugPrint : null,
    ),
    store: SecureSessionStore(),
  )..restore();
}
