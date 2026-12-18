// PBKDF2-HMAC-SHA256 that never blocks the UI: a background isolate on
// native platforms, the browser's native WebCrypto on the web.
export 'key_derivation_io.dart'
    if (dart.library.js_interop) 'key_derivation_web.dart';
