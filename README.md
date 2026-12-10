# Patch75

Offline algorithm practice for Linux and Android, built with Flutter/Dart and Python.

[Project site](https://abnzrdev.github.io/Patch75/) · [Build and test](#build-and-test) · [Security boundaries](#security-boundaries)

Patch75 keeps problem browsing, Python drafts, notes, local materials, progress,
and FSRS review history on the device. It has no account, telemetry, analytics,
advertising, or cloud sync.

## What works

- 75 original Patch75 exercises with prompts, examples, constraints, starter code, and deterministic tests
- A resizable three-column workspace for the problem, reasoning and code, and guidance
- Light, dark, and system themes with locally saved preferences
- Per-problem drafts, notes, timers, clues, complexity checks, and materials
- Local review scheduling and validated ZIP progress export/import
- Linux Run Code through a loopback-only Docker bridge
- Android Run Code, Run Tests, and Submit in a separate, non-exported Python process

Web supports study, editing, and browser-local storage. Linux Run Tests and
Submit are disabled. Android tests call `solve(data)` with the bundled inputs.
Run Tests checks sample cases. Submit also checks edge cases and opens a
reflection after acceptance. Patch75 saves the latest structured result and
submission history per problem. Workers stop automatically on timeout.

## Guidance

The offline coach provides rule-based prompts about plan structure and
predefined clues for each exercise. It cannot evaluate arbitrary code or
free-form reasoning. The optional hosted coach sends the problem, plan,
steps, and question to Groq when the learner requests hosted feedback.

Patch75 draws on DBox research for learner-authored steps and incremental
guidance. Patch75 is independent of ETH Zurich and makes no claims about
measured learning outcomes. [DBox project](https://peachlab.inf.ethz.ch/projects/dbox/) · [CHI paper](https://doi.org/10.1145/3706598.3713748)

## Security boundaries

- Linux code is transferred as bounded JSON/stdin and runs in Docker with no
  network, capabilities, privilege, or host mounts; it uses a non-root user, a
  read-only root, and CPU/memory/PID/time/output limits.
- Android's embedded CPython process has timeout and process-kill boundaries,
  but it is **not a secure sandbox for hostile Python**.
- Progress imports validate archive paths, links, counts, compressed and
  cumulative expanded sizes, schema version, manifest membership, and SHA-256
  checksums before replacing local state.

See [SECURITY.md](docs/SECURITY.md) and
[DESKTOP_JUDGE.md](docs/DESKTOP_JUDGE.md).

## Build and test

Requirements: Flutter 3.47.7 (CI), the Linux desktop toolchain, Java 17,
and an Android SDK. Docker is optional and is used only for Linux Run Code.

```bash
source scripts/flutter-env.sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test tool
flutter analyze
flutter test
flutter build linux --release
flutter build apk --release
```

For the browser, run `flutter run -d chrome`. To bundle rendering assets
locally, run `flutter build web --no-web-resources-cdn`. Python regression
tests use `python3` or the executable specified by `PATCH75_TEST_PYTHON`.

Start the Linux app and optional judge with `scripts/start-linux.sh`, or run the
bridge alone with `scripts/start-desktop-judge.sh`.

Public Android releases must be signed with a maintainer-controlled release key
that is never committed. This repository does not configure debug signing for
release builds; see [ANDROID_SETUP.md](docs/ANDROID_SETUP.md).

## License and content provenance

Patch75-owned source code is licensed under the
[GNU Affero General Public License v3.0 only](LICENSE) (`AGPL-3.0-only`). This
license does not cover third-party names, data, media, or other material that
Patch75 does not own.

The bundled exercises and learning metadata were authored for Patch75 and carry
the same `AGPL-3.0-only` license. Stable IDs and short concept identifiers were
retained to preserve local progress; no prior third-party statements, examples,
constraints, starter code, tests, or screenshots are distributed. Dependency
and historical-content boundaries are recorded in
[LICENSING_REVIEW.md](docs/LICENSING_REVIEW.md) and
[THIRD_PARTY.md](docs/THIRD_PARTY.md).

Architecture, archive format, Android setup, and third-party provenance are
documented under [`docs/`](docs/).


Presentation refined with [Unslop](https://github.com/heydamir/unslop) by Damir Sokolovsky (CC BY 4.0).

See [Learning workspace](docs/learning-workspace.md) for study controls, local Git gates, and optional hosted coaching.
