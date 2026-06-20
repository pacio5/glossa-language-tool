import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/llm_client.dart';
import 'package:glossa/core/ui/app_theme.dart';
import 'package:glossa/features/editor/cubit/editor_cubit.dart';
import 'package:glossa/features/editor/domain/analysis_service.dart';
import 'package:glossa/features/editor/view/editor_screen.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/data/settings_repository.dart';

/// Root of the app. Injects repository and client (DI) and provides the
/// SettingsCubit to the tree. Loads the settings on startup.
class GlossaApp extends StatelessWidget {
  const GlossaApp({
    required this.settingsRepository,
    required this.llmClient,
    super.key,
  });

  final SettingsRepository settingsRepository;
  final LlmClient llmClient;

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: settingsRepository),
        RepositoryProvider.value(value: llmClient),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) {
              final cubit = SettingsCubit(
                repository: settingsRepository,
                client: llmClient,
              );
              unawaited(cubit.load());
              return cubit;
            },
          ),
          BlocProvider(
            create: (_) => EditorCubit(
              analysisService: AnalysisService(client: llmClient),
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
