import 'package:flutter/foundation.dart';

import '../core/navigation/deep_link.dart';

/// The link the app was opened with, kept until the user has signed in
/// and it has been shown once (so locking and unlocking does not reopen
/// it).
class DeepLinkProvider extends ChangeNotifier {
  DeepLink? _pending;

  DeepLinkProvider([this._pending]);

  DeepLink? get pending => _pending;

  /// Returns the pending link and forgets it. Called while the app's
  /// navigator is being built, so it does not notify: the only listener,
  /// the login screen's guest button, is gone by then.
  DeepLink? take() {
    final link = _pending;
    _pending = null;
    return link;
  }
}
