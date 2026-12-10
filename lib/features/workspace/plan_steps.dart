import 'package:flutter/material.dart';

class PlanSteps extends StatefulWidget {
  const PlanSteps({
    required this.steps,
    required this.onChanged,
    required this.onCopyToCode,
    super.key,
  });

  final List<String> steps;
  final ValueChanged<List<String>> onChanged;
  final ValueChanged<String> onCopyToCode;

  @override
  State<PlanSteps> createState() => _PlanStepsState();
}

class _PlanStepsState extends State<PlanSteps> {
  late final _steps = [...widget.steps];

  void _change(VoidCallback edit) {
    setState(edit);
    widget.onChanged(List.of(_steps));
  }

  int _indent(int index) =>
      _steps[index].length - _steps[index].trimLeft().length;

  int _end(int index) {
    final indent = _indent(index);
    var end = index + 1;
    while (end < _steps.length && _indent(end) > indent) {
      end++;
    }
    return end;
  }

  int? _previousSibling(int index) {
    final indent = _indent(index);
    for (var previous = index - 1; previous >= 0; previous--) {
      final depth = _indent(previous);
      if (depth == indent) return previous;
      if (depth < indent) break;
    }
    return null;
  }

  void _move(int index, int target) {
    _change(() {
      final end = _end(index);
      final group = _steps.sublist(index, end);
      _steps.removeRange(index, end);
      _steps.insertAll(target > index ? target - group.length : target, group);
    });
  }

  void _remove(int index) {
    _change(() {
      final end = _end(index);
      for (var child = index + 1; child < end; child++) {
        _steps[child] = _steps[child].substring(2);
      }
      _steps.removeAt(index);
    });
  }

  Future<void> _edit({int? index, bool decompose = false}) async {
    var text = index == null || decompose ? '' : _steps[index].trim();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          decompose
              ? 'Add a substep'
              : index == null
              ? 'Add a step'
              : 'Edit step',
        ),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLines: 3,
          maxLength: 600,
          decoration: const InputDecoration(
            labelText: 'What will this step do?',
          ),
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || value == null || value.isEmpty) return;
    _change(() {
      if (decompose) {
        final indent = _indent(index!);
        _steps.insert(_end(index), '${' ' * (indent + 2)}$value');
      } else if (index == null) {
        _steps.add(value);
      } else {
        final original = _steps[index];
        _steps[index] =
            '${' ' * (original.length - original.trimLeft().length)}$value';
      }
    });
  }

  @override
  Widget build(BuildContext context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('My steps', style: Theme.of(context).textTheme.titleLarge),
            Expanded(
              child: ListView(
                children: [
                  if (_steps.isEmpty)
                    const ListTile(
                      title: Text('Add the first action in your plan.'),
                    ),
                  for (final (index, step) in _steps.indexed)
                    ListTile(
                      leading: Text('${index + 1}'),
                      title: Text(
                        step.startsWith(' ') ? '↳ ${step.trimLeft()}' : step,
                      ),
                      onTap: () => _edit(index: index),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Step ${index + 1} actions',
                        onSelected: (action) {
                          switch (action) {
                            case 'split':
                              _edit(index: index, decompose: true);
                            case 'up':
                              _move(index, _previousSibling(index)!);
                            case 'down':
                              _move(index, _end(_end(index)));
                            case 'code':
                              widget.onCopyToCode(step);
                              Navigator.pop(context);
                            case 'remove':
                              _remove(index);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'split',
                            child: Text('Add substep'),
                          ),
                          if (_previousSibling(index) != null)
                            const PopupMenuItem(
                              value: 'up',
                              child: Text('Move up'),
                            ),
                          if (_end(index) < _steps.length &&
                              _indent(_end(index)) == _indent(index))
                            const PopupMenuItem(
                              value: 'down',
                              child: Text('Move down'),
                            ),
                          const PopupMenuItem(
                            value: 'code',
                            child: Text('Add comment to Python'),
                          ),
                          const PopupMenuItem(
                            value: 'remove',
                            child: Text('Remove'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _edit,
                  child: const Text('Add step'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
