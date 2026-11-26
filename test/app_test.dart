import 'package:factura_rd/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('La base de FacturaRD inicia sin errores', (tester) async {
    await tester.pumpWidget(const FacturaRdApp());

    expect(find.text('FacturaRD'), findsOneWidget);
    expect(find.text('Facturación electrónica'), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
