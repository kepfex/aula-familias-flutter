import 'package:material_ui/material_ui.dart';

const acpBlue = Color(0xff1D54C7);
const acpNavy = Color(0xff142B59);
const acpCanvas = Color(0xffF3F6FB);
const acpBorder = Color(0xffDDE5F0);
const acpMuted = Color(0xff53647B);
const acpTint = Color(0xffE8F0FF);
const acpCrest = 'assets/branding/insignia_acp.webp';

ThemeData buildAcpTheme() {
  final colors = ColorScheme.fromSeed(
    seedColor: acpBlue,
    brightness: Brightness.light,
  ).copyWith(
    primary: acpBlue,
    onPrimary: Colors.white,
    primaryContainer: acpTint,
    onPrimaryContainer: acpNavy,
    secondary: acpBlue,
    secondaryContainer: acpTint,
    onSecondaryContainer: acpNavy,
    surface: Colors.white,
    onSurface: acpNavy,
    onSurfaceVariant: acpMuted,
    outline: const Color(0xff8596AF),
    outlineVariant: acpBorder,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    scaffoldBackgroundColor: acpCanvas,
  );
  final inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: acpBorder),
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontWeight: FontWeight.w800,
        color: acpNavy,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(height: 1.4),
      bodySmall: base.textTheme.bodySmall?.copyWith(color: acpMuted),
    ),
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: acpCanvas,
      foregroundColor: acpNavy,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(
        color: acpNavy,
        fontSize: 21,
        fontWeight: FontWeight.w800,
      ),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: acpBorder),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: acpBlue, width: 1.8),
      ),
      prefixIconColor: acpMuted,
      suffixIconColor: acpMuted,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        side: const BorderSide(color: acpBorder),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: acpTint,
      elevation: 1,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
        color: states.contains(WidgetState.selected) ? acpBlue : acpMuted,
        fontWeight: states.contains(WidgetState.selected)
            ? FontWeight.w700 : FontWeight.w500,
        fontSize: 12,
      )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
        color: states.contains(WidgetState.selected) ? acpBlue : acpMuted,
      )),
    ),
    dividerTheme: const DividerThemeData(color: acpBorder, space: 1),
  );
}

/// Colores semánticos: el texto y el icono transmiten el estado además del color.
class AcpTone {
  final Color foreground;
  final Color background;
  final Color border;
  const AcpTone(this.foreground, this.background, this.border);

  static const success = AcpTone(
    Color(0xff17653D), Color(0xffE7F6ED), Color(0xffA9D8BB),
  );
  static const warning = AcpTone(
    Color(0xff85500B), Color(0xffFFF3D9), Color(0xffF1D18E),
  );
  static const error = AcpTone(
    Color(0xffA82236), Color(0xffFDECEF), Color(0xffF1B9C3),
  );
  static const info = AcpTone(acpBlue, acpTint, Color(0xffB9CEF7));
  static const neutral = AcpTone(acpMuted, acpCanvas, acpBorder);

  static AcpTone attendance(String label) => switch (label) {
    'Presente' || 'A tiempo' => success,
    'Tarde' || 'Asistencia parcial' || 'Anticipado' || 'Sin coincidencia' => warning,
    'Ausente' => error,
    'Justificado' || 'En curso' => info,
    _ => neutral,
  };
}

class AcpIconTile extends StatelessWidget {
  final IconData icon;
  final AcpTone tone;
  const AcpIconTile(this.icon, {this.tone = AcpTone.info, super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: tone.foreground, size: 22),
  );
}

class AcpPill extends StatelessWidget {
  final String label;
  final AcpTone tone;
  const AcpPill(this.label, {this.tone = AcpTone.neutral, super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: tone.foreground,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}
