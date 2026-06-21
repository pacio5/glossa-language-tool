import 'package:flutter/material.dart';
import 'package:glossa/app.dart';
import 'package:glossa/core/llm/custom_model_store.dart';
import 'package:glossa/core/llm/embedded_llama_provider.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:glossa/core/llm/routing_llm_provider.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Load user-added models into the runtime catalog before the UI builds.
  final customModelStore = CustomModelStore();
  setCustomModels(await customModelStore.load());
  final modelManager = createModelManager();
  runApp(
    GlossaApp(
      settingsRepository: SettingsRepository(),
      modelManager: modelManager,
      customModelStore: customModelStore,
      // Remote is the default backend; the embedded backend runs an in-app
      // model and is selected per the saved LlmMode.
      llmClient: RoutingLlmProvider(
        remote: LlmClient(),
        embedded: EmbeddedLlamaProvider(models: modelManager),
      ),
    ),
  );
}
