import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/models/diary.dart';
import 'package:macro_tracker/models/draft_item.dart';
import 'package:macro_tracker/models/food.dart';
import 'package:macro_tracker/services/ai_recognizer.dart';
import 'package:macro_tracker/ui/ai/ai_log.dart';

void main() {
  group('MockAiRecognizer.parse (natural language)', () {
    test('counts and multiple items', () {
      final items = MockAiRecognizer.parse('2 eggs and toast');
      expect(items.length, 2);
      expect(items[0].name, 'Egg');
      expect(items[0].grams, 100); // 2 × 50 g
      expect(items[1].name, 'Bread');
      expect(items[1].grams, 30);
    });

    test('explicit grams', () {
      final items = MockAiRecognizer.parse('150g rice');
      expect(items.single.name, 'Rice (cooked)');
      expect(items.single.grams, 150);
    });

    test('word quantity', () {
      final items = MockAiRecognizer.parse('a banana');
      expect(items.single.name, 'Banana');
      expect(items.single.grams, 118);
    });

    test('unknown text -> empty', () {
      expect(MockAiRecognizer.parse('qwerty zzz'), isEmpty);
    });
  });

  group('DraftItem', () {
    test('totals scale with grams', () {
      final d = DraftItem(
          name: 'x',
          grams: 50,
          per100g: const Nutrients(kcal: 200, protein: 10, carbs: 20, fat: 5));
      expect(d.totals.kcal, 100);
    });

    test('toEntry carries a grams serving label', () {
      final d = DraftItem(
          name: 'Burger',
          grams: 220,
          per100g: const Nutrients(kcal: 250, protein: 12, carbs: 20, fat: 14));
      final e = d.toEntry(date: '2026-12-20', meal: MealType.lunch);
      expect(e.name, 'Burger');
      expect(e.grams, 220);
      expect(e.servingLabel, '220 g');
    });

    test('aiGrams defaults to grams and freezes for calibration', () {
      final d = DraftItem(
          name: 'x',
          grams: 100,
          per100g: const Nutrients(kcal: 200, protein: 0, carbs: 0, fat: 0));
      expect(d.aiGrams, 100);
      expect(d.fromAi, isTrue);
      d.grams = 130; // user edits the portion
      expect(d.aiGrams, 100); // raw estimate unchanged
      expect(d.aiTotals.kcal, 200); // 100 g × 200/100
      expect(d.totals.kcal, 260); // 130 g × 200/100
    });
  });

  group('MockAiRecognizer.fromImage reacts to context', () {
    final mock = MockAiRecognizer();
    final bytes = Uint8List(0);

    test('mentions of fat add a hidden-fats item', () async {
      final plain = await mock.fromImage(bytes);
      final fried = await mock.fromImage(bytes, context: 'chicken fried in butter');
      expect(fried.length, plain.length + 1);
      expect(fried.last.name, contains('Hidden fats'));
    });

    test('size words scale the portions', () async {
      final large = await mock.fromImage(bytes, context: 'large portion');
      final plain = await mock.fromImage(bytes);
      expect(large.first.grams, greaterThan(plain.first.grams));
    });
  });

  group('defaultMealForNow', () {
    test('maps hour to slot', () {
      expect(defaultMealForNow(DateTime(2026, 1, 1, 8)), MealType.breakfast);
      expect(defaultMealForNow(DateTime(2026, 1, 1, 13)), MealType.lunch);
      expect(defaultMealForNow(DateTime(2026, 1, 1, 19)), MealType.dinner);
      expect(defaultMealForNow(DateTime(2026, 1, 1, 23)), MealType.snack);
    });
  });
}
