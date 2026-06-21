import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:glossa/core/llm/model_catalog.dart';
import 'package:glossa/core/ui/app_theme.dart';
import 'package:glossa/core/ui/breakpoints.dart';
import 'package:glossa/features/editor/cubit/editor_cubit.dart';
import 'package:glossa/features/editor/model/demo_content.dart';
import 'package:glossa/features/editor/model/editor_models.dart';
import 'package:glossa/features/editor/view/highlighting_text_controller.dart';
import 'package:glossa/features/editor/view/widgets/block_panels.dart';
import 'package:glossa/features/editor/view/widgets/score_badge.dart';
import 'package:glossa/features/editor/view/widgets/suggestion_card.dart';
import 'package:glossa/features/settings/cubit/settings_cubit.dart';
import 'package:glossa/features/settings/model/app_settings.dart';
import 'package:glossa/features/settings/view/settings_screen.dart';

/// Main screen: editor with underlines + accept/reject panel.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final HighlightingTextController _controller;
  final _instruction = TextEditingController();

  /// Debounce for the automatic re-analysis while typing (§7).
  Timer? _recheckTimer;
  static const _recheckDelay = Duration(milliseconds: 1500);

  /// Translate mode language selection (empty source = auto; target required).
  String _translateSource = '';
  String? _translateTarget;

  /// Last text seen, to tell a real edit from a cursor move or a highlight
  /// repaint (the controller notifies on all of them).
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    final state = context.read<EditorCubit>().state;
    _lastText = state.text;
    _controller = HighlightingTextController(text: state.text)
      ..addListener(_onControllerChanged);
    // The BlocConsumer listener does not fire on the initial state: we paint
    // the active mode's underlines right away.
    _syncFromState(state);
  }

  @override
  void dispose() {
    _recheckTimer?.cancel();
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    _instruction.dispose();
    super.dispose();
  }

  void _copy(String text) {
    unawaited(Clipboard.setData(ClipboardData(text: text)));
    _showSnack('Copied to clipboard.');
  }

  /// Panel content for the block modes (null if granular).
  Widget? _blockChild(EditorState state, EditorCubit cubit) {
    switch (state.mode) {
      case EditorMode.summary:
        return SummaryView(
          summary: state.summary,
          analyzing: state.analyzing,
          onInsert: cubit.insertSummary,
          onCopy: () => _copy(state.summary ?? ''),
        );
      case EditorMode.freeform:
        return FreeformView(
          controller: _instruction,
          preview: state.preview,
          analyzing: state.analyzing,
          onTransform: _transform,
          onApply: cubit.applyPreview,
          onCancel: cubit.cancelPreview,
        );
      case EditorMode.translate:
        // Translate has its own dual-sheet layout (see _translateBody).
        return null;
      case EditorMode.grammar:
      case EditorMode.synonyms:
      case EditorMode.advice:
        return null;
    }
  }

  void _translateNow() {
    final settings = _requireSettings();
    final target = _translateTarget;
    if (settings == null || target == null) return;
    unawaited(
      context.read<EditorCubit>().translate(
        settings,
        _translateSource,
        target,
      ),
    );
  }

  void _onControllerChanged() {
    final text = _controller.text;
    // Skip cursor moves and highlight repaints: only real edits schedule work.
    if (text == _lastText) return;
    _lastText = text;
    context.read<EditorCubit>().onTextChanged(text);
    _scheduleRecheck();
  }

  /// Schedules a re-analysis after the user stops typing (§7). Runs only for
  /// granular modes with a configured endpoint; keeps the rejection memory.
  void _scheduleRecheck() {
    _recheckTimer?.cancel();
    if (!context.read<EditorCubit>().state.mode.isGranular) return;
    _recheckTimer = Timer(_recheckDelay, () {
      if (!mounted) return;
      final cubit = context.read<EditorCubit>();
      final settingsState = context.read<SettingsCubit>().state;
      if (settingsState.settings.isConfigured &&
          cubit.state.mode.isGranular &&
          !cubit.state.analyzing) {
        unawaited(
          cubit.analyze(settingsState.settings, settingsState.templates),
        );
      }
    });
  }

  void _onTapText() {
    final offset = _controller.selection.baseOffset;
    if (offset >= 0) context.read<EditorCubit>().focusAtOffset(offset);
  }

  void _syncFromState(EditorState state) {
    if (state.text != _controller.text) {
      // Programmatic change (accept/replace): not a user edit, so don't let it
      // schedule an auto re-check.
      _lastText = state.text;
      final offset = state.text.length;
      _controller.value = TextEditingValue(
        text: state.text,
        selection: TextSelection.collapsed(offset: offset),
      );
    }
    // Only the active mode's items (like the side panel).
    _controller.setHighlights(state.visible, focusedId: state.focusedId);
  }

  void _openSettings() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: context.read<SettingsCubit>(),
            child: const SettingsScreen(),
          ),
        ),
      ),
    );
  }

  /// Returns the settings if configured, otherwise warns and returns null.
  AppSettings? _requireSettings() {
    final settings = context.read<SettingsCubit>().state.settings;
    if (!settings.isConfigured) {
      _showSnack(
        'Configure the endpoint in Settings first.',
        action: SnackBarAction(label: 'Open', onPressed: _openSettings),
      );
      return null;
    }
    return settings;
  }

  /// Primary action (top): depends on the mode.
  void _runPrimary() {
    final cubit = context.read<EditorCubit>();
    final settings = _requireSettings();
    if (settings == null) return;
    if (cubit.state.text.trim().isEmpty) {
      _showSnack('Type some text to analyze.');
      return;
    }
    final templates = context.read<SettingsCubit>().state.templates;
    if (cubit.state.mode == EditorMode.summary) {
      unawaited(cubit.summarize(settings, templates));
    } else {
      // Manual analysis: fresh start (forgets this category's rejections).
      unawaited(cubit.analyze(settings, templates, resetMemory: true));
    }
  }

  /// Loads the demo text and analyzes it live in Grammar mode.
  void _loadDemo() {
    context.read<EditorCubit>()
      ..setMode(EditorMode.grammar)
      ..loadText(DemoContent.text);
    _runPrimary();
  }

  void _transform(String instruction) {
    final settings = _requireSettings();
    if (settings == null) return;
    final templates = context.read<SettingsCubit>().state.templates;
    unawaited(
      context.read<EditorCubit>().transform(settings, instruction, templates),
    );
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  void _onStateChanged(EditorState state) {
    _syncFromState(state);
    final error = state.error;
    if (error != null && error != _shownError) {
      _shownError = error;
      _showSnack(error);
    } else if (error == null) {
      _shownError = null;
    }
  }

  String? _shownError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.sidebarMin;
    final settingsCubit = context.watch<SettingsCubit>();
    final settings = settingsCubit.state.settings;
    final isDark = theme.brightness == Brightness.dark;
    final activeModel = _activeModelLabel(settings);
    return BlocConsumer<EditorCubit, EditorState>(
      listener: (context, state) => _onStateChanged(state),
      builder: (context, state) {
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Glossa'),
              ],
            ),
            actions: [
              if (!narrow && activeModel.isNotEmpty) ...[
                _ModelBadge(model: activeModel),
                const SizedBox(width: 12),
              ],
              IconButton(
                tooltip: isDark ? 'Light theme' : 'Dark theme',
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
                onPressed: () => unawaited(
                  settingsCubit.setThemeMode(
                    isDark ? ThemeMode.light : ThemeMode.dark,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              ScoreBadge(score: state.score, compact: narrow),
              const SizedBox(width: 12),
              // Free prompt and Translate run their action from the panel.
              if (state.mode != EditorMode.freeform &&
                  state.mode != EditorMode.translate) ...[
                _AnalyzeAction(
                  analyzing: state.analyzing,
                  compact: narrow,
                  enabled: settings.isConfigured,
                  label: state.mode == EditorMode.summary
                      ? 'Summarize'
                      : 'Analyze',
                  onPressed: _runPrimary,
                ),
                const SizedBox(width: 12),
              ],
              IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: _openSettings,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              _ModeTabs(
                current: state.mode,
                onSelect: context.read<EditorCubit>().setMode,
              ),
              const Divider(height: 1),
              Expanded(
                child: state.mode == EditorMode.translate
                    ? _translateBody(state)
                    : _editorBody(state),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Translate mode: control bar + two sheets (source + translation).
  Widget _translateBody(EditorState state) {
    final cubit = context.read<EditorCubit>();
    final languages = context.read<SettingsCubit>().state.settings.languages;
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= Breakpoints.sidebarMin;
        final source = _EditorArea(_controller, _onTapText);
        final translation = TranslationSheet(
          translation: state.translation,
          analyzing: state.analyzing,
          onReplace: cubit.applyTranslation,
          onCopy: () => _copy(state.translation ?? ''),
        );
        final sheets = wide
            ? Row(
                children: [
                  Expanded(child: source),
                  Expanded(child: translation),
                ],
              )
            : Column(
                children: [
                  Expanded(child: source),
                  Expanded(child: translation),
                ],
              );
        return Column(
          children: [
            TranslateControls(
              source: _translateSource,
              target: _translateTarget,
              languages: languages,
              analyzing: state.analyzing,
              onSourceChanged: (l) => setState(() => _translateSource = l),
              onTargetChanged: (l) => setState(() => _translateTarget = l),
              onTranslate: _translateNow,
            ),
            const Divider(height: 1),
            Expanded(child: sheets),
          ],
        );
      },
    );
  }

  /// Standard editor body: document + side/dock panel.
  Widget _editorBody(EditorState state) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cubit = context.read<EditorCubit>();
        final editor = _EditorArea(
          _controller,
          _onTapText,
          onLoadDemo: _loadDemo,
          empty: state.text.isEmpty,
        );
        final block = _blockChild(state, cubit);
        final wide = constraints.maxWidth >= Breakpoints.sidebarMin;
        if (wide) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: editor),
              _SidePanel(
                state: state,
                block: block,
                onAccept: cubit.accept,
                onReject: cubit.reject,
                onFocus: cubit.focusById,
              ),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: editor),
            _DockPanel(
              state: state,
              block: block,
              onAccept: cubit.accept,
              onReject: cubit.reject,
              onFocus: cubit.focusById,
            ),
          ],
        );
      },
    );
  }
}

