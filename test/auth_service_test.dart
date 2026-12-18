import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/auth_service.dart';
import 'package:swifty_protein/core/services/pbkdf2.dart';

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    AuthService.deriveKey = (p, s, i, l) async => pbkdf2Sha256(p, s, i, l);
  });

  group('PBKDF2-HMAC-SHA256 matches published test vectors', () {
    final password = utf8.encode('password');
    final salt = utf8.encode('salt');

    test('1 iteration', () {
      expect(
        _hex(pbkdf2Sha256(password, salt, 1, 32)),
        '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b',
      );
    });

    test('4096 iterations', () {
      expect(
        _hex(pbkdf2Sha256(password, salt, 4096, 32)),
        'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a',
      );
    });

    test('key longer than one block (RFC 7914)', () {
      expect(
        _hex(pbkdf2Sha256(utf8.encode('passwd'), salt, 1, 64)),
        '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc'
        '49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783',
      );
    });
  });

  test('hashes record their scheme and iteration count', () async {
    final hash = await AuthService.hashPassword(
      'pass123',
      'salt',
      iterations: 10,
    );
    expect(hash, startsWith(r'pbkdf2-sha256$10$'));
    expect(await AuthService.verifyPassword('pass123', 'salt', hash), isTrue);
    expect(await AuthService.verifyPassword('pass124', 'salt', hash), isFalse);
  });

  test('constantTimeEquals', () {
    expect(AuthService.constantTimeEquals('abc', 'abc'), isTrue);
    expect(AuthService.constantTimeEquals('abc', 'abd'), isFalse);
    expect(AuthService.constantTimeEquals('abc', 'abcd'), isFalse);
  });

  test('Password validation rules', () {
    expect(AuthService.validatePassword('123'), isNotNull);
    expect(AuthService.validatePassword('abcdef'), isNotNull); // no numbers
    expect(AuthService.validatePassword('123456'), isNotNull); // no letters
    expect(AuthService.validatePassword('pass123'), isNull);
  });

  test('Username validation rules', () {
    expect(AuthService.validateUsername('a'), isNotNull);
    expect(AuthService.validateUsername('user!@#'), isNotNull);
    expect(AuthService.validateUsername('valid_user_1'), isNull);
  });

  test('Registration and password login', () async {
    final reg = await AuthService.register('scientist1', 'protein2026');
    expect(reg.success, isTrue);

    final dup = await AuthService.register('scientist1', 'anotherpass1');
    expect(dup.success, isFalse);

    final wrongPass = await AuthService.loginWithPassword(
      'scientist1',
      'wrongpass1',
    );
    expect(wrongPass.success, isFalse);

    final ok = await AuthService.loginWithPassword('scientist1', 'protein2026');
    expect(ok.success, isTrue);
  });

  test(
    'Accounts hashed with the old scheme still sign in and get upgraded',
    () async {
      // The pre-PBKDF2 scheme: HMAC(password, salt) re-applied 5000 times.
      final hmac = Hmac(sha256, utf8.encode('oldpass1'));
      var digest = hmac.convert(utf8.encode('oldsalt'));
      for (var i = 0; i < 5000; i++) {
        digest = hmac.convert(digest.bytes);
      }
      FlutterSecureStorage.setMockInitialValues({
        'user_veteran': digest.toString(),
        'salt_veteran': 'oldsalt',
      });

      final wrong = await AuthService.loginWithPassword('veteran', 'oldpass2');
      expect(wrong.success, isFalse);

      final ok = await AuthService.loginWithPassword('veteran', 'oldpass1');
      expect(ok.success, isTrue);

      const storage = FlutterSecureStorage();
      final stored = await storage.read(key: 'user_veteran');
      expect(
        stored,
        startsWith('pbkdf2-sha256\$${AuthService.pbkdf2Iterations}\$'),
      );

      final again = await AuthService.loginWithPassword('veteran', 'oldpass1');
      expect(again.success, isTrue);
    },
  );

  test('Biometric unlock is refused when no account exists', () async {
    expect(await AuthService.getBiometricUser(), isNull);
    final result = await AuthService.authenticateWithBiometrics();
    expect(result.success, isFalse);
    expect(result.errorMessage, contains('password once'));
  });

  test('Biometric unlock targets the last signed-in account', () async {
    await AuthService.register('scientist1', 'protein2026');
    expect(await AuthService.getBiometricUser(), 'scientist1');
  });
}
