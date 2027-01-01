import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:macro_tracker/app.dart';
import 'package:macro_tracker/data/app_database.dart';
import 'package:macro_tracker/data/diary_repository.dart';
import 'package:macro_tracker/data/food_repository.dart';
import 'package:macro_tracker/data/goals_repository.dart';
import 'package:macro_tracker/data/weight_repository.dart';
import 'package:macro_tracker/models/diary.dart';
import 'package:macro_tracker/models/food.dart';
import 'package:macro_tracker/models/goals.dart';
import 'package:macro_tracker/models/units.dart';
import 'package:macro_tracker/models/weight_entry.dart';
import 'package:macro_tracker/services/ai_recognizer.dart';
import 'package:macro_tracker/services/health_service.dart';
import 'package:macro_tracker/state/profiles_provider.dart';
import 'package:macro_tracker/state/settings_provider.dart';
import 'package:macro_tracker/util/dates.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _per100 = Nutrients(kcal: 200, protein: 10, carbs: 20, fat: 5);

FoodEntry _entry(String name, String date) => FoodEntry(
    date: date,
    meal: MealType.breakfast,
    name: name,
    grams: 100,
    per100g: _per100);

/// The default test font draws every letter as a wide block, which overflows
/// layouts that fit on a phone.
Future<void> _loadRealFonts() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  for (final (family, files) in [
    ('Roboto', ['Roboto-Regular', 'Roboto-Medium', 'Roboto-Bold']),
    ('MaterialIcons', ['MaterialIcons-Regular']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      final file = [File('$fonts/$f.ttf'), File('$fonts/$f.otf')]
          .firstWhere((f) => f.existsSync());
      loader.addFont(
          file.readAsBytes().then((b) => ByteData.sublistView(b)));
    }
    await loader.load();
  }
}

void main() {
  late Directory dir;
  final today = dayKey(DateTime.now());

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadRealFonts();
    dir = await Directory.systemTemp.createTemp('profiles_test');
    databaseFactory = databaseFactoryFfiNoIsolate;
    await databaseFactory.setDatabasesPath(dir.path);
  });
  tearDownAll(() => dir.delete(recursive: true));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the first profile opens the log from before profiles existed', () async {
    await DiaryRepository(db: AppDatabase.forProfile(1))
        .add(_entry('Old entry', '2026-12-20'));
    expect(File('${dir.path}/macro_tracker.db').existsSync(), isTrue);
  });

  test('logs, goals, weight and favorites never cross profiles', () async {
    final a = AppDatabase.forProfile(11), b = AppDatabase.forProfile(12);
    final food = Food(
        source: 'usda', sourceId: '1', name: 'Oats', per100g: _per100);
    await DiaryRepository(db: a).add(_entry('A breakfast', today));
    await DiaryRepository(db: b).add(_entry('B breakfast', today));
    await GoalsRepository(db: a).save(
        const Goals(kcal: 3000, protein: 200, carbs: 300, fat: 90));
    await WeightRepository(db: a).upsert(WeightEntry(date: today, kg: 90));
    await WeightRepository(db: b).upsert(WeightEntry(date: today, kg: 60));
    await FoodRepository(db: a).setFavorite(food, true);

    Future<List<String>> names(AppDatabase db) async => [
          for (final e in await DiaryRepository(db: db).entriesForDate(today))
            e.name
        ];
    expect(await names(a), ['A breakfast']);
    expect(await names(b), ['B breakfast']);
    expect((await GoalsRepository(db: a).load()).kcal, 3000);
    expect((await GoalsRepository(db: b).load()).kcal, Goals.defaults.kcal);
    expect((await WeightRepository(db: a).all()).single.kg, 90);
    expect((await WeightRepository(db: b).all()).single.kg, 60);
    expect(await FoodRepository(db: b).favorites(), isEmpty);
  });

  test('profiles and the active one survive a restart', () async {
    var p = await ProfilesProvider.load();
    expect(p.active.name, 'Me');
    await p.add(' Sam ');
    await p.rename(p.profiles.first, 'Alex');
    p = await ProfilesProvider.load();
    expect(p.profiles.map((e) => e.name), ['Alex', 'Sam']);
    expect(p.active.name, 'Sam');
    expect(p.nameProblem('alex'), isNotNull);
    expect(p.nameProblem('  '), isNotNull);
    expect(p.nameProblem('Sam', renaming: p.active), isNull);
  });

  test('a new profile starts with the phone\'s weight unit, then has its own',
      () async {
    SharedPreferences.setMockInitialValues({'weight_unit': WeightUnit.lb.label});
    final two = SettingsProvider(profileId: 2);
    await pumpEventQueue();
    expect(two.weightUnit, WeightUnit.lb);
    await two.setWeightUnit(WeightUnit.kg);
    final one = SettingsProvider(profileId: 1);
    await pumpEventQueue();
    expect(one.weightUnit, WeightUnit.lb);
  });

  for (final scale in [1.0, 1.5]) {
    testWidgets('add a profile with "+", then switch back (text x$scale)',
        (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      Future<void> settle() async {
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 15)));
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      final yesterday =
          dayKey(DateTime.now().subtract(const Duration(days: 1)));
      await tester.runAsync(() async {
        final diary = DiaryRepository(db: AppDatabase.forProfile(1));
        for (final e in await diary.entriesForDate(yesterday)) {
          await diary.delete(e.id!);
        }
        await diary.add(_entry('My porridge', yesterday));
      });
      final profiles = (await tester.runAsync(ProfilesProvider.load))!;
      await tester.pumpWidget(MacroApp(
          profiles: profiles,
          aiRecognizer: MockAiRecognizer(),
          healthService: const NoopHealthService()));
      await settle();
      await tester.tap(find.byIcon(Icons.chevron_left));
      await settle();
      expect(find.text('My porridge'), findsOneWidget);
      expect(find.text('Me'), findsOneWidget);

      await tester.tap(find.byTooltip('Add a profile').first);
      await settle();
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await settle();
      expect(find.text('Enter a name'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Sam');
      await tester.tap(find.widgetWithText(FilledButton, 'Add'));
      await settle();
      expect(find.text('Sam'), findsOneWidget);
      expect(find.text('My porridge'), findsNothing);
      expect(find.text('Yesterday'), findsOneWidget, reason: 'same day');

      await tester.tap(find.text('Sam'));
      await settle();
      await tester.tap(find.text('Me'));
      await settle();
      expect(find.text('My porridge'), findsOneWidget);
      expect(profiles.active.name, 'Me');
      expect(tester.takeException(), isNull);
    });
  }
}
