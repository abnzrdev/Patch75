import 'package:flutter/material.dart';

abstract final class OltColors {
  static const background = Color(0xFFF4F2FA);
  static const surface = Color(0xFFFFFEFF);
  static const raised = Color(0xFFF0EDF8);
  static const border = Color(0xFFDCD6E9);
  static const muted = Color(0xFF5D5773);
  static const foreground = Color(0xFF1D1930);
  static const readable = Color(0xFF3D3654);
  static const signal = Color(0xFF6332CC);
  static const accentSurface = Color(0xFFECE3FF);
  static const editorBackground = Color(0xFF202131);
  static const editorLine = Color(0xFF2B2C40);
  static const editorForeground = Color(0xFFF1EFF9);
  static const editorMuted = Color(0xFFA8A5BB);
  static const danger = Color(0xFFA73042);
}

abstract final class OltSpace {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x6 = 24.0;
}

ThemeData buildOltTheme() => ThemeData(
  brightness: Brightness.light,
  scaffoldBackgroundColor: OltColors.background,
  colorScheme: const ColorScheme.light(
    primary: OltColors.signal,
    onPrimary: OltColors.surface,
    primaryContainer: OltColors.accentSurface,
    onPrimaryContainer: OltColors.signal,
    secondary: OltColors.signal,
    secondaryContainer: OltColors.accentSurface,
    onSecondaryContainer: OltColors.signal,
    outline: OltColors.border,
    outlineVariant: OltColors.border,
    surface: OltColors.surface,
    onSurface: OltColors.foreground,
    error: OltColors.danger,
  ),
  textSelectionTheme: const TextSelectionThemeData(
    cursorColor: OltColors.signal,
    selectionColor: Color(0x33734AE2),
  ),
  focusColor: OltColors.signal,
  splashFactory: NoSplash.splashFactory,
  visualDensity: VisualDensity.compact,
  navigationBarTheme: const NavigationBarThemeData(
    backgroundColor: OltColors.surface,
    indicatorColor: Color(0x226332CC),
    height: 64,
  ),
  dividerColor: OltColors.border,
  inputDecorationTheme: const InputDecorationTheme(
    border: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(OltSpace.x2)),
      borderSide: BorderSide(color: OltColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(OltSpace.x2)),
      borderSide: BorderSide(color: OltColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(OltSpace.x2)),
      borderSide: BorderSide(color: OltColors.signal, width: 2),
    ),
  ),
);

const microStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 10,
  height: 1.3,
  letterSpacing: 1.1,
  color: OltColors.muted,
);

class OltPanel extends StatelessWidget {
  const OltPanel({
    required this.label,
    required this.child,
    this.panelKey,
    super.key,
  });

  final String label;
  final Widget child;
  final Key? panelKey;

  @override
  Widget build(BuildContext context) => Material(
    key: panelKey,
    color: OltColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      side: BorderSide(color: OltColors.border),
      borderRadius: BorderRadius.all(Radius.circular(OltSpace.x3)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: OltSpace.x2),
          alignment: Alignment.centerLeft,
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: OltColors.border)),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: OltColors.muted,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Expanded(child: child),
      ],
    ),
  );
}

class OltButton extends StatelessWidget {
  const OltButton({
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.signal = false,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool signal;
  final Key? buttonKey;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: OutlinedButton(
      key: buttonKey,
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: signal ? OltColors.signal : OltColors.foreground,
        side: BorderSide(color: signal ? OltColors.signal : OltColors.border),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(OltSpace.x2)),
        ),
        textStyle: microStyle.copyWith(fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    ),
  );
}
