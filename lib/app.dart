import 'dart:async';

import 'dart:ui' show AppExitResponse;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/custom_model_store.dart';
import 'package:glossa/core/llm/llm_provider.dart';
import 'package:glossa/core/llm/model_manager.dart';
import 'package:glossa/core/ui/app_theme.dart';
import 'package:glossa/features/editor/cubit/editor_cubit.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/view/editor_screen.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';

/// Root of the app. Injects repository and client (DI) and provides the
/// SettingsCubit to the tree. Loads the settings on startup.
class GlossaApp extends StatefulWidget {
  const GlossaApp({
    required this.settingsRepository,
    required this.llmClient,
    required this.modelManager,
    required this.customModelStore,
    super.key,
  });

  final SettingsRepository settingsRepository;
  final LlmProvider llmClient;
  final ModelManager modelManager;
  final CustomModelStore customModelStore;

  @override
  State<GlossaApp> createState() => _GlossaAppState();
}

class _GlossaAppState extends State<GlossaApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Shut the native LLM engine down *before* the process exits. Without this,
    // closing the app while an in-app (Metal) model is loaded crashes in
    // ggml's at-exit static destructor (Abort trap: 6).
    _lifecycle = AppLifecycleListener(onExitRequested: _onExitRequested);
  }

  Future<AppExitResponse> _onExitRequested() async {
    // Bounded: never let a stuck native teardown block the app from closing.
    await widget.llmClient.shutdown().timeout(
      const Duration(seconds: 5),
      onTimeout: () {},
    );
    return AppExitResponse.exit;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: widget.settingsRepository),
        RepositoryProvider.value(value: widget.llmClient),
        RepositoryProvider.value(value: widget.modelManager),
        RepositoryProvider.value(value: widget.customModelStore),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) {
              final cubit = SettingsCubit(
                repository: widget.settingsRepository,
                client: widget.llmClient,
              );
              unawaited(cubit.load());
              return cubit;
            },
          ),
          BlocProvider(
            create: (_) => EditorCubit(
              analysisService: AnalysisService(client: widget.llmClient),
            ),
          ),
        ],
        child: BlocSelector<SettingsCubit, SettingsState, ThemeMode>(
          selector: (state) => state.settings.themeMode,
          builder: (context, themeMode) {
            return MaterialApp(
              title: 'Glossa',
              debugShowCheckedModeBanner: false,
              theme: AppTheme.light(),
              darkTheme: AppTheme.dark(),
              themeMode: themeMode,
              home: const EditorScreen(),
            );
          },
        ),
      ),
    );
  }
}
