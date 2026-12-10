import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WorkspaceDivider extends StatefulWidget {
  const WorkspaceDivider({
    required this.label,
    required this.onResize,
    required this.onToggle,
    this.vertical = true,
    super.key,
  });

  static const thickness = 12.0;

  final String label;
  final ValueChanged<double> onResize;
  final VoidCallback onToggle;
  final bool vertical;

  @override
  State<WorkspaceDivider> createState() => _WorkspaceDividerState();
}

class _WorkspaceDividerState extends State<WorkspaceDivider> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Focus(
      focusNode: _focus,
      onFocusChange: (_) => setState(() {}),
      onKeyEvent: (_, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.space) {
          if (event is KeyDownEvent) widget.onToggle();
        } else if (key ==
            (widget.vertical
                ? LogicalKeyboardKey.arrowLeft
                : LogicalKeyboardKey.arrowUp)) {
          widget.onResize(-16);
        } else if (key ==
            (widget.vertical
                ? LogicalKeyboardKey.arrowRight
                : LogicalKeyboardKey.arrowDown)) {
          widget.onResize(16);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Semantics(
        label: widget.label,
        onIncrease: () => widget.onResize(16),
        onDecrease: () => widget.onResize(-16),
        onTap: widget.onToggle,
        child: MouseRegion(
          cursor: widget.vertical
              ? SystemMouseCursors.resizeLeftRight
              : SystemMouseCursors.resizeUpDown,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _focus.requestFocus(),
            onDoubleTap: widget.onToggle,
            onHorizontalDragUpdate: widget.vertical
                ? (event) => widget.onResize(event.delta.dx)
                : null,
            onVerticalDragUpdate: widget.vertical
                ? null
                : (event) => widget.onResize(event.delta.dy),
            child: Container(
              width: widget.vertical ? WorkspaceDivider.thickness : null,
              height: widget.vertical ? null : WorkspaceDivider.thickness,
              color: _focus.hasFocus ? colors.primaryContainer : null,
              alignment: Alignment.center,
              child: Container(
                width: widget.vertical ? 1 : double.infinity,
                height: widget.vertical ? double.infinity : 1,
                color: _focus.hasFocus ? colors.primary : colors.outline,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
