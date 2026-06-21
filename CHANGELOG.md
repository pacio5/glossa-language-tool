# Changelog

All notable changes to this project are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- In-app (on-device) LLM backend via llama.cpp (llamadart): run a model
  locally with no endpoint and no API key. Settings now offers a live
  Remote / In-app switch.
- Model management for the in-app backend: download from a small curated
  catalog, or add any Hugging Face GGUF repo and pick a quantization (the
  available variants and their sizes are listed from the repo). Custom models
  are persisted. Downloads are managed by the app, keep running when you leave
  the page, and resume after an interruption (HTTP Range).
- Linux desktop support (secure storage via libsecret).
- Contributing guide and changelog for open-source readiness.

### Changed
- The active LLM backend is mutually exclusive and applied immediately:
  selecting an in-app model deselects the remote endpoint and vice-versa. The
  editor shows the active model, and Analyze is disabled until a backend is
  configured.
- The per-paragraph analysis cache is keyed by the active backend, so switching
  model re-runs the analysis instead of returning cached results.
- The API key is now stored in the platform secure storage (Keychain /
  Keystore / Credential Locker) instead of plain-text `shared_preferences`.
  Keys saved by earlier builds are migrated automatically on the next save.

### Fixed
- Native engine is shut down cleanly on app exit, preventing a ggml/Metal
  crash (Abort trap: 6) when closing the app with an in-app model loaded.
- macOS: the API key is read/written defensively and the app no longer fails
  with `errSecMissingEntitlement` (-34018) on local unsigned builds.

## [0.1.0] - 2026-06-20

First alpha release.

### Added
- Editor with inline accept/reject on each suggestion, underlines colored by
  category and styled by severity.
- Five writing modes plus a translator: grammar & syntax, synonyms &
  repetitions, advice, summary, free-prompt rewrite, and translate.
- OpenAI-compatible LLM client working with local endpoints (llama.cpp / Ollama)
  and cloud providers (OpenAI, and Claude via Anthropic's OpenAI-compatible
  endpoint).
- Structured JSON analysis with app-side re-localization of model offsets
  (`SuggestionLocalizer`), so unreliable model offsets are never trusted.
- Deterministic writing score computed app-side from the open items.
- Smart re-check: debounced re-analysis while typing, per-paragraph with
  content-addressed caching, so only the edited paragraph is re-sent.
- Decision memory: dismissed items don't reappear during auto re-check; a manual
  re-analysis starts fresh.
- Free language list (add any language by name) feeding corrections and the
  translator, with a two-sheet translate layout.
- Editable prompts per action, light/dark themes, and a responsive layout (side
  panel / bottom dock / dropdown by screen width).
- Local-first persistence via `shared_preferences`: no backend, no account.
- Platforms: iOS / iPadOS, Android, macOS, Windows, and Web (local endpoint
  only, cloud blocked by browser CORS).

[Unreleased]: https://github.com/pacio5/glossa-language-tool/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/pacio5/glossa-language-tool/releases/tag/v0.1.0
