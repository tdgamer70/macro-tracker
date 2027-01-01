import 'package:flutter/foundation.dart';

/// Switching profiles throws away the old profile's providers. One that is
/// still loading or saving then finishes quietly instead of notifying nobody.
abstract class SafeNotifier extends ChangeNotifier {
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }
}
