import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../../app/app_controller.dart';
import '../../core/design/olt_design.dart';
import '../judge/judge_models.dart';
import '../learning/learning_tools_panel.dart';
import '../learning/plan_coach.dart';
import '../learning/plan_feedback_provider.dart';
import '../problems/problem.dart';
import '../problems/problem_browser.dart';
import '../portability/portability_screen.dart';
import '../review/review_queue_screen.dart';
import '../review/review_summary_sheet.dart';
import 'python_code_theme.dart';
import 'plan_steps.dart';
import 'workspace_divider.dart';

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({required this.controller, super.key});

  final AppController controller;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen>
    with WidgetsBindingObserver {
  late final CodeLineEditingController _code;
  late final TextEditingController _notes;
  late String _loadedSlug;
  final _question = TextEditingController();
  List<String> _feedback = const [];
  bool _checkingHosted = false;
  bool _hostedFeedback = false;
  String? _coachStatus;
  int _coachRequest = 0;
  static const _proxyUrl = String.fromEnvironment('PATCH75_COACH_URL');
  bool _pausedByLifecycle = false;
  bool _reviewPausedByLifecycle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadedSlug = widget.controller.problem.slug;
    widget.controller.addListener(_syncProblem);
    _code = CodeLineEditingController.fromText(widget.controller.draft)
      ..addListener(_saveCode);
    _notes = TextEditingController(text: widget.controller.notes)
      ..addListener(_saveNotes);
  }

  void _saveCode() => widget.controller.updateDraft(_code.text);
  void _saveNotes() => widget.controller.updateNotes(_notes.text);

  void _syncProblem() {
    if (_loadedSlug == widget.controller.problem.slug) return;
    _loadedSlug = widget.controller.problem.slug;
    _question.clear();
    _coachRequest++;
    _checkingHosted = false;
    _hostedFeedback = false;
    _coachStatus = null;
    _feedback = const [];
    _code.text = widget.controller.draft;
    _notes.text = widget.controller.notes;
  }

  Future<void> _openBrowser() => showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: ProblemBrowser(
        problems: widget.controller.problems,
        progress: widget.controller.state.progress,
        onSelected: (problem) async {
          widget.controller.selectProblem(problem);
          await widget.controller.flush();
          if (context.mounted) Navigator.pop(context);
        },
      ),
    ),
  );

  Future<void> _openReviews() => showDialog<void>(
    context: context,
    builder: (context) => Dialog.fullscreen(
      child: ReviewQueueScreen(controller: widget.controller),
    ),
  );

  Future<void> _openPortability() => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => PortabilityScreen(controller: widget.controller),
    ),
  );

  Future<void> _openReviewSummary() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FractionallySizedBox(
      heightFactor: .9,
      child: ReviewSummarySheet(controller: widget.controller),
    ),
  );

  Future<void> _submit() async {
    await widget.controller.runTests(submit: true);
    if (mounted && widget.controller.activeReviewAttempt != null) {
      await _openReviewSummary();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    final review = widget.controller.activeReviewAttempt;
    if (review != null) {
      final paused = review.timer['paused'] as bool? ?? false;
      if (state == AppLifecycleState.resumed && _reviewPausedByLifecycle) {
        _reviewPausedByLifecycle = false;
        widget.controller.toggleReviewPause();
      } else if (state != AppLifecycleState.resumed && !paused) {
        _reviewPausedByLifecycle = true;
        widget.controller.toggleReviewPause();
      }
    }
    if (state == AppLifecycleState.resumed) {
      if (_pausedByLifecycle) {
        _pausedByLifecycle = false;
        widget.controller.toggleTimer();
      }
    } else if (!widget.controller.timerPaused) {
      _pausedByLifecycle = true;
      widget.controller.toggleTimer();
    }
    await widget.controller.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_syncProblem);
    _code
      ..removeListener(_saveCode)
      ..dispose();
    _question.dispose();
    _notes
      ..removeListener(_saveNotes)
      ..dispose();
    widget.controller.flush();
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final compact =
          MediaQuery.sizeOf(context).width < 980 ||
          MediaQuery.sizeOf(context).height < 520;
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _StatusRail(
                controller: widget.controller,
                onBrowse: _openBrowser,
                onReview: _openReviews,
                onPortability: _openPortability,
                onReviewSummary: _openReviewSummary,
              ),
              if (widget.controller.persistenceError case final error?)
                Semantics(
                  liveRegion: true,
                  child: Container(
                    width: double.infinity,
                    color: OltColors.danger,
                    padding: const EdgeInsets.symmetric(
                      horizontal: OltSpace.x2,
                      vertical: OltSpace.x1,
                    ),
                    child: Text(
                      error,
                      key: const Key('persistence-error'),
                      style: microStyle.copyWith(color: OltColors.background),
                    ),
                  ),
                ),
              Expanded(
                child: compact
                    ? _compactBody(widget.controller.compactIndex)
                    : _desktopBody(),
              ),
            ],
          ),
        ),
        bottomNavigationBar: compact
            ? NavigationBar(
                selectedIndex: widget.controller.compactIndex,
                onDestinationSelected: (index) {
                  if (index == 1 &&
                      widget.controller.compactIndex != 1 &&
                      !_settings.containsKey(
                        'learning.${widget.controller.problem.slug}.stage',
                      )) {
                    widget.controller.updateWorkspaceSettings({
                      'learning.${widget.controller.problem.slug}.stage': 1,
                    });
                  }
                  widget.controller.setCompactIndex(index);
                },
                labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.description_outlined),
                    label: 'PROBLEM',
                  ),
                  NavigationDestination(icon: Icon(Icons.code), label: 'CODE'),
                  NavigationDestination(
                    icon: Icon(Icons.fact_check_outlined),
                    label: 'RESULTS',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.attach_file),
                    label: 'GUIDANCE',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.notes),
                    label: 'NOTES',
                  ),
                ],
              )
            : null,
      );
    },
  );

  Map<String, Object?> get _settings => widget.controller.state.settings;

  void _setLayout(String key, Object? value) =>
      widget.controller.updateWorkspaceSettings({'workspace.$key': value});

  Widget _sideButton(String label, IconData icon, VoidCallback onPressed) =>
      IconButton(tooltip: label, icon: Icon(icon), onPressed: onPressed);

  Widget _desktopBody() {
    final focused = widget.controller.state.focusMode;
    final problemOpen =
        !focused && _settings['workspace.problemHidden'] != true;
    final guidanceOpen =
        !focused && _settings['workspace.guidanceHidden'] != true;
    return Padding(
      padding: const EdgeInsets.all(OltSpace.x2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sideBudget = constraints.maxWidth - 96 - 400;
          const minimum = 220.0;
          final leftMax = sideBudget - (guidanceOpen ? minimum : 0);
          final left =
              ((_settings['workspace.problemWidth'] as num?)?.toDouble() ??
                      constraints.maxWidth * .23)
                  .clamp(minimum, leftMax);
          final rightMax = sideBudget - (problemOpen ? left : 0);
          final right =
              ((_settings['workspace.guidanceWidth'] as num?)?.toDouble() ??
                      constraints.maxWidth * .23)
                  .clamp(minimum, rightMax);
          return Column(
            children: [
              if (!focused)
                Row(
                  children: [
                    _sideButton(
                      problemOpen ? 'Hide problem' : 'Show problem',
                      Icons.view_sidebar_outlined,
                      () => _setLayout('problemHidden', problemOpen),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () =>
                          widget.controller.updateWorkspaceSettings({
                            'workspace.problemWidth': null,
                            'workspace.guidanceWidth': null,
                            'workspace.problemHidden': null,
                            'workspace.guidanceHidden': null,
                            'workspace.planHeight': null,
                            'workspace.planHidden': null,
                          }),
                      child: const Text('Reset layout'),
                    ),
                    const Spacer(),
                    _sideButton(
                      guidanceOpen ? 'Hide guidance' : 'Show guidance',
                      Icons.tips_and_updates_outlined,
                      () => _setLayout('guidanceHidden', guidanceOpen),
                    ),
                  ],
                ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (problemOpen) ...[
                      SizedBox(width: left, child: _problemPane()),
                      WorkspaceDivider(
                        key: const Key('resize-problem'),
                        label: 'Resize problem panel',
                        onResize: (delta) => _setLayout(
                          'problemWidth',
                          (left + delta).clamp(minimum, leftMax),
                        ),
                        onToggle: () => _setLayout('problemHidden', true),
                      ),
                    ],
                    Expanded(child: _learningPane(compact: false)),
                    if (guidanceOpen) ...[
                      WorkspaceDivider(
                        key: const Key('resize-guidance'),
                        label: 'Resize guidance panel',
                        onResize: (delta) => _setLayout(
                          'guidanceWidth',
                          (right - delta).clamp(minimum, rightMax),
                        ),
                        onToggle: () => _setLayout('guidanceHidden', true),
                      ),
                      SizedBox(width: right, child: _rightPane()),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String get _learningSession => 'learning.${widget.controller.problem.slug}';

  List<String> get _steps =>
      (_settings['$_learningSession.steps'] as List? ?? const [])
          .whereType<String>()
          .toList();

  Future<void> _openSteps() {
    final key = '$_learningSession.steps';
    return showDialog<void>(
      context: context,
      builder: (_) => PlanSteps(
        steps: _steps,
        onCopyToCode: (step) {
          final comment = step
              .trim()
              .split('\n')
              .map((line) => '# $line')
              .join('\n');
          _code.text = '${_code.text.trimRight()}\n\n$comment\n';
          widget.controller.updateWorkspaceSettings({
            '$_learningSession.stage': 1,
            'workspace.planHidden': false,
          });
        },
        onChanged: (steps) =>
            widget.controller.updateWorkspaceSettings({key: steps}),
      ),
    );
  }

  Widget _learningPane({required bool compact}) {
    if (widget.controller.state.focusMode) return _editorPane();
    final session = _learningSession;
    final storedStage = _settings['$session.stage'];
    final stage = storedStage is int && storedStage >= 0 && storedStage < 3
        ? storedStage
        : 0;
    void save(String field, Object value) =>
        widget.controller.updateWorkspaceSettings({'$session.$field': value});
    final reflection = stage == 2;
    final field = reflection ? 'reflection' : 'plan';
    final writing = OltPanel(
      label: reflection ? 'Reflection' : 'My solution plan',
      child: Padding(
        padding: const EdgeInsets.all(OltSpace.x3),
        child: TextFormField(
          key: ValueKey('$session.$field'),
          initialValue: _settings['$session.$field'] as String? ?? '',
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          decoration: InputDecoration(
            labelText: reflection ? 'Your reflection' : 'Your reasoning',
            alignLabelWithHint: true,
            hintText: reflection
                ? 'What worked? Which case surprised you? Record time and space complexity and the pattern you would reuse.'
                : 'Write the steps you would take before opening the editor.',
          ),
          onChanged: (text) => save(field, text),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Plan')),
              ButtonSegment(value: 1, label: Text('Implement')),
              ButtonSegment(value: 2, label: Text('Reflect')),
            ],
            selected: {stage},
            onSelectionChanged: (value) {
              if (value.single == 0) _setLayout('planHidden', false);
              save('stage', value.single);
            },
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _openSteps,
            icon: const Icon(Icons.format_list_numbered),
            label: Text('My steps (${_steps.length})'),
          ),
        ),
        if (reflection)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _openReviews,
              icon: const Icon(Icons.event_repeat),
              label: const Text('Open review queue'),
            ),
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final hidden = _settings['workspace.planHidden'] == true;
              final contentHeight = constraints.maxHeight;
              if (compact || reflection || contentHeight < 480) {
                return stage == 1 ? _editorPane() : writing;
              }
              if (hidden) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => _setLayout('planHidden', false),
                        child: const Text('Show plan'),
                      ),
                    ),
                    Expanded(child: _editorPane()),
                  ],
                );
              }
              final max = contentHeight - 280;
              final height =
                  ((_settings['workspace.planHeight'] as num?)?.toDouble() ??
                          contentHeight * .48)
                      .clamp(136.0, max);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(height: height, child: writing),
                  WorkspaceDivider(
                    key: const Key('resize-plan'),
                    label: 'Resize plan and editor',
                    vertical: false,
                    onResize: (delta) => _setLayout(
                      'planHeight',
                      (height + delta).clamp(136.0, max),
                    ),
                    onToggle: () => _setLayout('planHidden', true),
                  ),
                  Expanded(child: _editorPane()),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _compactBody(int index) => Padding(
    padding: const EdgeInsets.all(OltSpace.x2),
    child: switch (index) {
      0 => _problemPane(),
      1 => _learningPane(compact: true),
      2 => _resultsPane(),
      3 => _rightPane(),
      _ => _notesPane(),
    },
  );

  Widget _problemPane() => OltPanel(
    panelKey: const Key('problem-pane'),
    label:
        'PROBLEM/${widget.controller.problem.id.toString().padLeft(4, '0')} · '
        'REF/${widget.controller.problem.slug.toUpperCase()} · '
        '${widget.controller.problem.difficulty.toUpperCase()}',
    child: SelectionArea(
      child: ListView(
        key: const Key('problem-scroll'),
        padding: const EdgeInsets.all(OltSpace.x4),
        children: [
          Row(
            children: [
              OltButton(
                label: 'PREV',
                onPressed: () async {
                  widget.controller.selectAdjacent(-1);
                  await widget.controller.flush();
                },
              ),
              const SizedBox(width: OltSpace.x2),
              OltButton(
                label: 'NEXT',
                onPressed: () async {
                  widget.controller.selectAdjacent(1);
                  await widget.controller.flush();
                },
              ),
            ],
          ),
          const SizedBox(height: OltSpace.x4),
          Text(
            key: const Key('problem-title'),
            widget.controller.problem.title,
            style: const TextStyle(
              color: OltColors.foreground,
              fontSize: 30,
              height: 1.1,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.5,
            ),
          ),
          const SizedBox(height: OltSpace.x3),
          Wrap(
            spacing: OltSpace.x2,
            runSpacing: OltSpace.x1,
            children: [
              for (final topic in widget.controller.problem.topics)
                _Tag(topic.toUpperCase()),
            ],
          ),
          const SizedBox(height: OltSpace.x6),
          const Text('DESCRIPTION', style: microStyle),
          const SizedBox(height: OltSpace.x2),
          _InlineCodeText(
            key: const Key('problem-description'),
            text: widget.controller.problem.description,
          ),
          const SizedBox(height: OltSpace.x6),
          for (final (index, example)
              in widget.controller.problem.examples.indexed) ...[
            _ExampleCard(index: index + 1, example: example),
            const SizedBox(height: OltSpace.x4),
          ],
          const Text('CONSTRAINTS', style: microStyle),
          const SizedBox(height: OltSpace.x2),
          Container(
            key: const Key('constraint-list'),
            padding: const EdgeInsets.all(OltSpace.x3),
            decoration: const BoxDecoration(
              color: OltColors.raised,
              border: Border.fromBorderSide(
                BorderSide(color: OltColors.border),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final constraint in widget.controller.problem.constraints)
                  Padding(
                    padding: const EdgeInsets.only(bottom: OltSpace.x2),
                    child: _InlineCodeText(
                      text: '• $constraint',
                      compact: true,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: OltSpace.x4),
        ],
      ),
    ),
  );

  Widget _editorPane() => OltPanel(
    panelKey: const Key('editor-pane'),
    label: 'Python · Local draft',
    child: Column(
      children: [
        Expanded(
          child: CodeEditor(
            key: const Key('code-editor'),
            autofocus: false,
            controller: _code,
            padding: const EdgeInsets.all(OltSpace.x3),
            style: CodeEditorStyle(
              fontFamily: 'monospace',
              fontSize: 15,
              fontHeight: 1.45,
              textColor: OltColors.editorForeground,
              backgroundColor: OltColors.editorBackground,
              cursorColor: OltColors.editorForeground,
              cursorLineColor: OltColors.editorLine,
              codeTheme: pythonCodeTheme,
            ),
            wordWrap: false,
            indicatorBuilder:
                (context, editingController, chunkController, notifier) =>
                    DefaultCodeLineNumber(
                      controller: editingController,
                      notifier: notifier,
                    ),
            leadingDivider: const SizedBox(
              width: 1,
              child: ColoredBox(color: OltColors.border),
            ),
          ),
        ),
        if (widget.controller.judgeResult != null)
          SizedBox(height: 144, child: _resultContent()),
        Container(
          padding: const EdgeInsets.all(OltSpace.x2),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: OltColors.border)),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final actions = [
                OltButton(
                  buttonKey: const Key('run-code'),
                  label: 'RUN CODE',
                  signal: true,
                  onPressed:
                      widget.controller.judgeAvailable &&
                          !widget.controller.judging
                      ? widget.controller.runCode
                      : null,
                ),
                OltButton(
                  label: 'RUN TESTS',
                  onPressed:
                      widget.controller.structuredJudgeAvailable &&
                          !widget.controller.judging
                      ? () => widget.controller.runTests(submit: false)
                      : null,
                ),
                OltButton(
                  label: 'SUBMIT',
                  onPressed:
                      widget.controller.structuredJudgeAvailable &&
                          !widget.controller.judging
                      ? _submit
                      : null,
                ),
              ];
              if (constraints.maxWidth <= 500) {
                return Wrap(
                  spacing: OltSpace.x2,
                  runSpacing: OltSpace.x2,
                  children: actions,
                );
              }
              return Row(
                children: [
                  for (final (index, action) in actions.indexed) ...[
                    if (index > 0) const SizedBox(width: OltSpace.x2),
                    action,
                  ],
                  const Spacer(),
                  Flexible(
                    child: Text(
                      widget.controller.judging
                          ? 'TEST/RUNNING · JUDGE/ACTIVE'
                          : widget.controller.judgeAvailable
                          ? 'TEST/READY · JUDGE/DESKTOP'
                          : 'TEST/NOT-RUN · JUDGE/UNAVAILABLE',
                      overflow: TextOverflow.ellipsis,
                      style: microStyle.copyWith(color: OltColors.foreground),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  void _checkPlan([String question = '']) {
    final problem = widget.controller.problem;
    setState(() {
      _coachRequest++;
      _checkingHosted = false;
      _hostedFeedback = false;
      _coachStatus = null;
      _feedback = coachPlan(
        plan: _settings['$_learningSession.plan'] as String? ?? '',
        steps: _steps,
        question: question,
        example: problem.examples.firstOrNull?.input,
      );
    });
  }

  Future<void> _checkHosted() async {
    final request = ++_coachRequest;
    final problem = widget.controller.problem;
    final question = _question.text;
    setState(() {
      _checkingHosted = true;
      _hostedFeedback = false;
      _coachStatus = 'Asking hosted coach…';
      _feedback = const [];
    });
    try {
      final result = await ProxyPlanFeedback(Uri.parse(_proxyUrl)).check({
        'problem':
            '${problem.title}\n${problem.description}\n${problem.constraints.join('\n')}',
        'plan': _settings['$_learningSession.plan'] as String? ?? '',
        'steps': _steps,
        'question': question,
      });
      if (!mounted || request != _coachRequest) return;
      setState(() {
        _checkingHosted = false;
        _hostedFeedback = true;
        _coachStatus = null;
        _feedback = result;
      });
    } catch (_) {
      if (!mounted || request != _coachRequest) return;
      _checkPlan(question);
      setState(
        () =>
            _coachStatus = 'Hosted coach unavailable. Showing offline prompts.',
      );
    }
  }

  Widget _rightPane() {
    final controller = widget.controller;
    final hints = controller.problem.hints;
    final revealed = controller.revealedHintLevels;
    return OltPanel(
      panelKey: const Key('right-pane'),
      label: 'Guidance',
      child: ListView(
        padding: const EdgeInsets.all(OltSpace.x3),
        children: [
          Text(
            _hostedFeedback ? 'Hosted AI feedback' : 'Offline coach',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: OltSpace.x2),
          FilledButton.tonal(
            onPressed: _checkPlan,
            child: const Text('Check my plan'),
          ),
          if (_coachStatus case final status?)
            Semantics(liveRegion: true, child: Text(status)),
          if (_feedback.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final prompt in _feedback)
                    Padding(
                      padding: const EdgeInsets.only(top: OltSpace.x2),
                      child: Text(prompt),
                    ),
                ],
              ),
            ),
          const Divider(height: OltSpace.x6),
          for (final level in revealed)
            ExpansionTile(
              key: ValueKey('${controller.problem.slug}-hint-$level'),
              initiallyExpanded: level == revealed.last,
              title: Text('Hint $level'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(OltSpace.x3),
                  child: Text(hints[level - 1]),
                ),
              ],
            ),
          if (revealed.length < hints.length)
            OutlinedButton(
              onPressed: controller.revealNextHint,
              child: Text(switch (revealed.length) {
                0 => 'Reveal a small clue',
                1 => 'Reveal a stronger hint',
                _ => 'Reveal the approach',
              }),
            ),
          const SizedBox(height: OltSpace.x3),
          TextField(
            controller: _question,
            textInputAction: TextInputAction.send,
            onSubmitted: _checkPlan,
            decoration: InputDecoration(
              labelText: 'Ask about your plan',
              suffixIcon: IconButton(
                tooltip: 'Ask coach',
                icon: const Icon(Icons.send_outlined),
                onPressed: () => _checkPlan(_question.text),
              ),
            ),
          ),
          if (_proxyUrl.isNotEmpty) ...[
            const SizedBox(height: OltSpace.x2),
            const Text(
              'Hosted coaching shares the problem, plan, steps and question with Groq.',
            ),
            OutlinedButton(
              onPressed: _checkingHosted ? null : _checkHosted,
              child: const Text('Send to hosted coach'),
            ),
          ],
          const Divider(height: OltSpace.x6),
          ExpansionTile(
            title: const Text('Study tools'),
            children: [
              SizedBox(height: 340, child: _materialsPane()),
              SizedBox(height: 240, child: _notesPane()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _resultsPane() => OltPanel(
    panelKey: const Key('results-pane'),
    label: 'RESULTS/LOCAL · TEST/NOT-RUN',
    child: _resultContent(),
  );

  Widget _resultContent() {
    final result = widget.controller.judgeResult;
    if (widget.controller.judging) {
      return const Center(child: CircularProgressIndicator());
    }
    if (result == null) {
      return const Center(child: Text('Run code or tests to inspect output.'));
    }
    final scratch = widget.controller.judgeMode == JudgeMode.scratch;
    final output = result.stdout.isEmpty
        ? result.stderr
        : result.stderr.isEmpty
        ? result.stdout
        : '${result.stdout}${result.stdout.endsWith('\n') ? '' : '\n'}'
              '${result.stderr}';
    return ListView(
      padding: const EdgeInsets.all(OltSpace.x2),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                scratch
                    ? 'RUN/${result.status.name.toUpperCase()} · '
                          'TIME/${result.executionTimeMs}MS'
                    : 'TEST/${result.passedTests.toString().padLeft(2, '0')}-PASSED · '
                          'TOTAL/${result.totalTests.toString().padLeft(2, '0')} · '
                          'TIME/${result.executionTimeMs}MS',
                style: microStyle.copyWith(
                  color: result.status == JudgeStatus.passed
                      ? OltColors.signal
                      : OltColors.danger,
                ),
              ),
            ),
            OltButton(
              buttonKey: const Key('copy-output'),
              label: 'COPY OUTPUT',
              onPressed: output.isEmpty
                  ? null
                  : () => Clipboard.setData(ClipboardData(text: output)),
            ),
            const SizedBox(width: OltSpace.x2),
            OltButton(
              buttonKey: const Key('clear-output'),
              label: 'CLEAR',
              onPressed: widget.controller.clearJudgeResult,
            ),
          ],
        ),
        const SizedBox(height: OltSpace.x2),
        if (result.stdout.isNotEmpty) Text(result.stdout),
        for (final test in result.testResults)
          Container(
            margin: const EdgeInsets.only(bottom: OltSpace.x2),
            padding: const EdgeInsets.all(OltSpace.x2),
            decoration: const BoxDecoration(
              color: OltColors.raised,
              border: Border.fromBorderSide(
                BorderSide(color: OltColors.border),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  test.passed ? 'PASS' : 'FAIL',
                  style: microStyle.copyWith(
                    color: test.passed ? OltColors.signal : OltColors.danger,
                  ),
                ),
                const SizedBox(width: OltSpace.x2),
                Expanded(
                  child: Text(
                    '${test.id}\n${test.error ?? test.output}',
                    style: const TextStyle(height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        if (result.stderr.isNotEmpty)
          Text(result.stderr, style: const TextStyle(color: OltColors.danger)),
      ],
    );
  }

  Widget _materialsPane() => OltPanel(
    panelKey: const Key('materials-pane'),
    label: 'MATERIALS/LOCAL · STORAGE/PRIVATE',
    child: _materialsContent(),
  );

  Widget _materialsContent() => LearningToolsPanel(
    key: ValueKey(widget.controller.problem.slug),
    controller: widget.controller,
  );

  Widget _notesPane() => OltPanel(
    panelKey: const Key('notes-pane'),
    label:
        'NOTES/${widget.controller.problem.slug.toUpperCase()} · STORAGE/LOCAL',
    child: Padding(
      padding: const EdgeInsets.all(OltSpace.x2),
      child: _notesContent(),
    ),
  );

  Widget _notesContent() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: TextField(
          key: const Key('notes-field'),
          controller: _notes,
          expands: true,
          maxLines: null,
          minLines: null,
          textAlignVertical: TextAlignVertical.top,
          scrollPadding: const EdgeInsets.all(OltSpace.x3),
          decoration: const InputDecoration(
            hintText: 'Capture the idea, invariant, or mistake to revisit…',
            alignLabelWithHint: true,
            contentPadding: EdgeInsets.all(OltSpace.x3),
          ),
        ),
      ),
      const SizedBox(height: OltSpace.x1),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _notes,
        builder: (_, value, _) => Align(
          alignment: Alignment.centerRight,
          child: Text(
            '${value.text.characters.length} CHARACTERS',
            key: const Key('notes-count'),
            style: microStyle,
          ),
        ),
      ),
    ],
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: OltSpace.x2,
      vertical: OltSpace.x1,
    ),
    decoration: const BoxDecoration(
      color: OltColors.raised,
      border: Border.fromBorderSide(BorderSide(color: OltColors.border)),
    ),
    child: Text(label, style: microStyle),
  );
}

class _InlineCodeText extends StatelessWidget {
  const _InlineCodeText({required this.text, this.compact = false, super.key});

  final String text;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final pattern = RegExp(r'`([^`]+)`');
    var offset = 0;
    for (final match in pattern.allMatches(text)) {
      if (match.start > offset) {
        spans.add(TextSpan(text: text.substring(offset, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: const TextStyle(
            color: OltColors.signal,
            backgroundColor: OltColors.raised,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      offset = match.end;
    }
    if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
    return RichText(
      text: TextSpan(
        style: TextStyle(
          color: OltColors.readable,
          fontFamily: 'monospace',
          fontSize: compact ? 13 : 15,
          height: compact ? 1.45 : 1.65,
        ),
        children: spans,
      ),
    );
  }
}

class _ExampleCard extends StatelessWidget {
  const _ExampleCard({required this.index, required this.example});

  final int index;
  final ProblemExample example;

  @override
  Widget build(BuildContext context) => Container(
    key: ValueKey('example-$index'),
    padding: const EdgeInsets.all(OltSpace.x3),
    decoration: const BoxDecoration(
      color: OltColors.raised,
      border: Border(
        left: BorderSide(color: OltColors.signal, width: 2),
        top: BorderSide(color: OltColors.border),
        right: BorderSide(color: OltColors.border),
        bottom: BorderSide(color: OltColors.border),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('EXAMPLE ${index.toString().padLeft(2, '0')}', style: microStyle),
        const SizedBox(height: OltSpace.x2),
        const Text('INPUT', style: microStyle),
        _InlineCodeText(text: example.input, compact: true),
        const SizedBox(height: OltSpace.x2),
        const Text('OUTPUT', style: microStyle),
        _InlineCodeText(text: example.output, compact: true),
        if (example.explanation != null) ...[
          const SizedBox(height: OltSpace.x2),
          Text(
            example.explanation!,
            style: const TextStyle(color: OltColors.readable),
          ),
        ],
      ],
    ),
  );
}

class _StatusRail extends StatelessWidget {
  const _StatusRail({
    required this.controller,
    required this.onBrowse,
    required this.onReview,
    required this.onPortability,
    required this.onReviewSummary,
  });

  final AppController controller;
  final VoidCallback onBrowse;
  final VoidCallback onReview;
  final VoidCallback onPortability;
  final VoidCallback onReviewSummary;

  @override
  Widget build(BuildContext context) {
    final elapsed = Duration(seconds: controller.elapsedSeconds);
    String two(int value) => value.toString().padLeft(2, '0');
    final time =
        '${two(elapsed.inHours)}:${two(elapsed.inMinutes % 60)}:${two(elapsed.inSeconds % 60)}';
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: OltSpace.x2),
      decoration: const BoxDecoration(
        color: OltColors.surface,
        border: Border(bottom: BorderSide(color: OltColors.border)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 1200;
          return Row(
            children: [
              if (!compact) ...[
                const Text(
                  'PATCH75',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.5,
                  ),
                ),
                const SizedBox(width: OltSpace.x4),
              ],
              const Spacer(),
              if (compact)
                Flexible(
                  child: Text(
                    'T-$time',
                    style: microStyle,
                    overflow: TextOverflow.ellipsis,
                  ),
                )
              else
                Text('T-$time', style: microStyle),
              if (controller.activeReviewAttempt != null) ...[
                const SizedBox(width: OltSpace.x2),
                if (!compact)
                  Text(
                    'REVIEW/TIMED · TARGET/${controller.reviewTargetMinutes(controller.problem.difficulty)}M',
                    style: microStyle.copyWith(color: OltColors.signal),
                    overflow: TextOverflow.ellipsis,
                  ),
                IconButton(
                  tooltip:
                      controller.activeReviewAttempt!.timer['paused'] == true
                      ? 'Resume review'
                      : 'Pause review',
                  onPressed: controller.toggleReviewPause,
                  icon: Icon(
                    controller.activeReviewAttempt!.timer['paused'] == true
                        ? Icons.play_arrow
                        : Icons.pause,
                  ),
                ),
                IconButton(
                  tooltip: 'End review and choose rating',
                  onPressed: onReviewSummary,
                  icon: const Icon(Icons.rate_review_outlined),
                ),
                IconButton(
                  tooltip: 'Abandon review',
                  onPressed: controller.abandonReview,
                  icon: const Icon(Icons.close),
                ),
              ],
              IconButton(
                tooltip: controller.timerPaused
                    ? 'Resume timer'
                    : 'Pause timer',
                onPressed: controller.toggleTimer,
                icon: Icon(
                  controller.timerPaused ? Icons.play_arrow : Icons.pause,
                  size: 18,
                ),
              ),
              if (!compact)
                OltButton(label: 'BROWSE PROBLEMS', onPressed: onBrowse)
              else
                IconButton(
                  tooltip: 'Browse Patch75',
                  onPressed: onBrowse,
                  icon: const Icon(Icons.list, size: 18),
                ),
              if (!compact)
                OltButton(
                  label: 'REVIEW (${controller.dueReviewCount})',
                  signal: controller.dueReviewCount > 0,
                  onPressed: onReview,
                )
              else
                IconButton(
                  tooltip: '${controller.dueReviewCount} reviews due',
                  onPressed: onReview,
                  icon: Badge(
                    label: Text('${controller.dueReviewCount}'),
                    child: const Icon(Icons.event_repeat, size: 18),
                  ),
                ),
              IconButton(
                key: const Key('progress-portability'),
                tooltip: 'Export or import progress',
                onPressed: onPortability,
                icon: const Icon(Icons.import_export, size: 18),
              ),
              if (!compact)
                OltButton(
                  buttonKey: const Key('focus-toggle'),
                  label: controller.state.focusMode ? 'EXIT FOCUS' : 'FOCUS',
                  onPressed: controller.toggleFocus,
                )
              else
                IconButton(
                  key: const Key('focus-toggle'),
                  tooltip: controller.state.focusMode
                      ? 'Exit focus mode'
                      : 'Enter focus mode',
                  onPressed: controller.toggleFocus,
                  icon: const Icon(Icons.center_focus_strong, size: 18),
                ),
            ],
          );
        },
      ),
    );
  }
}
