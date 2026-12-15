/// Abstraction over Apple HealthKit / Google Health Connect.
///
/// Phase 1 ships [NoopHealthService] so the app builds and runs with no native
/// setup. To enable real sync:
///   1. Uncomment `health:` in pubspec.yaml and run `flutter pub get`.
///   2. Follow PLATFORM_SETUP.md (Info.plist + Health Connect manifest bits).
///   3. Implement this interface with the `health` package and use it instead
///      of NoopHealthService in main.dart (a ready-to-paste version is in
///      PLATFORM_SETUP.md).
abstract class HealthService {
  Future<bool> isAvailable();
  Future<bool> requestPermissions();

  /// Most recent body weight in kg, or null if unavailable/denied.
  Future<double?> latestWeightKg();

  /// Write a body-weight sample. No-op if unavailable/denied.
  Future<void> writeWeightKg(double kg, DateTime when);
}

/// Default implementation: does nothing, always "unavailable". Keeps the app
/// fully functional (local weight log) without any platform health wiring.
class NoopHealthService implements HealthService {
  const NoopHealthService();

  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> requestPermissions() async => false;

  @override
  Future<double?> latestWeightKg() async => null;

  @override
  Future<void> writeWeightKg(double kg, DateTime when) async {}
}
