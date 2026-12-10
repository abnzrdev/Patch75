import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';

import 'app/app_controller.dart';
import 'app/offline_trainer_app.dart';
import 'core/storage/app_state.dart';
import 'core/storage/browser_state_stub.dart'
    if (dart.library.js_interop) 'core/storage/browser_state_web.dart';
import 'core/storage/state_store.dart';
import 'features/judge/judge_service.dart';
import 'features/materials/local_material_store.dart';
import 'features/problems/problem_repository.dart';
import 'features/portability/progress_archive_service.dart';
import 'features/review/fsrs_scheduler_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final problems = await AssetProblemRepository(rootBundle).loadAll();
  final supportDirectory = kIsWeb
      ? null
      : await getApplicationSupportDirectory();
  final store = supportDirectory == null ? null : StateStore(supportDirectory);
  String? storageError;
  late final AppState state;
  try {
    state = store == null ? loadBrowserState() : await store.load();
  } on Object {
    state = const AppState();
    storageError =
        'Could not read browser progress. Reload after restoring storage access.';
  }
  final controller = AppController(
    problem: problems.firstWhere(
      (problem) => problem.slug == state.selectedProblemSlug,
      orElse: () => problems.firstWhere((problem) => problem.slug == 'two-sum'),
    ),
    problems: problems,
    state: state,
    onSave: storageError == null
        ? (store == null ? saveBrowserState : store.save)
        : (_) async => throw StateError(storageError!),
    materialStore: supportDirectory == null
        ? null
        : LocalMaterialStore(supportDirectory: supportDirectory),
    progressArchiveService: supportDirectory == null
        ? null
        : ProgressArchiveService(supportDirectory: supportDirectory),
    materialOpener: supportDirectory == null
        ? null
        : (material) async {
            try {
              final result = await OpenFilex.open(material.path);
              return result.type == ResultType.done
                  ? null
                  : 'Could not open ${material.name}: ${result.message}';
            } on Object catch (error) {
              return 'Could not open ${material.name}: $error';
            }
          },
    reviewScheduler: FsrsSchedulerService(
      desiredRetention:
          (state.settings['desiredRetention'] as num?)?.toDouble() ?? 0.90,
    ),
    judgeService: kIsWeb
        ? const UnsupportedJudgeService()
        : switch (defaultTargetPlatform) {
            TargetPlatform.android => const AndroidPythonJudgeService(),
            TargetPlatform.linux ||
            TargetPlatform.macOS ||
            TargetPlatform.windows => DesktopDockerJudgeService(),
            _ => const UnsupportedJudgeService(),
          },
  );
  controller.persistenceError = storageError;
  await controller.initializeReviews();
  unawaited(controller.refreshJudgeAvailability());
  runApp(OfflineTrainerApp(controller: controller));
}