/// Name of the model actually in use: the user-typed name for a remote
/// endpoint, or the selected catalog model's name when running in-app.
String _activeModelLabel(AppSettings settings) {
  if (settings.llmMode == LlmMode.embedded) {
    return catalogModelById(settings.localModelId)?.name ?? '';
  }
  return settings.model.trim();
}

class _ModelBadge extends StatelessWidget {
  const _ModelBadge({required this.model});

  final String model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Show only the last segment if the name is long (e.g. "org/model:tag").
    final short = model.split('/').last;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.memory,
            size: 13,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              short,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalyzeAction extends StatelessWidget {
  const _AnalyzeAction({
    required this.analyzing,
    required this.compact,
    required this.label,
    required this.enabled,
    required this.onPressed,
  });

  final bool analyzing;
  final bool compact;
  final String label;

  /// False when no backend is configured/selected: the button is disabled
  /// (greyed out) rather than warning on tap.
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final spinner = SizedBox(
      width: 15,
      height: 15,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: compact ? null : Theme.of(context).colorScheme.onPrimary,
      ),
    );
    final icon = analyzing ? spinner : const Icon(Icons.auto_awesome, size: 18);
    final onPressed = (analyzing || !enabled) ? null : this.onPressed;

    if (compact) {
      return IconButton.filled(
        tooltip: enabled ? label : 'Select a model in Settings first',
        onPressed: onPressed,
        icon: icon,
      );
    }
    return FilledButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(analyzing ? 'Please wait…' : label),
    );
  }
}

