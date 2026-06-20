# Contributing to Glossa

Thanks for your interest in improving Glossa. This guide covers what you need to
get a change merged.

## Getting set up

Requirements:

- [Flutter](https://docs.flutter.dev/get-started/install) 3.44+ (Dart 3.12+)
- An OpenAI-compatible endpoint to test against (local llama.cpp / Ollama, or a
  cloud provider). See the [README](README.md#connecting-to-an-llm).

```bash
git clone https://github.com/pacio5/glossa-language-tool.git
cd glossa-language-tool
flutter pub get
flutter run -d macos     # or: chrome, <ios-simulator>, <android-emulator>
```

## Before you open a pull request

Every PR must keep the project green. Run these locally; CI runs the same checks
and will block the merge otherwise:

```bash
flutter analyze                    # must report "No issues found!"
dart format --set-exit-if-changed lib test
flutter test                       # unit + widget tests (3 live tests skip)
```

The live integration tests are skipped unless an endpoint is configured:

```bash
LLM_LIVE_ENDPOINT=http://127.0.0.1:8080 \
LLM_LIVE_MODEL=<your-model> \
flutter test test/integration/
```

## Conventions

These are not optional; they keep the codebase consistent and reviewable.

- Language: English everywhere, including code, comments, UI strings, commit
  messages, and PR descriptions. Italian is fine only in private discussion,
  never in the repository.
- Architecture: MVVM, feature-first. Code lives under `lib/features/<feature>/`
  split into `model · data · cubit · view`; cross-cutting code goes in
  `lib/core/`.
- State management: [flutter_bloc](https://bloclibrary.dev) Cubits with
  immutable `Equatable` state. No business logic in widgets.
- Dependency injection: constructor injection wired through
  `RepositoryProvider` / `BlocProvider`. Don't reach for global singletons.
- Lint: [`very_good_analysis`](https://pub.dev/packages/very_good_analysis).
  `flutter analyze` must stay at zero issues; do not silence a rule with
  `// ignore:` unless you explain why in the PR.
- Tests: add or update tests for any behavior change. Pure logic (cubits,
  services, the localizer) is unit-tested; screens have widget tests. Don't
  depend on a live LLM in non-`integration/` tests; mock the client.

## Project structure

```
lib/
├─ main.dart                 # composition root (DI wiring)
├─ app.dart                  # MaterialApp + providers + theming
├─ core/
│  ├─ llm/                   # LlmClient + chat models (OpenAI-compatible)
│  └─ ui/                    # theme + breakpoints
└─ features/
   ├─ editor/                # editor: cubit, analysis, localizer, views
   └─ settings/              # endpoint/model/language/theme/prompts
```

## Pull request flow

1. Open an issue first for anything non-trivial, so we can agree on the approach
   before you invest time.
2. Branch from `main` with a descriptive name (`fix/translate-empty-target`,
   `feat/embedded-inference`).
3. Keep PRs focused: one logical change per PR. Split unrelated work.
4. Write a clear description: what changed, why, and how you tested it.
   Include before/after screenshots for UI changes.
5. Make sure analyze, format and tests are all green.

## Commit messages

Short imperative summary, body explaining the *why* when it isn't obvious:

```
Fix translation button enabled with no target language

The target dropdown could hold a value removed from Settings, leaving
the Translate button active with an invalid target. Validate the target
against the current language pool before enabling.
```

## Reporting bugs and proposing features

Use the issue tracker. For bugs, include your platform, Flutter version
(`flutter --version`), the endpoint type (local/cloud), and steps to
reproduce. Never paste API keys or other secrets into an issue.

## License

By contributing, you agree that your contributions are licensed under the
project's [MIT License](LICENSE).
