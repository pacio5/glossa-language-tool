import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/custom_model_store.dart';
import 'package:glossa/core/llm/huggingface_resolver.dart';
import 'package:glossa/core/llm/llm_models.dart';
import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/llm/model_manager.dart';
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

  /// Builds the draft for the remote endpoint form. The backend mode and the
  /// in-app model selection are live controls (persisted immediately via the
  /// cubit), not part of this form, so they are preserved here.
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
                  Text(
                    'AI backend',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Where the AI runs. Only one is active at a time — '
                    'switching here applies immediately.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SegmentedButton<LlmMode>(
                    segments: const [
                      ButtonSegment(
                        value: LlmMode.remote,
                        label: Text('Remote'),
                        icon: Icon(Icons.cloud_outlined),
                      ),
                      ButtonSegment(
                        value: LlmMode.embedded,
                        label: Text('In-app'),
                        icon: Icon(Icons.computer_outlined),
                      ),
                    ],
                    selected: {state.settings.llmMode},
                    onSelectionChanged: (s) => unawaited(
                      context.read<SettingsCubit>().setLlmMode(s.first),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (state.settings.llmMode == LlmMode.remote) ...[
                    TextField(
                      controller: _endpoint,
                      decoration: const InputDecoration(
                        labelText: 'Endpoint URL',
                        hintText: 'http://localhost:11434/v1',
                        helperText:
                            'OpenAI-compatible endpoint. /v1 or '
                            '/chat/completions are optional, they are added '
                            'automatically.',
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
                            _obscureKey
                                ? Icons.visibility
                                : Icons.visibility_off,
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
                  ] else ...[
                    _ModelsManager(
                      selectedId: state.settings.localModelId,
                      onSelect: (id) => unawaited(
                        context.read<SettingsCubit>().selectLocalModel(id),
                      ),
                      onUnselect: () => unawaited(
                        context.read<SettingsCubit>().clearLocalModel(),
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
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

/// In-app model section: lists catalog models with their local status and lets
/// the user download, select and delete them. Reads the [ModelManager] from the
/// widget tree.
class _ModelsManager extends StatefulWidget {
  const _ModelsManager({
    required this.selectedId,
    required this.onSelect,
    required this.onUnselect,
  });

  final String selectedId;
  final ValueChanged<String> onSelect;
  final VoidCallback onUnselect;

  @override
  State<_ModelsManager> createState() => _ModelsManagerState();
}

class _ModelsManagerState extends State<_ModelsManager> {
  late final ModelManager _manager = context.read<ModelManager>();
  late final CustomModelStore _store = context.read<CustomModelStore>();
  StreamSubscription<void>? _changesSub;
  final Map<String, ModelStatus> _status = {};
  final TextEditingController _repo = TextEditingController();
  List<GgufOption> _options = [];
  GgufOption? _selectedOption;
  bool _loading = true;
  bool _fetching = false;
  bool _adding = false;

  // On web only small models are realistic (WebGPU + browser storage limits).
  List<CatalogModel> get _models =>
      kIsWeb ? allModels.where((m) => m.webCapable).toList() : allModels;

  @override
  void initState() {
    super.initState();
    // The manager owns downloads; we just mirror its status. This is why a
    // download survives leaving (and returning to) this page.
    _changesSub = _manager.changes.listen((_) => unawaited(_refresh()));
    unawaited(_refresh());
  }

  @override
  void dispose() {
    unawaited(_changesSub?.cancel());
    _repo.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Step 1: look up the repo and list its available quantizations.
  Future<void> _fetchOptions() async {
    final repo = _repo.text.trim();
    if (repo.isEmpty) return;
    setState(() {
      _fetching = true;
      _options = [];
      _selectedOption = null;
    });
    try {
      final options = await HuggingFaceResolver().listOptions(repo);
      if (!mounted) return;
      setState(() {
        _options = options;
        _selectedOption = options.first;
      });
    } on ModelException catch (e) {
      if (mounted) _snack(e.message);
    } finally {
      if (mounted) setState(() => _fetching = false);
    }
  }

  /// Step 2: add the chosen quantization as a custom model.
  Future<void> _addSelected() async {
    final option = _selectedOption;
    if (option == null) return;
    setState(() => _adding = true);
    try {
      final model = HuggingFaceResolver().toCatalogModel(
        _repo.text.trim(),
        option,
      );
      addCustomModel(model);
      await _store.save(customModels.toList());
      await _refresh();
      if (!mounted) return;
      setState(() {
        _options = [];
        _selectedOption = null;
        _repo.clear();
      });
      _snack('Added ${model.name} (${model.quantization}).');
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }

  Future<void> _removeCustom(CatalogModel model) async {
    await _manager.delete(model.id); // drop any downloaded file too
    removeCustomModelById(model.id);
    await _store.save(customModels.toList());
    if (widget.selectedId == model.id) widget.onUnselect();
    await _refresh();
  }

  Future<void> _refresh() async {
    final statuses = await _manager.statuses();
    if (!mounted) return;
    setState(() {
      _status
        ..clear()
        ..addAll(statuses);
      _loading = false;
    });
  }

  Future<void> _download(CatalogModel model) async {
    // Fire-and-forget: the manager keeps downloading even if this widget goes
    // away. Progress arrives via the `changes` stream -> `_refresh`.
    try {
      await _manager.download(model.id);
      if (!mounted) return;
      // Selecting the freshly downloaded model is the obvious next step.
      widget.onSelect(model.id);
    } on ModelException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(CatalogModel model) async {
    await _manager.delete(model.id);
    if (widget.selectedId == model.id) widget.onUnselect();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'In-app models',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Runs entirely on this device. No endpoint or API key needed.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (kIsWeb) ...[
          const SizedBox(height: 8),
          Text(
            'On the web, only small models run (WebGPU), and performance '
            'depends on your browser.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.tertiary,
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (_loading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(),
            ),
          )
        else
          for (final model in _models)
            _ModelTile(
              model: model,
              status:
                  _status[model.id] ?? const ModelStatus(DownloadState.absent),
              selected: widget.selectedId == model.id,
              onDownload: () => _download(model),
              onDelete: () => _delete(model),
              onSelect: () => widget.onSelect(model.id),
              onUnselect: widget.onUnselect,
              onRemoveCustom: model.isBuiltIn
                  ? null
                  : () => _removeCustom(model),
            ),
        const SizedBox(height: 8),
        _buildAddCustom(theme),
      ],
    );
  }

  Widget _buildAddCustom(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(),
        const SizedBox(height: 4),
        Text(
          'Add a model',
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Paste a HuggingFace GGUF repo, fetch its quantizations, then pick '
          'one.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _repo,
                autocorrect: false,
                enabled: !_fetching && !_adding,
                onSubmitted: (_) => unawaited(_fetchOptions()),
                decoration: const InputDecoration(
                  labelText: 'GGUF repo',
                  hintText: 'unsloth/Qwen3.5-2B-GGUF',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: (_fetching || _adding)
                  ? null
                  : () => unawaited(_fetchOptions()),
              child: _fetching
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Fetch'),
            ),
          ],
        ),
        if (_options.isNotEmpty) ...[
          const SizedBox(height: 12),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Quantization',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<GgufOption>(
                value: _selectedOption,
                isExpanded: true,
                onChanged: _adding
                    ? null
                    : (o) => setState(() => _selectedOption = o),
                items: [
                  for (final o in _options)
                    DropdownMenuItem(
                      value: o,
                      child: Text('${o.quantization}  ·  ${o.sizeLabel}'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _adding ? null : () => unawaited(_addSelected()),
              icon: _adding
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add),
              label: Text(_adding ? 'Adding…' : 'Add model'),
            ),
          ),
        ],
      ],
    );
  }
}

class _ModelTile extends StatelessWidget {
  const _ModelTile({
    required this.model,
    required this.status,
    required this.selected,
    required this.onDownload,
    required this.onDelete,
    required this.onSelect,
    required this.onUnselect,
    this.onRemoveCustom,
  });

  final CatalogModel model;
  final ModelStatus status;
  final bool selected;
  final VoidCallback onDownload;
  final VoidCallback onDelete;
  final VoidCallback onSelect;
  final VoidCallback onUnselect;

  /// Non-null for user-added models: removes the entry from the catalog.
  final VoidCallback? onRemoveCustom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        model.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        [
                          if (model.params.isNotEmpty) model.params,
                          if (model.quantization.isNotEmpty) model.quantization,
                          model.sizeLabel,
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                _trailing(theme),
                if (onRemoveCustom != null)
                  IconButton(
                    tooltip: 'Remove from list',
                    icon: const Icon(Icons.close),
                    onPressed: onRemoveCustom,
                  ),
              ],
            ),
            if (status.isDownloading) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: status.progress > 0 ? status.progress : null,
              ),
              const SizedBox(height: 4),
              Text(
                'Downloading… ${(status.progress * 100).round()}%',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _trailing(ThemeData theme) {
    if (status.isDownloading) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    }
    if (status.isReady) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (selected)
            // The active model: the × stops it being used (unselect).
            InputChip(
              avatar: Icon(
                Icons.check_circle,
                size: 18,
                color: theme.colorScheme.onPrimaryContainer,
              ),
              label: const Text('Active'),
              backgroundColor: theme.colorScheme.primaryContainer,
              visualDensity: VisualDensity.compact,
              onDeleted: onUnselect,
              deleteIconColor: theme.colorScheme.onPrimaryContainer,
              deleteButtonTooltipMessage: 'Stop using this model',
            )
          else
            OutlinedButton(onPressed: onSelect, child: const Text('Use')),
          IconButton(
            tooltip: 'Delete download',
            icon: const Icon(Icons.delete_outline),
            onPressed: onDelete,
          ),
        ],
      );
    }
    return FilledButton.icon(
      onPressed: onDownload,
      icon: const Icon(Icons.download_outlined),
      label: const Text('Download'),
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
