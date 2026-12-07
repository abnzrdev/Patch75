import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_leetcode_trainer/app/app_controller.dart';
import 'package:offline_leetcode_trainer/app/offline_trainer_app.dart';
import 'package:offline_leetcode_trainer/core/storage/app_state.dart';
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
  testWidgets('plan, reflection and editor height survive reopening', (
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
    await tester.tap(find.text('Reflect'));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('learning.two-sum.reflection')),
      'The repeated-value case needs two distinct positions.',
    );
    await controller.flush();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      OfflineTrainerApp(
        controller: AppController(problem: problem, state: saved),
      ),
    );
    expect(
      find.text('The repeated-value case needs two distinct positions.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('right-pane')), findsNothing);
    await tester.tap(find.text('Implement'));
    await tester.pump();
    expect(
      find.text('Trace the saved indices for the duplicate case.'),
      findsOneWidget,
    );
    expect(tester.getSize(editor).height, changedHeight);
  });
}
