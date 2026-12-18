import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Uses `crypto.subtle`, which is native code and asynchronous. Pure-Dart
/// PBKDF2 compiled to JavaScript would freeze the page for seconds, and web
/// builds have no isolates to move it to.
Future<List<int>> deriveKeyPbkdf2Sha256(
  List<int> password,
  List<int> salt,
  int iterations,
  int keyLength,
) async {
  final subtle = web.window.crypto.subtle;
  final key = await subtle
      .importKey(
        'raw',
        Uint8List.fromList(password).toJS,
        'PBKDF2'.toJS,
        false,
        ['deriveBits'.toJS].toJS,
      )
      .toDart;
  final bits = await subtle
      .deriveBits(
        _Pbkdf2Params(
          name: 'PBKDF2',
          hash: 'SHA-256'.toJS,
          salt: Uint8List.fromList(salt).toJS,
          iterations: iterations,
        ),
        key,
        keyLength * 8,
      )
      .toDart;
  return bits.toDart.asUint8List();
}

/// WebCrypto's `Pbkdf2Params` dictionary (not bound by package:web).
extension type _Pbkdf2Params._(JSObject _) implements JSObject {
  external factory _Pbkdf2Params({
    String name,
    JSAny hash,
    JSUint8Array salt,
    int iterations,
  });
}
