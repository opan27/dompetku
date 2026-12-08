import 'package:dompetku/services/biometric_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

/// LocalAuthentication palsu; tiap method bisa diatur hasil/exception-nya.
class _FakeLocalAuth implements LocalAuthentication {
  bool supported = true;
  bool canCheck = true;
  List<BiometricType> enrolled = [BiometricType.fingerprint];
  Object? authError;
  bool authResult = true;
  AuthenticationOptions? lastOptions;
  String? lastReason;

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> get canCheckBiometrics async => canCheck;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => enrolled;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<dynamic> authMessages = const [],
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    lastReason = localizedReason;
    lastOptions = options;
    if (authError != null) throw authError!;
    return authResult;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _FakeLocalAuth auth;
  late LocalAuthBiometricService service;

  setUp(() {
    auth = _FakeLocalAuth();
    service = LocalAuthBiometricService(auth);
  });

  group('isAvailable', () {
    test('true kalau didukung & ada biometrik terdaftar', () async {
      expect(await service.isAvailable(), isTrue);
    });

    test('false kalau perangkat tidak mendukung', () async {
      auth.supported = false;
      expect(await service.isAvailable(), isFalse);
    });

    test('false kalau tidak bisa cek biometrik', () async {
      auth.canCheck = false;
      expect(await service.isAvailable(), isFalse);
    });

    test('false kalau belum ada sidik jari terdaftar', () async {
      auth.enrolled = [];
      expect(await service.isAvailable(), isFalse);
    });

    test('false tanpa plugin (MissingPluginException)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      expect(await LocalAuthBiometricService().isAvailable(), isFalse);
    });
  });

  group('authenticate', () {
    test('biometricOnly & meneruskan alasan', () async {
      expect(await service.authenticate(reason: 'Buka Dompetku'), isTrue);
      expect(auth.lastReason, 'Buka Dompetku');
      expect(auth.lastOptions?.biometricOnly, isTrue);
    });

    test('ditolak/batal → false', () async {
      auth.authResult = false;
      expect(await service.authenticate(reason: 'x'), isFalse);
    });

    test('PlatformException → false', () async {
      auth.authError = PlatformException(code: 'LockedOut');
      expect(await service.authenticate(reason: 'x'), isFalse);
    });

    test('MissingPluginException → false', () async {
      auth.authError = MissingPluginException();
      expect(await service.authenticate(reason: 'x'), isFalse);
    });
  });
}
