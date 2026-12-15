# Platform setup

Run `bash tool/finish_scaffold.sh` first so `android/` and `ios/` exist, then
apply the bits below.

## Camera permission (required for barcode scanning)

### iOS — `ios/Runner/Info.plist`
Add inside the top-level `<dict>`:
```xml
<key>NSCameraUsageDescription</key>
<string>Scan product barcodes to log foods.</string>
```

### Android
`mobile_scanner` merges the `CAMERA` permission for you and requests it at
runtime, so no change is usually needed. If a device refuses the camera, add to
`android/app/src/main/AndroidManifest.xml` above `<application>`:
```xml
<uses-permission android:name="android.permission.CAMERA" />
```
Minimum SDK is 21, which is Flutter's default — no change needed.

---

## (Optional) Enable HealthKit / Health Connect sync

Phase 1 ships `NoopHealthService` so the app builds with zero native health
config. To turn on real sync:

### 1. Add the dependency
Uncomment in `pubspec.yaml`:
```yaml
  health: ^10.2.0
```
then `flutter pub get`.

### 2. iOS
- In Xcode: Runner target → Signing & Capabilities → **+ Capability → HealthKit**.
- `ios/Runner/Info.plist`:
```xml
<key>NSHealthShareUsageDescription</key>
<string>Read your weight to keep your log in sync.</string>
<key>NSHealthUpdateUsageDescription</key>
<string>Save your weigh-ins to Apple Health.</string>
```

### 3. Android (Health Connect)
- Set `minSdkVersion 26` in `android/app/build.gradle`.
- Add the Health Connect permissions/queries block per the `health` package
  README (it lists the exact `<uses-permission>` and `<queries>` entries).

### 4. Swap in a real implementation
Create `lib/services/health_service_real.dart` (adjust to the API of the exact
`health` version you installed — method names shift between versions):
```dart
import 'package:health/health.dart';
import 'health_service.dart';

class HealthServiceReal implements HealthService {
  final Health _health = Health();
  final _types = const [HealthDataType.WEIGHT];

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<bool> requestPermissions() => _health.requestAuthorization(
        _types,
        permissions: const [HealthDataAccess.READ_WRITE],
      );

  @override
  Future<double?> latestWeightKg() async {
    final now = DateTime.now();
    final data = await _health.getHealthDataFromTypes(
      startTime: now.subtract(const Duration(days: 365)),
      endTime: now,
      types: _types,
    );
    if (data.isEmpty) return null;
    data.sort((a, b) => b.dateFrom.compareTo(a.dateFrom));
    final v = data.first.value;
    if (v is NumericHealthValue) return v.numericValue.toDouble();
    return null;
  }

  @override
  Future<void> writeWeightKg(double kg, DateTime when) async {
    await _health.writeHealthData(
      value: kg,
      type: HealthDataType.WEIGHT,
      startTime: when,
      endTime: when,
    );
  }
}
```
Then in `lib/main.dart` replace `const NoopHealthService()` with
`HealthServiceReal()` and call `requestPermissions()` once (e.g. from the Weight
screen's sync button).
