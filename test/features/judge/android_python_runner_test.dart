import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'Android scratch mode exposes print without changing test mode',
    () async {
      final scratch = await _run({
        'problemSlug': 'two-sum',
        'language': 'python',
        'mode': 'scratch',
        'sourceCode': 'print("hello")',
        'tests': [],
      });
      final tests = await _run({
        'problemSlug': 'two-sum',
        'language': 'python',
        'mode': 'tests',
        'sourceCode': 'print("debug")\ndef solve(data): return [0, 1]',
        'tests': [
          {
            'id': 'sample-1',
            'input': {
              'arguments': [
                [8, 6],
                14,
              ],
            },
            'expected': [0, 1],
          },
        ],
      });

      expect(scratch['status'], 'passed');
      expect(scratch['stdout'], 'hello\n');
      expect(tests['status'], 'error');
      expect(tests['stderr'], contains("name 'print' is not defined"));
    },
  );

  test('compares solve(data) against original exercise cases', () async {
    const solutions = {
      'two-sum': [
        """
def solve(data):
    values, target = data["arguments"]
    for left in range(len(values)):
        for right in range(left + 1, len(values)):
            if values[left] + values[right] == target:
                return [left, right]
    return []
""",
        """
def solve(data):
    values, target = data["arguments"]
    future = {}
    pair = []
    for i in range(len(values) - 1, -1, -1):
        complement = target - values[i]
        if complement in future:
            pair = [i, future[complement]]
        future[values[i]] = i
    return pair
""",
      ],
      'maximum-subarray': [
        """
def solve(data):
    values = data["value"]
    best = current = values[0]
    for value in values[1:]:
        current = max(value, current + value)
        best = max(best, current)
    return best
""",
      ],
      'valid-parentheses': [
        """
def solve(data):
    stack = []
    pairs = {")": "(", "]": "[", "}": "{"}
    for char in data["value"]:
        if char in "([{":
            stack.append(char)
        elif not stack or stack.pop() != pairs[char]:
            return False
    return not stack
""",
      ],
    };
    for (final entry in solutions.entries) {
      final fixture =
          jsonDecode(
                File(
                  'assets/data/problems/${entry.key}.json',
                ).readAsStringSync(),
              )
              as Map;
      final cases = fixture['testCases'] as List;
      for (final source in entry.value) {
        final result = await _run({
          'problemSlug': entry.key,
          'language': 'python',
          'mode': 'submit',
          'sourceCode': source,
          'tests': cases,
        });
        expect(result['status'], 'passed', reason: '${entry.key}: $result');
        expect(result['passedTests'], cases.length);
      }
    }
  });

  test('reports wrong answers, syntax errors, and runtime errors', () async {
    for (final (source, status, detail) in [
      ('def solve(data): return 1', 'failed', ''),
      ('def solve(', 'error', 'SyntaxError'),
      ('def solve(data): return 1 / 0', 'error', 'ZeroDivisionError'),
      ('', 'error', 'Define a callable solve(data)'),
    ]) {
      final result = await _run({
        'problemSlug': 'valid-parentheses',
        'language': 'python',
        'mode': 'submit',
        'sourceCode': source,
        'tests': [
          {
            'id': 'nested',
            'input': {'value': '()'},
            'expected': true,
          },
        ],
      });
      expect(result['status'], status);
      expect(result['stderr'], contains(detail));
    }
  });
}

Future<Map<String, Object?>> _run(Map<String, Object?> payload) async {
  final result = await Process.run(
    Platform.environment['PATCH75_TEST_PYTHON'] ?? 'python3',
    [
      '-B',
      '-c',
      '''
import json, sys
sys.path.insert(0, "android/app/src/main/python")
import judge_runner
print(judge_runner.run(${jsonEncode(jsonEncode(payload))}))
''',
    ],
  );
  expect(result.exitCode, 0, reason: result.stderr as String);
  return Map<String, Object?>.from(jsonDecode(result.stdout as String) as Map);
}
