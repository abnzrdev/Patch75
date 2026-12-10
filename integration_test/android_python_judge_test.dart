import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:offline_leetcode_trainer/features/judge/judge_models.dart';
import 'package:offline_leetcode_trainer/features/judge/judge_service.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('embedded Android Python passes, fails, and times out', (
    tester,
  ) async {
    const service = AndroidPythonJudgeService();
    expect(await service.isAvailable(), isTrue);
    const tests = [
      JudgeTestInput.verified(
        id: 'sample-1',
        expected: [1, 2],
        values: {
          'arguments': [
            [8, 3, 11, 6],
            14,
          ],
        },
      ),
    ];

    final passing = await service.run(
      const JudgeRequest(
        problemSlug: 'two-sum',
        language: 'python',
        sourceCode: '''
def solve(data):
    nums, target = data["arguments"]
    seen = {}
    for index, value in enumerate(nums):
        if target - value in seen:
            return [seen[target - value], index]
        seen[value] = index
    return []
''',
        selectedTests: ['sample-1'],
      ),
      tests,
    );
    expect(passing.status, JudgeStatus.passed);

    final failing = await service.run(
      const JudgeRequest(
        problemSlug: 'two-sum',
        language: 'python',
        sourceCode: 'def solve(data): return []',
        selectedTests: ['sample-1'],
      ),
      tests,
    );
    expect(failing.status, JudgeStatus.failed);

    final timeout = await service.run(
      const JudgeRequest(
        problemSlug: 'two-sum',
        language: 'python',
        sourceCode: 'def solve(data):\n    while True: pass',
        selectedTests: ['sample-1'],
      ),
      tests,
    );
    expect(timeout.status, JudgeStatus.timeout);
    expect(timeout.executionTimeMs, 7000);
    expect(timeout.stderr, 'Time Limit Exceeded');

    final recovered = await service.run(
      const JudgeRequest(
        problemSlug: 'two-sum',
        language: 'python',
        sourceCode: 'def solve(data): return [1, 2]',
        mode: JudgeMode.submit,
        selectedTests: ['sample-1'],
      ),
      tests,
    );
    expect(recovered.status, JudgeStatus.passed);
    expect(recovered.passedTests, 1);
  });
}
