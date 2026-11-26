import 'package:flutter/material.dart';

/// Base mínima de H0. Los módulos se incorporarán en sus respectivos hitos.
class FacturaRdApp extends StatelessWidget {
  const FacturaRdApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FacturaRD',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF156B57)),
      home: Scaffold(
        appBar: AppBar(title: const Text('FacturaRD')),
        body: const SafeArea(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Facturación electrónica', textAlign: TextAlign.center),
            ),
          ),
        ),
      ),
    );
  }
}