class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.current, required this.onSelect});

  final EditorMode current;
  final ValueChanged<EditorMode> onSelect;

  static Color _dot(EditorMode mode, ThemeData theme) =>
      mode.category?.color ?? theme.colorScheme.outline;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // The chip row needs room for all labels; below this, use a dropdown.
        final useDropdown = constraints.maxWidth < Breakpoints.sidebarMin;
        return SizedBox(
          height: 50,
          child: useDropdown ? _dropdown(context) : _chips(context),
        );
      },
    );
  }

  Widget _dropdown(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: Align(
        alignment: Alignment.centerLeft,
        child: DropdownButtonHideUnderline(
          child: DropdownButton<EditorMode>(
            value: current,
            isExpanded: true,
            borderRadius: BorderRadius.circular(9),
            onChanged: (m) => onSelect(m ?? current),
            items: [
              for (final mode in EditorMode.values)
                DropdownMenuItem(
                  value: mode,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 5,
                        backgroundColor: _dot(mode, theme),
                      ),
                      const SizedBox(width: 9),
                      Text(mode.label, style: theme.textTheme.labelLarge),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (final mode in EditorMode.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: mode == current,
                onSelected: (_) => onSelect(mode),
                avatar: CircleAvatar(
                  radius: 5,
                  backgroundColor: _dot(mode, theme),
                ),
                label: Text(mode.label),
                labelStyle: theme.textTheme.labelLarge,
              ),
            ),
        ],
      ),
    );
  }
}

