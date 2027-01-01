import 'package:flutter/material.dart';

import 'app.dart';
import 'services/ai_recognizer.dart';
import 'services/health_service.dart';
import 'state/profiles_provider.dart';

Future<void> main() async {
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
      profiles: await ProfilesProvider.load(),
      aiRecognizer: recognizer,
      // Phase 1: no-op. Swap for a real `health`-backed service to enable
      // HealthKit / Health Connect sync (see PLATFORM_SETUP.md).
      healthService: const NoopHealthService(),
    ),
  );
}
