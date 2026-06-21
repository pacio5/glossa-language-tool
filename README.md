<div align="center">

<img src="web/icons/Icon-512.png" width="96" alt="Glossa icon" />

# Glossa

A local-first, cross-platform writing assistant powered by any OpenAI-compatible LLM.

Grammar, synonyms, advice, summaries, free-form rewrites and translation, with
inline accept/reject on each suggestion. No login, no accounts, no backend.

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.44-blue.svg)
![Status](https://img.shields.io/badge/status-alpha-orange.svg)
![Platforms](https://img.shields.io/badge/platforms-iOS%20%7C%20Android%20%7C%20macOS%20%7C%20Windows%20%7C%20Linux%20%7C%20Web-lightgrey.svg)

</div>

---

> ⚠️ Alpha. Glossa is usable but young: it has not been released yet, and its
> behavior may change between versions. Bug reports and feedback are welcome.

---

## What is Glossa?

Glossa is a writing editor that sends your text to a Large Language Model and
turns its feedback into discrete, reviewable suggestions you can accept or
reject one by one. It points the same code at either a local model
(llama.cpp / Ollama) or a cloud provider (OpenAI / Claude) through the common
OpenAI-compatible `/v1/chat/completions` API.

It is a pure client: there is no server to run, and no state is stored anywhere
but on your device.

## Features

- Five writing modes plus a translator:
  - Grammar & syntax: discrete error items, accept or reject each one.
  - Synonyms & repetitions: variety suggestions.
  - Advice: clarity, tone and structure recommendations (not errors).
  - Summary: a concise summary in a side sheet.
  - Free prompt: transform the text from an instruction (preview, then apply).
  - Translate: source (auto-detected or chosen) to target, in a two-sheet
    layout.
- Inline underlines colored by category, styled by severity (solid, wavy or
  dotted), clickable.
- Deterministic writing score computed app-side from the open items, not
  produced by the model.
- Smart re-check: debounced re-analysis as you type, per paragraph with
  content-addressed caching, so only the paragraph you edited is re-sent.
- Decision memory: dismissed items don't reappear during auto re-check; a
  manual re-analysis starts fresh, so a mistaken dismissal can resurface.
- Free language list: add any language by name, used by both corrections and the
  translator.
- Editable prompts: customize the per-action instructions from Settings.
- Light and dark themes with a centralized design system.

## How it works

The design follows a few deliberate choices:

- Structured JSON, not diffs. Instead of asking the model to rewrite the text
  and diffing the result (noisy), Glossa asks it to list the issues as a JSON
  array, each item already a discrete unit with `original`, `replacement`,
  `category`, `severity` and `explanation`.
- Offsets are recomputed app-side. Model character offsets are unreliable, so
  Glossa never trusts them: it re-locates each `original` string inside the
  current text (handling multiple occurrences). See `SuggestionLocalizer`.
- Prompts are in English, output follows the text. Base prompts are written in
  English, which behaves more consistently across models; a centralized language
  rule asks the model to answer in the user's language (or the one chosen in
  Settings).
- No backend. The app calls the endpoint directly over HTTP. Cloud keys, if
  used, live only in local storage on the user's own machine.

```
┌──────────────────────────────────────────────┐
│              Glossa (Flutter client)         │
│  editor + overlay · panels · score · settings│
└───────────────────────┬──────────────────────┘
                        │ HTTP POST /v1/chat/completions
            ┌───────────┴───────────┐
            ▼                       ▼
   ┌─────────────────┐     ┌─────────────────┐
   │ Local endpoint  │     │ Cloud endpoint  │
   │ llama.cpp/Ollama│     │ OpenAI / Claude │
   └─────────────────┘     └─────────────────┘
```

## Supported platforms

| Platform | Status | Notes |
|---|---|---|
| iOS / iPadOS | ✅ | universal app |
| Android | ✅ | |
| macOS | ✅ | |
| Windows | ✅ | desktop |
| Linux | ✅ | desktop (secure storage via libsecret) |
| Web | ✅ | local endpoint only (cloud blocked by browser CORS) |

## Getting started

### Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) 3.44+ (Dart 3.12+)
- An OpenAI-compatible endpoint, either:
  - Local: [llama.cpp server](https://github.com/ggml-org/llama.cpp) or
    [Ollama](https://ollama.com), or
  - Cloud: OpenAI, or any provider exposing `/v1/chat/completions`.

### Run

```bash
git clone https://github.com/pacio5/glossa-language-tool.git
cd glossa-language-tool
flutter pub get

flutter run -d macos     # or: chrome, <ios-simulator>, <android-emulator>
```

Then open Settings in the app and set the endpoint URL (e.g.
`http://127.0.0.1:8080`), an optional API key, and the model name. "Test
connection" verifies it and saves it on success.

## Connecting to an LLM

The endpoint URL is normalized for you: `/v1` and `/chat/completions` are
optional and added automatically.

### Local model

Run llama.cpp or Ollama and point Glossa at it. Network reachability differs by
platform; the project is already configured, so you only need the right URL:

| Running on | Endpoint to use | Why |
|---|---|---|
| macOS / iOS simulator | `http://127.0.0.1:8080` | shares the host loopback |
| Android emulator | `http://127.0.0.1:8080` after `adb reverse tcp:8080 tcp:8080` | forwards the device's localhost to the host |
| Physical phone (Wi-Fi) | `http://<your-mac-ip>:8080` | bind the server to `0.0.0.0` |

For the web build against a local endpoint, open CORS on the server
(`OLLAMA_ORIGINS` for Ollama, the corresponding flag for llama.cpp).

### Cloud provider

Use the provider's base URL and your API key. Cloud-from-web is blocked by the
provider's CORS policy, so use the desktop or mobile build for cloud endpoints.

OpenAI: endpoint `https://api.openai.com`, your OpenAI key, a model name (e.g.
`gpt-4o-mini`).

Claude (Anthropic): Glossa reaches Claude through Anthropic's
[OpenAI-compatible endpoint](https://platform.claude.com/docs/en/api/openai-sdk),
so the same client works with no special handling. Set:

- Endpoint URL: `https://api.anthropic.com`
- API key: your Anthropic key
- Model: a Claude model name (e.g. `claude-opus-4-8`)

The compatibility layer ignores the JSON-mode hint Glossa sends, but this is
harmless: the prompts already require a JSON-only reply and the parser extracts
it, so the writing modes work unchanged.

## Configuration

Everything lives in Settings (persisted locally, no account). The API key is
kept in the platform secure storage (Keychain on iOS/macOS, Keystore on Android,
Credential Locker on Windows); the rest of the settings live in
`shared_preferences`. On the web there is no OS keystore, so prefer a short-lived
or scoped key there.

- Endpoint URL, API key (optional), model name
- Correction language: automatic (follow the text) or a specific language
- Languages: a free list you can add to; feeds corrections and the translator
- Theme: light or dark
- Prompts: edit the per-action instructions sent to the model

## Development

The project follows a small set of conventions:

- Architecture: MVVM, feature-first (`lib/features/<feature>/` with
  `model · data · cubit · view`; cross-cutting code in `lib/core/`).
- State management: [flutter_bloc](https://bloclibrary.dev) (Cubits), immutable
  state with `equatable`.
- Dependency injection via `RepositoryProvider` / `BlocProvider`.
- Static analysis: `very_good_analysis`; `flutter analyze` must stay at zero
  issues.
- Language: English everywhere in code, comments and UI strings.

```bash
flutter analyze        # zero issues expected
dart format lib test   # formatting
flutter test           # unit + widget tests (3 live integration tests skip)
```

The live integration tests hit a real endpoint when configured:

```bash
LLM_LIVE_ENDPOINT=http://127.0.0.1:8080 \
LLM_LIVE_MODEL=<your-model> \
flutter test test/integration/
```

### Project structure

```
lib/
├─ main.dart                 # composition root (DI wiring)
├─ app.dart                  # MaterialApp + providers + theming
├─ core/
│  ├─ llm/                   # LlmClient + chat models (OpenAI-compatible)
│  └─ ui/                    # theme + breakpoints
└─ features/
   ├─ editor/                # the editor: cubit, analysis, localizer, views
   └─ settings/              # endpoint/model/language/theme/prompts
```

## Roadmap

Core functionality is complete. Remaining items (see [`plan/`](plan/)):

- Embedded inference: bundle llama.cpp directly into the app (via Dart FFI or a
  native plugin) so it can run a local model on-device, with no external
  endpoint to set up. The current OpenAI-compatible client stays as an option
  for cloud or shared models.
- Model benchmarking across IT / EN / ES
- Release packaging per platform
- Optional richer iPad two-column layout

## Contributing

Issues and pull requests are welcome. Please keep `flutter analyze` clean, all
tests passing, and code/comments in English.

## License

[MIT](LICENSE) © Elia Pacioni
