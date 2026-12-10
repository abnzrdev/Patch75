import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_leetcode_trainer/app/app_controller.dart';
import 'package:offline_leetcode_trainer/app/offline_trainer_app.dart';
import 'package:offline_leetcode_trainer/core/storage/app_state.dart';
import 'package:offline_leetcode_trainer/features/judge/judge_models.dart';
import 'package:offline_leetcode_trainer/features/judge/judge_service.dart';
import 'package:offline_leetcode_trainer/features/problems/problem_repository.dart';

void main() {
  testWidgets('problem divider resizes, persists and restores', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final problems = await tester.runAsync(
      () => AssetProblemRepository(rootBundle).loadAll(),
    );
    final controller = AppController(
      problem: problems!.first,
      state: const AppState(),
    );
    await tester.pumpWidget(OfflineTrainerApp(controller: controller));

    final pane = find.byKey(const Key('problem-pane'));
    final divider = find.byKey(const Key('resize-problem'));
    final initialWidth = tester.getSize(pane).width;
    await tester.drag(divider, const Offset(75, 0));
    await tester.pump();
    final draggedWidth = tester.getSize(pane).width;
    expect(draggedWidth, greaterThan(initialWidth));
    expect(controller.state.settings['workspace.problemWidth'], draggedWidth);

    await tester.tap(divider);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(tester.getSize(pane).width, greaterThan(draggedWidth));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(pane, findsNothing);
    await tester.tap(find.byTooltip('Show problem'));
    await tester.pump();
    expect(pane, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
  testWidgets('reasoning, theme, sidebar and editor height survive reopening', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final problems = (await tester.runAsync(
      () => AssetProblemRepository(rootBundle).loadAll(),
    ))!;
    final problem = problems.singleWhere((item) => item.slug == 'two-sum');
    var saved = const AppState();
    final controller = AppController(
      problem: problem,
      state: saved,
      onSave: (state) async {
        saved = AppState.fromJson(
          jsonDecode(jsonEncode(state.toJson())) as Map<String, Object?>,
        );
      },
    );
    await tester.pumpWidget(OfflineTrainerApp(controller: controller));
    final plan = find.byKey(const ValueKey('learning.two-sum.plan'));
    await tester.enterText(
      plan,
      'Trace the saved indices for the duplicate case.',
    );
    await tester.tap(find.text('Check my plan'));
    await tester.pump();
    expect(find.textContaining('condition under which'), findsOneWidget);

    final editor = find.byKey(const Key('editor-pane'));
    final initial = tester.getSize(editor).height;
    await tester.drag(
      find.byKey(const Key('resize-plan')),
      const Offset(0, -85),
    );
    await tester.pump();
    expect(tester.getSize(editor).height, greaterThan(initial));
    final changedHeight = tester.getSize(editor).height;

    await tester.tap(find.byTooltip('Hide guidance'));
    await tester.pump();
    expect(find.byKey(const Key('right-pane')), findsNothing);
    expect(find.text('Plan'), findsNothing);
    expect(find.text('Implement'), findsNothing);
    expect(find.text('Reflect'), findsNothing);
    await tester.tap(find.byTooltip('Toggle navigation sidebar'));
    await tester.pumpAndSettle();
    expect(find.text('Workspace'), findsOneWidget);
    await tester.tap(find.byTooltip('Theme'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark theme'));
    await tester.pumpAndSettle();
    await controller.flush();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      OfflineTrainerApp(
        controller: AppController(problem: problem, state: saved),
      ),
    );
    expect(find.text('Workspace'), findsOneWidget);
    expect(find.byKey(const Key('right-pane')), findsNothing);
    expect(Theme.of(tester.element(editor)).brightness, Brightness.dark);
    expect(
      find.text('Trace the saved indices for the duplicate case.'),
      findsOneWidget,
    );
    expect(tester.getSize(editor).height, changedHeight);
  });
  testWidgets('offline guidance and reflection follow the active problem', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final problems = (await tester.runAsync(
      () => AssetProblemRepository(rootBundle).loadAll(),
    ))!;
    final problem = problems.singleWhere((item) => item.slug == 'two-sum');
    final controller = AppController(
      problem: problem,
      problems: problems,
      state: const AppState(),
      judgeService: _PassingWorkspaceJudge(),
    )..judgeAvailable = true;
    await tester.pumpWidget(OfflineTrainerApp(controller: controller));
    await tester.tap(find.text('Check my plan'));
    await tester.pump();
    expect(
      find.textContaining('Write one step in your own words'),
      findsOneWidget,
    );
    await tester.tap(find.text('Reveal a small clue'));
    await tester.pumpAndSettle();
    expect(find.text('Predefined hint 1'), findsOneWidget);
    await tester.tap(find.text('Reveal a stronger hint'));
    await tester.pumpAndSettle();
    expect(find.text('Predefined hint 2'), findsOneWidget);

    await tester.tap(find.text('Next →'));
    await tester.pumpAndSettle();
    expect(controller.problem.slug, isNot(problem.slug));
    expect(find.text('Reveal a small clue'), findsOneWidget);
    await tester.tap(find.text('← Prev'));
    await tester.pumpAndSettle();
    expect(controller.problem.slug, problem.slug);

    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Reflect on your solution'),
      ),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('learning.two-sum.reflection')),
      'Two different pairs can meet the target.',
    );
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(
      controller.state.settings['learning.two-sum.reflection'],
      'Two different pairs can meet the target.',
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}

class _PassingWorkspaceJudge implements JudgeService {
  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<JudgeResult> run(
    JudgeRequest request,
    List<JudgeTestInput> tests,
  ) async => JudgeResult(
    status: JudgeStatus.passed,
    stdout: '',
    stderr: '',
    executionTimeMs: 3,
    memoryUsageBytes: null,
    passedTests: tests.length,
    totalTests: tests.length,
    testResults: const [],
  );
}
