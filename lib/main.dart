import 'package:flutter/material.dart';
import 'package:glossa/app.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    GlossaApp(
      settingsRepository: SettingsRepository(),
      llmClient: LlmClient(),
    ),
  );
}
