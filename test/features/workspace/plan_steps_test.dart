import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_leetcode_trainer/features/workspace/plan_steps.dart';

void main() {
  testWidgets('learner can add, edit, split, reorder and link steps', (
    tester,
  ) async {
    var steps = <String>[];
    String? linked;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => PlanSteps(
                steps: steps,
                onChanged: (value) => steps = value,
                onCopyToCode: (value) => linked = value,
              ),
            ),
            child: const Text('Open steps'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open steps'));
    await tester.pumpAndSettle();

    Future<void> save(String value) async {
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), value);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Add step'));
    await save('Read the input');
    await tester.tap(find.text('Read the input'));
    await save('Read the array');
    await tester.tap(find.byTooltip('Step 1 actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add substep'));
    await save('Record its length');
    expect(steps, ['Read the array', '  Record its length']);

    await tester.tap(find.text('Add step'));
    await save('Trace an example');
    await tester.tap(find.byTooltip('Step 3 actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move up'));
    await tester.pumpAndSettle();
    expect(steps, [
      'Trace an example',
      'Read the array',
      '  Record its length',
    ]);
    await tester.tap(find.byTooltip('Step 1 actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add comment to Python'));
    await tester.pumpAndSettle();
    expect(linked, 'Trace an example');
  });
}
