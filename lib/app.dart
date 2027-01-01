import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/adaptive_repository.dart';
import 'data/app_database.dart';
import 'data/calibration_repository.dart';
import 'data/diary_repository.dart';
import 'data/food_repository.dart';
import 'data/goals_repository.dart';
import 'data/meal_repository.dart';
import 'data/recipe_repository.dart';
import 'data/weight_repository.dart';
import 'services/ai_recognizer.dart';
import 'services/health_service.dart';
import 'state/calibration_provider.dart';
import 'state/diary_provider.dart';
import 'state/goals_provider.dart';
import 'state/meal_provider.dart';
import 'state/profiles_provider.dart';
import 'state/settings_provider.dart';
import 'state/weight_provider.dart';
import 'theme.dart';
import 'ui/home_screen.dart';

class MacroApp extends StatelessWidget {
  const MacroApp({
    super.key,
    required this.profiles,
    required this.aiRecognizer,
    required this.healthService,
  });

  final ProfilesProvider profiles;
  final AiFoodRecognizer aiRecognizer;
  final HealthService healthService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ProfilesProvider>.value(value: profiles),
        Provider<AiFoodRecognizer>.value(value: aiRecognizer),
        Provider<HealthService>.value(value: healthService),
      ],
      child: Selector<ProfilesProvider, int>(
        selector: (_, p) => p.active.id,
        // A new key per profile rebuilds everything below from that profile's
        // own database, so no state is left over from the previous person.
        builder: (_, id, __) => _ProfileApp(key: ValueKey(id), profileId: id),
      ),
    );
  }
}

/// The whole app, for one profile.
class _ProfileApp extends StatelessWidget {
  const _ProfileApp({super.key, required this.profileId});

  final int profileId;

  @override
  Widget build(BuildContext context) {
    final db = AppDatabase.forProfile(profileId);
    return MultiProvider(
      providers: [
        Provider(create: (_) => FoodRepository(db: db)),
        Provider(create: (_) => RecipeRepository(db: db)),
        ChangeNotifierProvider(
            create: (c) => DiaryProvider(DiaryRepository(db: db),
                day: c.read<ProfilesProvider>().day)),
        ChangeNotifierProvider(
          create: (_) => GoalsProvider(
            GoalsRepository(db: db),
            AdaptiveRepository(db: db),
            DiaryRepository(db: db),
            WeightRepository(db: db),
          ),
        ),
        ChangeNotifierProvider(
            create: (_) => WeightProvider(WeightRepository(db: db))),
        ChangeNotifierProvider(
            create: (_) => MealProvider(MealRepository(db: db))),
        ChangeNotifierProvider(
            create: (_) => SettingsProvider(profileId: profileId)),
        ChangeNotifierProvider(
            create: (_) => CalibrationProvider(CalibrationRepository(db: db))),
      ],
      child: MaterialApp(
        title: 'Macro Tracker',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        home: const HomeScreen(),
      ),
    );
  }
}
