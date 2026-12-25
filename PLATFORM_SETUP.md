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

---

## Re-enable camera barcode scanning (physical device)

The live camera scanner (`mobile_scanner` / Google ML Kit) is disabled by
default because ML Kit ships **no arm64 iOS-simulator slice** — with it included,
the app only builds `x86_64` and won't install on Apple-Silicon simulators
(Apple removed Rosetta for recent simulators). The current Barcode screen does
manual code entry + Open Food Facts lookup, which works everywhere.

To test the real scanner, build onto a **physical iPhone** (where arm64 device
slices exist and there's a real camera):

1. Re-enable the dependency in `pubspec.yaml`:
   ```yaml
   mobile_scanner: ^5.2.3
   ```
   then `flutter pub get`.
2. Make sure `NSCameraUsageDescription` is in `ios/Runner/Info.plist` (see top of
   this file) and the `CAMERA` permission is in the Android manifest.
3. Replace `lib/ui/search/barcode_scan_screen.dart` with the camera version
   below.
4. Plug in your iPhone, trust the Mac, then: `tool/run_phone.sh`
   (iOS builds read `env.json` by themselves; if a build says it has no photo
   server address, run `python3 tool/patch_ios_project.py` and rebuild)
   (free Apple-ID signing is fine; set your Team in Xcode → Runner → Signing).

<details>
<summary>Camera scanner implementation (lib/ui/search/barcode_scan_screen.dart)</summary>

```dart
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';

class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key});
  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final _controller =
      MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _handled = false;
  bool _looking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    final code =
        capture.barcodes.isNotEmpty ? capture.barcodes.first.rawValue : null;
    if (code == null || code.isEmpty) return;
    _handled = true;
    setState(() => _looking = true);
    try {
      final food = await context.read<FoodRepository>().lookupBarcode(code);
      if (!mounted) return;
      if (food == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('No product found for $code')));
        setState(() { _handled = false; _looking = false; });
        return;
      }
      Navigator.of(context).pop(food);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lookup failed. Try again.')));
      setState(() { _handled = false; _looking = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan barcode'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(controller: _controller, onDetect: _onDetect),
          if (_looking)
            Container(
              color: Colors.black54,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
```
</details>

