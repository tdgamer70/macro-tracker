/// Portion scale — the fix for "a 2D photo has no scale", which is the single
/// biggest source of portion (and therefore calorie) error in photo logging.
///
/// Two tiers:
///  - [ReferenceObject]: works on any phone today. The user names a common
///    object in frame whose real size is known, and we hand the model that
///    anchor so it can calibrate portion size instead of guessing blind.
///  - [LidarScale]: the gold-standard version — ARKit/LiDAR depth → food volume
///    → mass. It needs a native iOS depth-capture plugin (see the note on the
///    class); until that's wired it reports unavailable and the pipeline falls
///    back to the reference-object anchor, so nothing breaks.
library;

/// A known-size object the user can point to for scale.
enum ReferenceObject {
  none('No reference', null),
  dinnerPlate('Dinner plate',
      'A standard ~27 cm dinner plate is in frame; use it to calibrate portion size.'),
  sidePlate('Side plate',
      'A standard ~20 cm side plate is in frame; use it to calibrate portion size.'),
  hand('My hand',
      'An adult hand is in frame (palm ~10 cm); use it to calibrate portion size.'),
  fork('Fork/spoon',
      'A standard dinner fork (~20 cm) is in frame; use it to calibrate portion size.'),
  creditCard('Bank card',
      'A bank card (85.6 × 54 mm) is in frame; use it to calibrate portion size.'),
  can('Drink can',
      'A 330 ml drink can (~12 cm tall) is in frame; use it to calibrate portion size.');

  const ReferenceObject(this.label, this.hint);

  final String label;

  /// Natural-language scale anchor passed to the recognizer, or null for [none].
  final String? hint;
}

/// LiDAR/ARKit depth → volume → mass. **Not yet wired.**
///
/// Completing it needs native iOS work the Dart layer can't do alone:
///  1. A platform channel / plugin that opens an ARKit session on LiDAR devices,
///     captures the depth map aligned to the photo, and segments the food region.
///  2. Integrate depth above the detected plate/table plane → food volume (ml).
///  3. Multiply volume × a food-specific density to get mass, or just pass the
///     measured volume to the model as a hard scale anchor.
///
/// Until then [isAvailable] is false and [volumeHint] returns null, so callers
/// transparently fall back to [ReferenceObject].
class LidarScale {
  const LidarScale();

  /// True only on LiDAR-capable devices *with* the native capture plugin wired.
  Future<bool> isAvailable() async => false;

  /// A scale anchor derived from a measured food volume (ml), or null when no
  /// depth measurement is available.
  Future<String?> volumeHint() async {
    if (!await isAvailable()) return null;
    // TODO(lidar): return e.g. "Measured food volume ≈ 340 ml (LiDAR depth)."
    return null;
  }
}
