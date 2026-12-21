import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/adaptive_repository.dart';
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
import 'state/settings_provider.dart';
import 'state/weight_provider.dart';
import 'theme.dart';
import 'ui/home_screen.dart';

class MacroApp extends StatelessWidget {
  const MacroApp({
    super.key,
    required this.foodRepository,
    required this.diaryRepository,
    required this.goalsRepository,
    required this.weightRepository,
    required this.adaptiveRepository,
    required this.mealRepository,
    required this.recipeRepository,
    required this.aiRecognizer,
    required this.calibrationRepository,
    required this.healthService,
  });

  final FoodRepository foodRepository;
  final DiaryRepository diaryRepository;
  final GoalsRepository goalsRepository;
  final WeightRepository weightRepository;
  final AdaptiveRepository adaptiveRepository;
  final MealRepository mealRepository;
  final RecipeRepository recipeRepository;
  final AiFoodRecognizer aiRecognizer;
  final CalibrationRepository calibrationRepository;
  final HealthService healthService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<FoodRepository>.value(value: foodRepository),
        Provider<RecipeRepository>.value(value: recipeRepository),
        Provider<AiFoodRecognizer>.value(value: aiRecognizer),
        Provider<HealthService>.value(value: healthService),
        ChangeNotifierProvider(create: (_) => DiaryProvider(diaryRepository)),
        ChangeNotifierProvider(
          create: (_) => GoalsProvider(
            goalsRepository,
            adaptiveRepository,
            diaryRepository,
            weightRepository,
          ),
        ),
        ChangeNotifierProvider(create: (_) => WeightProvider(weightRepository)),
        ChangeNotifierProvider(create: (_) => MealProvider(mealRepository)),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
        ChangeNotifierProvider(
            create: (_) => CalibrationProvider(calibrationRepository)),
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