class _EditorArea extends StatelessWidget {
  const _EditorArea(this.controller, this.onTap, {this.onLoadDemo, this.empty});

  final HighlightingTextController controller;
  final VoidCallback onTap;

  /// Shows a "Load demo" affordance on the empty sheet when provided.
  final VoidCallback? onLoadDemo;
  final bool? empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final showDemo = onLoadDemo != null && (empty ?? false);
    return Padding(
      // Margin that lets the "sheet" breathe on the canvas.
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: DecoratedBox(
            // The sheet: white/dark surface to write on.
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(34, 30, 34, 30),
                  child: TextField(
                    controller: controller,
                    onTap: onTap,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    cursorColor: theme.colorScheme.primary,
                    style: AppTheme.docTextStyle(
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      isCollapsed: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                      hintText: 'Write or paste your text here…',
                      hintStyle: AppTheme.docTextStyle(color: theme.hintColor),
                    ),
                  ),
                ),
                if (showDemo)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 24,
                    child: Center(
                      child: OutlinedButton.icon(
                        onPressed: onLoadDemo,
                        icon: const Icon(Icons.science_outlined, size: 17),
                        label: const Text('Load demo text'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidePanel extends StatelessWidget {
  const _SidePanel({
    required this.state,
    required this.block,
    required this.onAccept,
    required this.onReject,
    required this.onFocus,
  });

  final EditorState state;
  final Widget? block;
  final ValueChanged<String> onAccept;
  final ValueChanged<String> onReject;
  final ValueChanged<String> onFocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = state.visible;
    return Container(
      width: 340,
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: theme.dividerColor)),
        color: theme.colorScheme.surfaceContainerLowest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    state.mode.label,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (state.mode.isGranular)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${items.length} open',
                      style: theme.textTheme.labelSmall,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: block != null
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: block,
                  )
                : items.isEmpty
                ? _EmptyState(theme: theme)
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final s = items[i].suggestion;
                      return SuggestionCard(
                        suggestion: s,
                        focused: s.id == state.focusedId,
                        onAccept: () => onAccept(s.id),
                        onReject: () => onReject(s.id),
                        onTap: () => onFocus(s.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// "Dock" variant for narrow screens: panel at the bottom with cards that
/// scroll horizontally (as in the mockup).
class _DockPanel extends StatelessWidget {
  const _DockPanel({
    required this.state,
    required this.block,
    required this.onAccept,
    required this.onReject,
    required this.onFocus,
  });

  final EditorState state;
  final Widget? block;
  final ValueChanged<String> onAccept;
  final ValueChanged<String> onReject;
  final ValueChanged<String> onFocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = state.visible;
    final isBlock = block != null;
    return Container(
      height: isBlock ? 320 : 232,
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: theme.dividerColor)),
        color: theme.colorScheme.surfaceContainerLowest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    state.mode.label,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (state.mode.isGranular) ...[
                  const SizedBox(width: 8),
                  Text(
                    '${items.length} open',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: isBlock
                ? SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: block,
                  )
                : items.isEmpty
                ? _EmptyState(theme: theme)
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, i) {
                      final s = items[i].suggestion;
                      return SizedBox(
                        width: 280,
                        // Vertical safety scroll: cards with long text do not
                        // overflow in the dock's fixed height.
                        child: SingleChildScrollView(
                          child: SuggestionCard(
                            suggestion: s,
                            focused: s.id == state.focusedId,
                            onAccept: () => onAccept(s.id),
                            onReject: () => onReject(s.id),
                            onTap: () => onFocus(s.id),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.check_circle_outline,
            color: theme.colorScheme.primary,
            size: 34,
          ),
          const SizedBox(height: 10),
          Text('All good', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'No open items in this mode.',
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
