import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/storage/app_state.dart';
import '../features/custom_tests/custom_test_case.dart';
import '../features/custom_tests/custom_test_repository.dart';
import '../features/judge/judge_models.dart';
import '../features/judge/judge_service.dart';
import '../features/materials/learning_material.dart';
import '../features/materials/local_material_store.dart';
import '../features/problems/problem.dart';
import '../features/portability/progress_archive_service.dart';
import '../features/learning/complexity_checker.dart';
import '../features/review/fsrs_scheduler_service.dart';
import '../features/review/review_attempt.dart';
import '../features/review/review_models.dart';
import '../features/review/review_repository.dart';

class AppController extends ChangeNotifier {
  AppController({
    required Problem problem,
    List<Problem>? problems,
    required this.state,
    this.onSave,
    this.materialStore,
    this.materialOpener,
    this.progressArchiveService,
    ReviewSchedulerService? reviewScheduler,
    ReviewRepository? reviewRepository,
    DateTime Function()? now,
    this.platformName = 'unknown',
    JudgeService? judgeService,
  }) : problem = problem,
       problems = problems ?? [problem],
       judgeService = judgeService ?? const UnsupportedJudgeService(),
       reviewScheduler = reviewScheduler ?? FsrsSchedulerService(),
       now = now ?? DateTime.now {
    this.reviewRepository =
        reviewRepository ?? LocalReviewRepository(this.reviewScheduler);
    _restoreJudgeResult();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_timerPaused) {
        final timers = {...state.timerSeconds};
        timers[problem.slug] = elapsedSeconds + 1;
        state = state.copyWith(timerSeconds: timers);
        notifyListeners();
      }
    });
  }

  Problem problem;
  final List<Problem> problems;
  final Future<void> Function(AppState state)? onSave;
  final LocalMaterialStore? materialStore;
  final Future<String?> Function(LearningMaterial material)? materialOpener;
  final ProgressArchiveService? progressArchiveService;
  final JudgeService judgeService;
  ReviewSchedulerService reviewScheduler;
  late final ReviewRepository reviewRepository;
  final DateTime Function() now;
  final String platformName;
  late final Timer _timer;
  AppState state;
  bool _timerPaused = false;
  int compactIndex = 0;
  bool judgeAvailable = false;
  bool get structuredJudgeAvailable =>
      judgeAvailable && judgeService is! DesktopDockerJudgeService;
  bool judging = false;
  JudgeResult? judgeResult;
  JudgeMode? judgeMode;
  JudgeResult? customJudgeResult;
  bool importingMaterial = false;
  String? materialError;
  String? persistenceError;
  Future<void> _pendingSave = Future.value();
  bool _disposed = false;
  final Map<String, List<int>> _practiceHints = {};

  ReviewAttempt? get activeReviewAttempt => state.activeReviewAttemptId == null
      ? null
      : state.reviewAttempts[state.activeReviewAttemptId];
  List<ReviewQueueItem> get reviewQueue =>
      reviewRepository.queue(state.reviewRecords, nowUtc: now().toUtc());
  int get dueReviewCount => reviewQueue
      .where((item) => item.bucket != ReviewQueueBucket.upcoming)
      .length;
  int get activeReviewElapsedMilliseconds {
    final attempt = activeReviewAttempt;
    if (attempt == null) return 0;
    return ReviewTimer.fromJson(attempt.timer).elapsedAt(now().toUtc());
  }

  int reviewTargetMinutes(String difficulty) =>
      (state.settings['reviewTarget${difficulty.toLowerCase()}Minutes']
          as int?) ??
      switch (difficulty.toLowerCase()) {
        'easy' => 20,
        'hard' => 50,
        _ => 35,
      };

  Future<void> initializeReviews() async {
    final records = await reviewRepository.migrateSolved(
      progress: state.progress,
      records: state.reviewRecords,
      nowUtc: now().toUtc(),
    );
    if (mapEquals(records, state.reviewRecords)) return;
    state = state.copyWith(reviewRecords: records);
    _changed();
  }

  int get elapsedSeconds => state.timerSeconds[problem.slug] ?? 0;
  bool get timerPaused => _timerPaused;
  String get draft =>
      state.drafts['${problem.slug}:python'] ??
      problem.starterCodeByLanguage['python'] ??
      '';
  String get notes => state.notes[problem.slug] ?? '';
  List<LearningMaterial> get materials =>
      state.materials[problem.slug] ?? const <LearningMaterial>[];

  List<CustomTestCase> get customTests =>
      state.customTests[problem.slug] ?? const [];
  List<int> get revealedHintLevels =>
      activeReviewAttempt?.problemSlug == problem.slug
      ? activeReviewAttempt!.hintsUsed
      : _practiceHints[problem.slug] ?? const [];

  Future<void> refreshJudgeAvailability() async {
    judgeAvailable = await judgeService.isAvailable();
    notifyListeners();
  }

  String get _resultKey => 'judge.latest.${problem.slug}';

  void _restoreJudgeResult() {
    judgeResult = null;
    judgeMode = null;
    final saved = state.settings[_resultKey];
    if (saved is! Map<String, Object?>) return;
    try {
      judgeResult = JudgeResult.fromJson(saved);
      judgeMode = JudgeMode.values.byName(saved['mode'] as String);
    } on Object {
      judgeResult = null;
      judgeMode = null;
    }
  }

  Future<JudgeResult> _runJudge(
    JudgeRequest request,
    List<JudgeTestInput> cases,
  ) async {
    try {
      request.validate();
      if (request.sourceCode.trim().isEmpty) {
        throw ArgumentError('Enter Python code before running.');
      }
      return await judgeService.run(request, cases);
    } on ArgumentError catch (error) {
      return JudgeResult(
        status: JudgeStatus.error,
        stdout: '',
        stderr: error.message.toString(),
        executionTimeMs: 0,
        memoryUsageBytes: null,
        passedTests: 0,
        totalTests: cases.length,
        testResults: const [],
      );
    }
  }

  Future<void> runCode() async {
    if (judging) return;
    final problemSlug = problem.slug;
    judging = true;
    judgeMode = JudgeMode.scratch;
    notifyListeners();
    final result = await _runJudge(
      JudgeRequest(
        problemSlug: problem.slug,
        language: 'python',
        sourceCode: draft,
        selectedTests: const [],
        mode: JudgeMode.scratch,
      ),
      const [],
    );
    judging = false;
    if (problem.slug != problemSlug) {
      notifyListeners();
      return;
    }
    judgeResult = result;
    judgeMode = JudgeMode.scratch;
    judgeAvailable = result.status != JudgeStatus.unavailable;
    notifyListeners();
  }

  void clearJudgeResult() {
    judgeResult = null;
    judgeMode = null;
    updateWorkspaceSettings({_resultKey: null});
  }

  Future<void> runTests({required bool submit}) async {
    if (judging) return;
    final problemSlug = problem.slug;
    judging = true;
    final mode = submit ? JudgeMode.submit : JudgeMode.tests;
    judgeMode = mode;
    notifyListeners();
    final cases = problem.testCases
        .where((test) => submit || test.sample)
        .map(
          (test) => JudgeTestInput.verified(
            id: test.id,
            values: test.input,
            expected: test.expected,
          ),
        )
        .toList();
    final result = await _runJudge(
      JudgeRequest(
        problemSlug: problemSlug,
        language: 'python',
        sourceCode: draft,
        mode: mode,
        selectedTests: cases.map((test) => test.id).toList(),
      ),
      cases,
    );
    judging = false;
    if (problem.slug != problemSlug) {
      notifyListeners();
      return;
    }
    judgeResult = result;
    judgeMode = mode;
    judgeAvailable = result.status != JudgeStatus.unavailable;
    final previous = state.testHistory[problemSlug] ?? const <String>[];
    state = state.copyWith(
      settings: {
        ...state.settings,
        _resultKey: {...result.toJson(), 'mode': mode.name},
      },
      updatedAtUtc: _touch('settings'),
      testHistory: {
        ...state.testHistory,
        problemSlug: [
          ...previous.skip(previous.length > 99 ? previous.length - 99 : 0),
          '${result.status.name}:${result.passedTests}/${result.totalTests}',
        ],
      },
    );
    _recordJudgeTelemetry(submit: submit, result: result);
    if (submit && result.status == JudgeStatus.passed) {
      markSolved();
      await _ensureReviewCard(problemSlug);
    }
    _save();
    notifyListeners();
  }

  void revealNextHint() {
    final next = revealedHintLevels.length + 1;
    if (next > problem.hints.length || next > 3) return;
    final attempt = activeReviewAttempt;
    if (attempt != null && attempt.problemSlug == problem.slug) {
      _replaceAttempt(
        attempt.copyWith(
          hintsUsed: [...attempt.hintsUsed, next],
          updatedAtUtc: now().toUtc(),
        ),
      );
    } else {
      _practiceHints[problem.slug] = [...revealedHintLevels, next];
      notifyListeners();
    }
  }

  ComplexityComparison recordComplexityAnswers(
    String timeComplexity,
    String spaceComplexity,
  ) {
    final comparison = compareComplexity(
      timeComplexity,
      problem.expectedTimeComplexity,
      spaceComplexity,
      problem.expectedSpaceComplexity,
    );
    final attempt = activeReviewAttempt;
    if (attempt != null && attempt.problemSlug == problem.slug) {
      _replaceAttempt(
        attempt.copyWith(
          timeComplexity: timeComplexity,
          spaceComplexity: spaceComplexity,
          updatedAtUtc: now().toUtc(),
        ),
      );
    }
    return comparison;
  }

  void saveCustomTest({
    String? id,
    required String name,
    required Map<String, Object?> input,
  }) {
    final instant = now().toUtc();
    final existing = id == null
        ? null
        : customTests.where((item) => item.id == id).firstOrNull;
    final value = existing == null
        ? CustomTestCase.create(
            id: 'custom-${problem.slug}-${instant.microsecondsSinceEpoch}',
            problemSlug: problem.slug,
            name: name,
            input: input,
            nowUtc: instant,
          )
        : existing.copyWith(name: name, input: input, updatedAtUtc: instant);
    final values = _customRepository.save(customTests, value);
    _setCustomTests(values);
  }

  void deleteCustomTest(String id) =>
      _setCustomTests(_customRepository.delete(customTests, id));

  void duplicateCustomTest(String id) => _setCustomTests(
    _customRepository.duplicate(customTests, id, nowUtc: now().toUtc()),
  );

  void toggleCustomTest(String id, bool enabled) => _setCustomTests(
    _customRepository.toggle(customTests, id, enabled, nowUtc: now().toUtc()),
  );

  void reorderCustomTests(int oldIndex, int newIndex) => _setCustomTests(
    _customRepository.reorder(customTests, oldIndex, newIndex),
  );

  Future<void> runCustomTests({CustomTestCase? selected}) async {
    final values = selected == null
        ? customTests.where((item) => item.enabled).toList()
        : [selected];
    if (values.isEmpty || judging) return;
    judging = true;
    customJudgeResult = null;
    notifyListeners();
    final inputs = [
      for (final value in values)
        JudgeTestInput(id: value.id, values: value.input),
    ];
    customJudgeResult = await _runJudge(
      JudgeRequest(
        problemSlug: problem.slug,
        language: 'python',
        sourceCode: draft,
        selectedTests: inputs.map((item) => item.id).toList(),
      ),
      inputs,
    );
    judging = false;
    final attempt = activeReviewAttempt;
    if (attempt != null) {
      _replaceAttempt(
        attempt.copyWith(
          customTestsUsed: attempt.customTestsUsed + values.length,
          updatedAtUtc: now().toUtc(),
        ),
        notify: false,
      );
    }
    _changed();
  }

  LocalCustomTestRepository get _customRepository =>
      LocalCustomTestRepository(requiredFields: problem.inputFieldTypes);

  void _setCustomTests(List<CustomTestCase> values) {
    state = state.copyWith(
      customTests: {...state.customTests, problem.slug: values},
    );
    _changed();
  }

  Future<void> startReview(Problem value) async {
    selectProblem(value);
    await _ensureReviewCard(value.slug);
    final instant = now().toUtc();
    final id = 'attempt-${value.slug}-${instant.microsecondsSinceEpoch}';
    final attempt = ReviewAttempt.start(
      id: id,
      problemSlug: value.slug,
      startedAtUtc: instant,
      isFsrsReview: true,
      dueDateBeforeUtc: state.reviewRecords[value.slug]?.nextDueUtc,
      platform: platformName,
    );
    state = state.copyWith(
      reviewAttempts: {...state.reviewAttempts, id: attempt},
      activeReviewAttemptId: id,
    );
    _changed();
  }

  void toggleReviewPause() {
    final attempt = activeReviewAttempt;
    if (attempt == null) return;
    final timer = ReviewTimer.fromJson(attempt.timer);
    if (timer.paused) {
      timer.resume(now().toUtc());
    } else {
      timer.pause(now().toUtc());
    }
    _replaceAttempt(
      attempt.copyWith(timer: timer.toJson(), updatedAtUtc: now()),
    );
  }

  void abandonReview() {
    final attempt = activeReviewAttempt;
    if (attempt == null) return;
    final instant = now().toUtc();
    final timer = ReviewTimer.fromJson(attempt.timer)..pause(instant);
    _replaceAttempt(
      attempt
          .finish(
            finishedAtUtc: instant,
            elapsedMilliseconds: timer.elapsedAt(instant),
            abandoned: true,
          )
          .copyWith(timer: timer.toJson()),
      clearActive: true,
    );
  }

  Future<ReviewScheduleResult?> rateActiveReview(ReviewRating rating) async {
    final attempt = activeReviewAttempt;
    final record = attempt == null
        ? null
        : state.reviewRecords[attempt.problemSlug];
    if (attempt == null || record == null) return null;
    final instant = now().toUtc();
    final timer = ReviewTimer.fromJson(attempt.timer)..pause(instant);
    final scheduled = await reviewScheduler.rate(
      record,
      rating,
      reviewedAtUtc: instant,
      reviewDurationMs: timer.elapsedAt(instant),
    );
    final finished = attempt
        .finish(
          finishedAtUtc: instant,
          elapsedMilliseconds: timer.elapsedAt(instant),
        )
        .copyWith(
          fsrsRating: rating,
          dueDateAfterUtc: scheduled.record.nextDueUtc,
          timer: timer.toJson(),
        );
    state = state.copyWith(
      reviewRecords: {
        ...state.reviewRecords,
        record.problemSlug: scheduled.record,
      },
      reviewAttempts: {...state.reviewAttempts, finished.id: finished},
      activeReviewAttemptId: null,
    );
    _changed();
    return scheduled;
  }

  Future<Map<ReviewRating, Duration>> previewReviewIntervals() async {
    final attempt = activeReviewAttempt;
    final record = attempt == null
        ? null
        : state.reviewRecords[attempt.problemSlug];
    if (record == null) return const {};
    final instant = now().toUtc();
    return {
      for (final rating in ReviewRating.values)
        rating: (await reviewScheduler.rate(
          record,
          rating,
          reviewedAtUtc: instant,
        )).nextInterval,
    };
  }

  void postponeReview(
    ReviewRecord record, {
    Duration by = const Duration(days: 1),
  }) {
    final due = now().toUtc().add(by);
    final card = {...record.card, 'due': due.toIso8601String()};
    state = state.copyWith(
      reviewRecords: {
        ...state.reviewRecords,
        record.problemSlug: record.copyWith(
          card: card,
          nextDueUtc: due,
          updatedAtUtc: now().toUtc(),
        ),
      },
    );
    _changed();
  }

  void updateReviewSettings({
    double? desiredRetention,
    int? easyMinutes,
    int? mediumMinutes,
    int? hardMinutes,
  }) {
    if (desiredRetention != null &&
        (desiredRetention < 0.70 || desiredRetention > 0.99)) {
      throw ArgumentError.value(desiredRetention, 'desiredRetention');
    }
    for (final value in [easyMinutes, mediumMinutes, hardMinutes]) {
      if (value != null && (value < 1 || value > 240)) {
        throw ArgumentError.value(value, 'review target minutes');
      }
    }
    final settings = {...state.settings};
    if (desiredRetention != null) {
      settings['desiredRetention'] = desiredRetention;
      reviewScheduler = FsrsSchedulerService(
        desiredRetention: desiredRetention,
      );
    }
    if (easyMinutes != null) settings['reviewTargeteasyMinutes'] = easyMinutes;
    if (mediumMinutes != null) {
      settings['reviewTargetmediumMinutes'] = mediumMinutes;
    }
    if (hardMinutes != null) settings['reviewTargethardMinutes'] = hardMinutes;
    state = state.copyWith(
      settings: settings,
      updatedAtUtc: _touch('settings'),
    );
    _changed();
  }

  Future<void> _ensureReviewCard(String slug) async {
    if (state.reviewRecords.containsKey(slug)) return;
    final record = await reviewScheduler.createCard(
      slug,
      nowUtc: now().toUtc(),
    );
    state = state.copyWith(
      reviewRecords: {...state.reviewRecords, slug: record},
    );
  }

  void _recordJudgeTelemetry({
    required bool submit,
    required JudgeResult result,
  }) {
    final attempt = activeReviewAttempt;
    if (attempt == null) return;
    _replaceAttempt(
      attempt.copyWith(
        runTestCount: attempt.runTestCount + (submit ? 0 : 1),
        submitCount: attempt.submitCount + (submit ? 1 : 0),
        passedTests: result.passedTests,
        totalTests: result.totalTests,
        successful: submit && result.status == JudgeStatus.passed
            ? true
            : attempt.successful,
        finalSubmissionResult: submit
            ? result.status.name
            : attempt.finalSubmissionResult,
        updatedAtUtc: now().toUtc(),
      ),
      notify: false,
    );
  }

  void _replaceAttempt(
    ReviewAttempt attempt, {
    bool clearActive = false,
    bool notify = true,
  }) {
    state = state.copyWith(
      reviewAttempts: {...state.reviewAttempts, attempt.id: attempt},
      activeReviewAttemptId: clearActive ? null : state.activeReviewAttemptId,
    );
    if (notify) _changed();
  }

  Future<void> addMaterial() async {
    final store = materialStore;
    if (store == null || importingMaterial) return;
    importingMaterial = true;
    materialError = null;
    notifyListeners();
    try {
      final material = await store.importForProblem(problem.slug);
      if (material == null) return;
      final values = <LearningMaterial>[
        ...(state.materials[problem.slug] ?? const <LearningMaterial>[]),
        material,
      ];
      state = state.copyWith(
        materials: {...state.materials, problem.slug: values},
      );
      notifyListeners();
      _save();
      await flush();
    } on Object catch (error) {
      materialError = 'Material import failed: $error';
    } finally {
      importingMaterial = false;
      notifyListeners();
    }
  }

  Future<void> replaceMaterial(LearningMaterial old) async {
    final store = materialStore;
    if (store == null || importingMaterial) return;
    importingMaterial = true;
    materialError = null;
    notifyListeners();
    try {
      final replacement = await store.importForProblem(
        problem.slug,
        replacing: old,
      );
      if (replacement == null) return;
      final values = <LearningMaterial>[
        for (final item
            in state.materials[problem.slug] ?? const <LearningMaterial>[])
          if (item.id == old.id) replacement else item,
      ];
      state = state.copyWith(
        materials: {...state.materials, problem.slug: values},
      );
      notifyListeners();
      _save();
      await flush();
      await store.delete(old, problem.slug);
    } on Object catch (error) {
      materialError = 'Material replacement failed: $error';
    } finally {
      importingMaterial = false;
      notifyListeners();
    }
  }

  Future<void> removeMaterial(LearningMaterial material) async {
    final store = materialStore;
    if (store == null || importingMaterial) return;
    importingMaterial = true;
    materialError = null;
    notifyListeners();
    try {
      final values = <LearningMaterial>[
        for (final item
            in state.materials[problem.slug] ?? const <LearningMaterial>[])
          if (item.id != material.id) item,
      ];
      state = state.copyWith(
        materials: {...state.materials, problem.slug: values},
      );
      notifyListeners();
      _save();
      await flush();
      await store.delete(material, problem.slug);
    } on Object catch (error) {
      materialError = 'Material removal failed: $error';
    } finally {
      importingMaterial = false;
      notifyListeners();
    }
  }

  Future<void> openMaterial(LearningMaterial material) async {
    materialError = await materialOpener?.call(material);
    notifyListeners();
  }

  void toggleFocus() {
    state = state.copyWith(focusMode: !state.focusMode);
    _changed();
  }

  void toggleTimer() {
    _timerPaused = !_timerPaused;
    _save();
    notifyListeners();
  }

  void setCompactIndex(int value) {
    compactIndex = value;
    notifyListeners();
  }

  Future<void> importProgress(List<int> bytes, ImportMode mode) async {
    final service = progressArchiveService;
    if (service == null) {
      throw StateError('Progress portability is unavailable');
    }
    state = await service.apply(
      bytes,
      current: state,
      mode: mode,
      persist: onSave,
    );
    final selected = problems.where(
      (value) => value.slug == state.selectedProblemSlug,
    );
    if (selected.isNotEmpty) problem = selected.first;
    notifyListeners();
  }

  void selectProblem(Problem value) {
    problem = value;
    _restoreJudgeResult();
    state = state.copyWith(
      selectedProblemSlug: value.slug,
      progress: {
        ...state.progress,
        if (state.progress[value.slug] != 'solved') value.slug: 'attempted',
      },
    );
    _changed();
  }

  void selectAdjacent(int offset) {
    final index = problems.indexWhere((value) => value.slug == problem.slug);
    if (index < 0) return;
    selectProblem(problems[(index + offset) % problems.length]);
  }

  void updateWorkspaceSettings(Map<String, Object?> values) {
    state = state.copyWith(
      settings: {...state.settings, ...values},
      updatedAtUtc: _touch('settings'),
    );
    _changed();
  }

  void updateDraft(String value) {
    state = state.copyWith(
      drafts: {...state.drafts, '${problem.slug}:python': value},
      updatedAtUtc: _touch('draft:${problem.slug}:python'),
    );
    _save();
  }

  void updateNotes(String value) {
    state = state.copyWith(
      notes: {...state.notes, problem.slug: value},
      updatedAtUtc: _touch('note:${problem.slug}'),
    );
    _save();
  }

  void markSolved() {
    state = state.copyWith(
      progress: {...state.progress, problem.slug: 'solved'},
    );
    _changed();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  Map<String, String> _touch(String key) => {
    ...state.updatedAtUtc,
    key: now().toUtc().toIso8601String(),
  };

  void _save() {
    final save = onSave;
    if (save == null) return;
    final snapshot = state;
    _pendingSave = _pendingSave
        .then((_) async {
          await save(snapshot);
          final hadError = persistenceError != null;
          persistenceError = null;
          if (hadError && !_disposed) notifyListeners();
        })
        .catchError((Object error) {
          persistenceError = 'Could not save local progress: $error';
          if (!_disposed) notifyListeners();
        });
  }

  Future<void> flush() => _pendingSave;

  @override
  void dispose() {
    _timer.cancel();
    _disposed = true;
    super.dispose();
  }
}
