import 'package:flutter/material.dart';

abstract final class OltColors {
  static const background = Color(0xFFF1F6F3);
  static const surface = Color(0xFFFDFEFD);
  static const raised = Color(0xFFE7F0EA);
  static const border = Color(0xFFC2D0C7);
  static const muted = Color(0xFF516358);
  static const foreground = Color(0xFF2A044A);
  static const readable = Color(0xFF163B34);
  static const signal = Color(0xFF0D6759);
  static const accentSurface = Color(0xFFE0EEC0);
  static const growth = Color(0xFF7AB317);
  static const fresh = Color(0xFFA0C55F);
  static const editorBackground = Color(0xFF0B2E59);
  static const editorDark = Color(0xFF0E1B25);
  static const editorLine = Color(0xFF163B6D);
  static const editorForeground = Color(0xFFF3F7FC);
  static const editorMuted = Color(0xFFB1C8DD);
  static const danger = Color(0xFFA73042);
}

abstract final class OltSpace {
  static const x1 = 4.0;
  static const x2 = 8.0;
  static const x3 = 12.0;
  static const x4 = 16.0;
  static const x6 = 24.0;
}

ThemeData buildOltTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final colors = ColorScheme(
    brightness: brightness,
    primary: dark ? OltColors.growth : OltColors.signal,
    onPrimary: dark ? const Color(0xFF101A09) : Colors.white,
    primaryContainer: dark ? OltColors.signal : OltColors.accentSurface,
    onPrimaryContainer: dark ? Colors.white : OltColors.signal,
    secondary: dark ? OltColors.fresh : OltColors.signal,
    onSecondary: dark ? const Color(0xFF101A09) : Colors.white,
    secondaryContainer: dark ? const Color(0xFF103737) : OltColors.raised,
    onSecondaryContainer: dark ? const Color(0xFFDCEEF2) : OltColors.readable,
    error: dark ? const Color(0xFFFFB4AB) : OltColors.danger,
    onError: dark ? const Color(0xFF690005) : Colors.white,
    surface: dark ? const Color(0xFF0B151E) : OltColors.surface,
    surfaceContainerHighest: dark ? const Color(0xFF10232F) : OltColors.raised,
    onSurface: dark ? const Color(0xFFE8F0F5) : OltColors.foreground,
    onSurfaceVariant: dark ? const Color(0xFFABBDC9) : OltColors.muted,
    outline: dark ? const Color(0xFF405A69) : OltColors.border,
    outlineVariant: dark ? const Color(0xFF253A47) : OltColors.border,
  );
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(4)),
        borderSide: BorderSide(color: color, width: width),
      );
  const buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(4)),
  );
  return ThemeData(
    brightness: brightness,
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.primary,
      selectionColor: colors.primary.withValues(alpha: .27),
    ),
    visualDensity: VisualDensity.compact,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: buttonShape),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.surface,
      indicatorColor: colors.secondaryContainer,
      height: 64,
    ),
    dividerColor: colors.outlineVariant,
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainerHighest,
      border: border(colors.outlineVariant),
      enabledBorder: border(colors.outline),
      focusedBorder: border(colors.primary, 2),
    ),
  );
}

const microStyle = TextStyle(
  fontFamily: 'monospace',
  fontSize: 10,
  height: 1.3,
  letterSpacing: 1.1,
);

class OltPanel extends StatelessWidget {
  const OltPanel({
    required this.label,
    required this.child,
    this.panelKey,
    this.docked = false,
    super.key,
  });

  final String label;
  final Widget child;
  final Key? panelKey;
  final bool docked;

  @override
  Widget build(BuildContext context) => Material(
    key: panelKey,
    color: Theme.of(context).colorScheme.surface,
    clipBehavior: Clip.antiAlias,
    shape: docked
        ? null
        : RoundedRectangleBorder(
            side: BorderSide(color: Theme.of(context).dividerColor),
            borderRadius: BorderRadius.all(Radius.circular(OltSpace.x3)),
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: OltSpace.x2),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
  Widget build(BuildContext context) => OutlinedButton(
    key: buttonKey,
    onPressed: onPressed,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(44, 36),
      foregroundColor: signal
          ? Theme.of(context).colorScheme.onPrimary
          : Theme.of(context).colorScheme.onSurface,
      backgroundColor: signal ? Theme.of(context).colorScheme.primary : null,
      disabledBackgroundColor: signal
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : null,
      side: BorderSide(color: Theme.of(context).colorScheme.outline),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(4)),
      ),
      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
    child: Text(label),
  );
}
