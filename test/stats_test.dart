import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/util/stats.dart';

void main() {
  group('median', () {
    test('empty -> null', () => expect(median([]), isNull));
    test('single', () => expect(median([5]), 5));
    test('odd length', () => expect(median([3, 1, 2]), 2));
    test('even length averages middle two', () => expect(median([1, 2, 3, 4]), 2.5));
    test('robust to an outlier portion', () {
      // typical ~100 g with one 250 g mistake shouldn't swing the estimate
      expect(median([100, 100, 100, 250]), 100);
    });
  });

  group('calibrationFactorFromRatios', () {
    test('too few samples -> null (no correction yet)', () {
      expect(calibrationFactorFromRatios([1.2, 1.1, 1.3]), isNull);
    });

    test('learns a consistent upward bias', () {
      // User logs ~15% more than the AI estimated, repeatedly.
      final f = calibrationFactorFromRatios(
          [1.1, 1.2, 1.15, 1.1, 1.2, 1.15, 1.1]);
      expect(f, closeTo(1.15, 0.0001));
    });

    test('clamps an extreme median', () {
      final f =
          calibrationFactorFromRatios([3, 3, 3, 3, 3, 3], hi: 1.6);
      expect(f, 1.6);
    });

    test('ignores non-finite and non-positive ratios', () {
      final f = calibrationFactorFromRatios(
          [1.0, 1.0, 1.0, 0, -1, double.infinity]);
      // only three valid (the three 1.0s) -> below minSamples
      expect(f, isNull);
    });
  });
}
