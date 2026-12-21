import 'package:flutter/material.dart';

import 'app.dart';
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

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // AI logging talks to a configurable proxy that holds the model key
  // server-side. With no endpoint set the app uses the offline mock recognizer.
  const endpoint = String.fromEnvironment('AI_ENDPOINT', defaultValue: '');
  const token = String.fromEnvironment('AI_TOKEN', defaultValue: '');
  final AiFoodRecognizer recognizer = endpoint.isEmpty
      ? MockAiRecognizer()
      : HttpAiRecognizer(
          endpoint: endpoint, authToken: token.isEmpty ? null : token);

  runApp(
    MacroApp(
      foodRepository: FoodRepository(),
      diaryRepository: DiaryRepository(),
      goalsRepository: GoalsRepository(),
      weightRepository: WeightRepository(),
      adaptiveRepository: AdaptiveRepository(),
      mealRepository: MealRepository(),
      recipeRepository: RecipeRepository(),
      aiRecognizer: recognizer,
      calibrationRepository: CalibrationRepository(),
      // Phase 1: no-op. Swap for a real `health`-backed service to enable
      // HealthKit / Health Connect sync (see PLATFORM_SETUP.md).
      healthService: const NoopHealthService(),
    ),
  );
}
