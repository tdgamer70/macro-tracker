import 'package:flutter/material.dart';

import 'app.dart';
import 'data/adaptive_repository.dart';
import 'data/diary_repository.dart';
import 'data/food_repository.dart';
import 'data/goals_repository.dart';
import 'data/meal_repository.dart';
import 'data/recipe_repository.dart';
import 'data/weight_repository.dart';
import 'services/health_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MacroApp(
      foodRepository: FoodRepository(),
      diaryRepository: DiaryRepository(),
      goalsRepository: GoalsRepository(),
      weightRepository: WeightRepository(),
      adaptiveRepository: AdaptiveRepository(),
      mealRepository: MealRepository(),
      recipeRepository: RecipeRepository(),
      // Phase 1: no-op. Swap for a real `health`-backed service to enable
      // HealthKit / Health Connect sync (see PLATFORM_SETUP.md).
      healthService: const NoopHealthService(),
    ),
  );
}
