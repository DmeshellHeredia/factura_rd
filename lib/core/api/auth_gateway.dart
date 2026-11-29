import 'api_client.dart';

/// Puerto de autenticación para mantener la sesión testeable sin red.
abstract interface class AuthGateway {
  Future<void> register({
    required String email,
    required String firstName,
    required String lastName,
    required String password,
  });

  Future<ApiSession> login({required String email, required String password});
  Future<String> resetPassword({required String email});
  Future<Map<String, dynamic>> currentUser(String token);
  Future<void> changePassword({
    required String token,
    required String newPassword,
    String? currentPassword,
  });
  Future<void> logout(String token);
}
