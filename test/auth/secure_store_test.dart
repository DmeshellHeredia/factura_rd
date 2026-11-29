import 'package:factura_rd/features/auth/session_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  late Map<String, String> values;
  late int writes;

  setUp(() {
    values = {};
    writes = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = Map<String, dynamic>.from(call.arguments as Map);
          final key = args['key'] as String?;
          switch (call.method) {
            case 'read':
              return values[key];
            case 'write':
              writes++;
              values[key!] = args['value'] as String;
              return null;
            case 'delete':
              values.remove(key);
              return null;
            default:
              throw StateError('unexpected storage operation');
          }
        });
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  test(
    'B1: la sesión se guarda en un único registro y no reaparece tras clear',
    () async {
      final store = SecureSessionStore();
      await store.write(
        PersistedSession('test-token', DateTime.utc(2030), true),
      );
      expect(writes, 1);
      expect((await store.read())?.mustChangePassword, true);
      await store.clear();
      expect(await SecureSessionStore().read(), isNull);
    },
  );

  test('B1: registro incompleto bloquea restauración', () async {
    values['facturard.auth.session.v2'] = '{"token":"incompleto"}';
    await expectLater(
      SecureSessionStore().read(),
      throwsA(isA<SessionDataCorrupt>()),
    );
  });

  test(
    'N3: marca de invalidación persiste independientemente del registro',
    () async {
      final store = SecureSessionStore();
      await store.write(
        PersistedSession('token-de-prueba', DateTime.utc(2030), false),
      );
      await store.markInvalidationPending();
      final restarted = SecureSessionStore();
      expect(await restarted.hasInvalidationPending(), true);
      expect((await restarted.read())?.token, 'token-de-prueba');
      await restarted.clear();
      await restarted.clearInvalidationPending();
      expect(await SecureSessionStore().hasInvalidationPending(), false);
      expect(await SecureSessionStore().read(), isNull);
    },
  );
}
