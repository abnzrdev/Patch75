List<String> coachPlan({
  required String plan,
  required List<String> steps,
  String question = '',
  String? example,
}) {
  final reasoning = [plan, ...steps].join(' ').trim().toLowerCase();
  final request = question.toLowerCase();
  if (reasoning.isEmpty) {
    return [
      'Write one step in your own words. What do you need to determine first?',
    ];
  }
  return [
    if (RegExp(r'complexity|runtime|memory|space').hasMatch(request))
      'Count how many times your most expensive operation runs as the input grows. Then count what you keep in memory.',
    if (!RegExp(r'\b(return|output|result)\b').hasMatch(reasoning))
      'Name the value you return and the condition under which you return it.',
    if (!RegExp(
      r'\b(edge|empty|duplicate|equal|boundary|minimum)\b',
    ).hasMatch(reasoning))
      'Pick a boundary or repeated-value case allowed by the constraints and trace it through each step.',
    if (example != null)
      'Trace your own steps on $example. Write down what changes, what stays true, and where the plan stops.',
    if (example == null)
      'Trace a small allowed input. Record the state before and after each step and check it against the expected result.',
  ];
}
