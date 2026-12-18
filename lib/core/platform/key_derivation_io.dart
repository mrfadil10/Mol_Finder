import 'dart:isolate';

import '../services/pbkdf2.dart';

Future<List<int>> deriveKeyPbkdf2Sha256(
  List<int> password,
  List<int> salt,
  int iterations,
  int keyLength,
) {
  return Isolate.run(() => pbkdf2Sha256(password, salt, iterations, keyLength));
}
