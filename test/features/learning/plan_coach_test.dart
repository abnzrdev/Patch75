import 'package:flutter_test/flutter_test.dart';
import 'package:offline_leetcode_trainer/features/learning/plan_coach.dart';

void main() {
  test('offline coaching focuses on gaps without claiming correctness', () {
    expect(coachPlan(plan: '', steps: []).first, contains('Write'));
    final feedback = coachPlan(
      plan: 'Walk through each item and remember its index.',
      steps: [],
      question: 'How do I estimate complexity?',
      example: '[3, 3]',
    );
    expect(feedback.first, contains('Count'));
    expect(feedback.any((item) => item.contains('[3, 3]')), isTrue);
    expect(feedback.any((item) => item.contains('return')), isTrue);
  });
}
