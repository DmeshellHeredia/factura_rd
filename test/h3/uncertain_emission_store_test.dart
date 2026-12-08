import 'package:factura_rd/features/invoices/uncertain_emission_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('marcadores A y B quedan aislados y clear exige UID exacto', () async {
    final values = MemorySecureValues();
    final a = SecureUncertainEmissionStore(values);
    final b = SecureUncertainEmissionStore(values);
    await a.write('usuario-a', 'uid-a');
    await b.write('usuario-b', 'uid-b');
    expect((await a.read('usuario-a')).uid, 'uid-a');
    expect((await b.read('usuario-b')).uid, 'uid-b');
    await expectLater(a.clear('usuario-a', 'uid-equivocado'), throwsException);
    await a.clear('usuario-a', 'uid-a');
    expect((await a.read('usuario-a')).uid, isNull);
    expect((await b.read('usuario-b')).uid, 'uid-b');
  });

  test('marcador legacy sin propietario no se asigna ni borra', () async {
    final values = MemorySecureValues()
      ..values['facturard.invoice.pending_uid.v1'] = 'uid-antiguo';
    final store = SecureUncertainEmissionStore(values);
    final state = await store.read('usuario-b');
    expect(state.uid, isNull);
    expect(state.legacyUnowned, isTrue);
    await expectLater(store.write('usuario-b', 'uid-nuevo'), throwsException);
    expect(values.values['facturard.invoice.pending_uid.v1'], 'uid-antiguo');
  });
}

class MemorySecureValues implements SecureValues {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}
