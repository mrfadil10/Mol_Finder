import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:swifty_protein/core/services/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('Password validation rules', () {
    expect(AuthService.validatePassword('123'), isNotNull);
    expect(AuthService.validatePassword('abcdef'), isNotNull); // no numbers
    expect(AuthService.validatePassword('123456'), isNotNull); // no letters
    expect(AuthService.validatePassword('pass123'), isNull);   // valid
  });

  test('Username validation rules', () {
    expect(AuthService.validateUsername('a'), isNotNull);
    expect(AuthService.validateUsername('user!@#'), isNotNull);
    expect(AuthService.validateUsername('valid_user_1'), isNull);
  });

  test('User registration and login with secure hashing', () async {
    final reg = await AuthService.register('scientist1', 'protein2026');
    expect(reg.success, true);

    // Duplicate user should fail
    final dup = await AuthService.register('scientist1', 'anotherpass1');
    expect(dup.success, false);

    // Wrong password should fail
    final wrongPass = await AuthService.loginWithPassword('scientist1', 'wrongpass1');
    expect(wrongPass.success, false);

    // Correct password should succeed
    final success = await AuthService.loginWithPassword('scientist1', 'protein2026');
    expect(success.success, true);
  });
}
