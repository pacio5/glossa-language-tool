import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/view/prompts_screen.dart';

/// Settings screen: endpoint URL, key (optional), model, language.
/// Saves locally and lets you test the connection against the endpoint.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _endpoint;
  late final TextEditingController _apiKey;
  late final TextEditingController _model;
  final _newLanguage = TextEditingController();
  String _correctionLanguage = '';
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsCubit>().state.settings;
    _endpoint = TextEditingController(text: s.endpointUrl);
    _apiKey = TextEditingController(text: s.apiKey);
    _model = TextEditingController(text: s.model);
    _correctionLanguage = s.correctionLanguage;
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _apiKey.dispose();
    _model.dispose();
    _newLanguage.dispose();
    super.dispose();
  }

  /// Builds the draft from the form, preserving non-form settings (themeMode,
  /// languages list).
  AppSettings _draft() => context.read<SettingsCubit>().state.settings.copyWith(
    endpointUrl: _endpoint.text,
    apiKey: _apiKey.text,
    model: _model.text,
    correctionLanguage: _correctionLanguage,
  );

  void _addLanguage() {
    final name = _newLanguage.text.trim();
    if (name.isEmpty) return;
    unawaited(context.read<SettingsCubit>().addLanguage(name));
    _newLanguage.clear();
  }

  void _openPrompts() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: context.read<SettingsCubit>(),
            child: const PromptsScreen(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: BlocConsumer<SettingsCubit, SettingsState>(
        listenWhen: (prev, curr) => prev.saving && !curr.saving,
        listener: (context, state) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text('Settings saved.')),
            );
        },
        builder: (context, state) {
          final testing = state.testStatus == TestStatus.testing;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  TextField(
                    controller: _endpoint,
                    decoration: const InputDecoration(
                      labelText: 'Endpoint URL',
                      hintText: 'http://localhost:11434/v1',
                      helperText:
                          'OpenAI-compatible endpoint. /v1 or /chat/completions '
                          'are optional, they are added automatically.',
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _apiKey,
                    obscureText: _obscureKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText: 'API key (optional)',
                      helperText:
                          'Leave empty for local endpoints without auth.',
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureKey ? Icons.visibility : Icons.visibility_off,
                        ),
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _model,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Model name',
                      hintText: 'llama-3.1-70b',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Builder(
                    builder: (context) {
                      final available = ['', ...state.settings.languages];
                      final value = available.contains(_correctionLanguage)
                          ? _correctionLanguage
                          : '';
                      return DropdownButtonFormField<String>(
                        initialValue: value,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Correction language',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final l in available)
                            DropdownMenuItem(
                              value: l,
                              child: Text(l.isEmpty ? 'Automatic' : l),
                            ),
                        ],
                        onChanged: (l) =>
                            setState(() => _correctionLanguage = l ?? ''),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  _LanguagesManager(
                    languages: state.settings.languages,
                    controller: _newLanguage,
                    onAdd: _addLanguage,
                    onRemove: (lang) {
                      if (_correctionLanguage == lang) {
                        setState(() => _correctionLanguage = '');
                      }
                      unawaited(
                        context.read<SettingsCubit>().removeLanguage(lang),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.tune),
                    title: const Text('Prompts'),
                    subtitle: const Text(
                      'Customize the instructions sent to the model',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openPrompts,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: state.saving
                            ? null
                            : () =>
                                  context.read<SettingsCubit>().save(_draft()),
                        icon: const Icon(Icons.save_outlined),
                        label: const Text('Save'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: testing
                            ? null
                            : () => context
                                  .read<SettingsCubit>()
                                  .testConnection(_draft()),
                        icon: testing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.wifi_tethering),
                        label: Text(
                          testing ? 'Testing…' : 'Test connection',
                        ),
                      ),
                    ],
                  ),
                  if (state.testResult != null) ...[
                    const SizedBox(height: 20),
                    _ResultBanner(result: state.testResult!, theme: theme),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LanguagesManager extends StatelessWidget {
  const _LanguagesManager({
    required this.languages,
    required this.controller,
    required this.onAdd,
    required this.onRemove,
  });

  final List<String> languages;
  final TextEditingController controller;
  final VoidCallback onAdd;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Languages',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Add any language you want, used by corrections and the translator.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        if (languages.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final lang in languages)
                InputChip(
                  label: Text(lang),
                  onDeleted: () => onRemove(lang),
                ),
            ],
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Add a language',
                  hintText: 'e.g. Français, 日本語, Klingon',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => onAdd(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: onAdd, child: const Text('Add')),
          ],
        ),
      ],
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result, required this.theme});

  final ConnectionResult result;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final color = result.ok ? Colors.green : theme.colorScheme.error;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            result.ok ? Icons.check_circle_outline : Icons.error_outline,
            color: color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  result.message,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (result.detail != null) ...[
                  const SizedBox(height: 4),
                  Text(result.detail!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
