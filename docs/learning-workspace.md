# Learning workspace and optional hosted coaching

Patch75 uses the Plan → Implement → Reflect workflow. Write an approach in your own words, then use My steps to edit, order or break it down. Check my plan gives deterministic offline prompts. Reveal hints one level at a time. A step action can append the step as a Python comment. Keep your reflection with the problem, and open the existing Review queue for due practice. A passing submission on a platform with structured execution uses the existing FSRS scheduler.

On a wide display, drag the two column dividers or the divider above the editor. Tab to a divider and use the arrow keys to resize or Enter to collapse it. Use the panel buttons to restore a panel and Reset layout to return to the default sizes. Narrow displays use navigation destinations. Plans, steps, reflections and layout preferences use backward-compatible keys in the existing state file. The web version stores that state in local storage for the current browser and origin. Browser execution, native file attachments and native archives require a supported native build.

The learner authors each step and requests feedback, following the interaction described in [Ma et al., CHI 2025](https://doi.org/10.1145/3706598.3713748) and the [PEACH Lab project](https://peachlab.inf.ethz.ch/projects/dbox/). Patch75 adds a separate reflection phase, an offline prompt generator, progressive exercise hints and FSRS integration. The implementation uses Patch75 code and assets under the repository license. It incorporates no DBox code, art, study materials, or dataset.

## Run locally

```sh
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 8080
```

Use `flutter run -d linux` on a configured Linux workstation or select a connected Android device with `flutter devices`. The existing judge and sandbox requirements still apply.

## Groq coach

Set `GROQ_API_KEY` in the proxy process environment. See [.env.example](../.env.example) for variable names. The proxy reads process variables directly. For the browser, set `PATCH75_WEB_ORIGIN=http://localhost:8080` to match the exact local app origin.

```sh
dart run tool/coach_proxy/server.dart
flutter run -d chrome --web-hostname localhost --web-port 8080 \
  --dart-define=PATCH75_COACH_URL=http://127.0.0.1:8788/feedback
```

The proxy binds to loopback and accepts one request at a time. Keep it local. Clicking Send to hosted coach sends the current problem, learner-owned plan, steps and question to Groq. Code, notes and review history stay local. Invalid responses and connection failures return to offline coaching. Use the offline option for work you do not want to share. Refer to the [Groq structured output documentation](https://console.groq.com/docs/structured-outputs) when changing models.

## Local Git quality gates

Run `flutter pub get` and `git config core.hooksPath .githooks` after cloning. Put Flutter, Dart and Python 3 (command name `python3`) on PATH.

- Pre-commit blocks direct commits on main and master and runs whitespace, format and analysis checks.
- Commit message enforces Conventional Commits.
- Pre-push checks format, analyzer, tests and a release build. Linux builds the desktop app. Other hosts build the web app.
- GitHub Actions checks Linux and Android independently. Branch protection remains a remote repository setting.
