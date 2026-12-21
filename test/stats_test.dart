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
}
