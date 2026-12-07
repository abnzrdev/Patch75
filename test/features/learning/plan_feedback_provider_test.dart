import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:offline_leetcode_trainer/features/learning/plan_feedback_provider.dart';

void main() {
  test('proxy accepts a bounded prompt response', () async {
    final provider = ProxyPlanFeedback(
      Uri.parse('http://127.0.0.1:8788/feedback'),
      client: MockClient((request) async {
        expect(request.body, '{"plan":"Trace an example"}');
        return http.Response('{"prompts":["What changes at each step?"]}', 200);
      }),
    );
    expect(await provider.check({'plan': 'Trace an example'}), [
      'What changes at each step?',
    ]);
  });

  test('proxy rejects invalid feedback and upstream errors', () async {
    for (final fixture in [
      http.Response('{"prompts":[42]}', 200),
      http.Response('{"prompts":[]}', 200),
      http.Response('unavailable', 502),
    ]) {
      final provider = ProxyPlanFeedback(
        Uri.parse('http://127.0.0.1:8788/feedback'),
        client: MockClient((_) async => fixture),
      );
      await expectLater(provider.check({}), throwsFormatException);
    }
  });
}
