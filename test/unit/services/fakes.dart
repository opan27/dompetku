// Pengganti in-memory untuk test service.
import 'package:dompetku/services/biometric_service.dart';
import 'package:dompetku/services/secure_store.dart';

class InMemorySecureStore implements SecureStore {
  InMemorySecureStore([Map<String, String>? initial])
      : values = {...?initial};

  final Map<String, String> values;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> delete(String key) async => values.remove(key);
}

class FakeBiometricService implements BiometricService {
  FakeBiometricService({this.available = true, this.authResult = true});

  bool available;
  bool authResult;
  int authCalls = 0;
  String? lastReason;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate({required String reason}) async {
    authCalls++;
    lastReason = reason;
    return authResult;
  }
}
