import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ── Brand-kit design tokens ──────────────────────────────────────────────────
// Extracted from brandkit.html — single source of truth for all platforms.

class AppColors {
  // ── Core palette ────────────────────────────────────────────────────────
  static const canvasBlack = Color(0xFF07090C); // outer canvas
  static const navyDark    = Color(0xFF0A0C10); // inner panel bg
  static const navy        = Color(0xFF0F172A); // surface / card bg
  static const navyBorder  = Color(0xFF1A2234); // dim borders
  static const border      = Color(0xFF1E293B); // standard border
  static const dim         = Color(0xFF334155); // dimmed labels
  static const muted       = Color(0xFF475569); // mid-gray text

  // ── Accent: single teal system — no purple, no pink ─────────────────────
  static const primary      = Color(0xFF0D9488); // teal-600 (light-mode safe)
  static const primaryDark  = Color(0xFF0F766E); // teal-700
  static const accent       = Color(0xFF00C9A7); // brand primary teal
  static const secondary    = Color(0xFF1A7FFF); // brand secondary blue

  // ── Text ────────────────────────────────────────────────────────────────
  static const textPrimary   = Color(0xFFF1F5F9); // slate-100
  static const textSecondary = Color(0xFF64748B); // slate-500
  static const textLight     = Color(0xFF94A3B8); // slate-400

  // ── Semantic ────────────────────────────────────────────────────────────
  static const error   = Color(0xFFDC2626);
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const info    = Color(0xFF3B82F6);

  // ── Action card backgrounds (vivid — intentionally pop on dark) ─────────
  static const cardTeal   = Color(0xFF0D9488);
  static const cardCyan   = Color(0xFF0E7490);
  static const cardIndigo = Color(0xFF3730A3);
  static const cardOrange = Color(0xFFEA580C);
  static const cardPink   = Color(0xFFBE185D);
  static const cardRose   = Color(0xFFBE123C);
  static const cardPurple = Color(0xFF6D28D9);

  // ── Schedule item tint backgrounds (dark, brand-aligned) ────────────────
  static const schedCyan   = Color(0xFF0C2333);
  static const schedPurple = Color(0xFF1E1040);
  static const schedOrange = Color(0xFF291508);
  static const schedRed    = Color(0xFF280A0A);
  static const schedIndigo = Color(0xFF13103A);

  // Legacy aliases consumed by schedule_page's _parseColor ────────────────
  static const cyanLight   = schedCyan;
  static const purpleLight = schedPurple;
  static const orangeLight = schedOrange;
  static const redLight    = schedRed;
  static const indigoLight = schedIndigo;

  // Legacy aliases — avoid breaking other refs ─────────────────────────────
  static const background = navyDark;
  static const surface    = navy;
  static const divider    = border;
}

// ─────────────────────────────────────────────────────────────────────────────

class AppTheme {
  // ── Light theme — kept for fallback / login screens ──────────────────────
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary:              Color(0xFF0D9488),
        onPrimary:            Colors.white,
        primaryContainer:     Color(0xFFCCFBF1),
        onPrimaryContainer:   Color(0xFF00403A),
        secondary:            Color(0xFF00C9A7),
        onSecondary:          Color(0xFF003733),
        secondaryContainer:   Color(0xFFB2F5EA),
        onSecondaryContainer: Color(0xFF00524C),
        tertiary:             Color(0xFF1A7FFF),
        onTertiary:           Colors.white,
        tertiaryContainer:    Color(0xFFDEEAFD),
        onTertiaryContainer:  Color(0xFF0A2966),
        error:                Color(0xFFDC2626),
        onError:              Colors.white,
        errorContainer:       Color(0xFFFEE2E2),
        onErrorContainer:     Color(0xFF7F1D1D),
        surface:              Colors.white,
        onSurface:            Color(0xFF111827),
        surfaceContainerHighest: Color(0xFFF0F4F8),
        onSurfaceVariant:     Color(0xFF374151),
        outline:              Color(0xFFE2E8F0),
        outlineVariant:       Color(0xFFCBD5E1),
        shadow:               Colors.black,
        scrim:                Colors.black,
        inverseSurface:       Color(0xFF111827),
        onInverseSurface:     Colors.white,
        inversePrimary:       Color(0xFF2DD4BF),
        surfaceTint:          Color(0xFF0D9488),
      ),
      scaffoldBackgroundColor: const Color(0xFFF0F4F8),
      textTheme: GoogleFonts.outfitTextTheme(ThemeData.light().textTheme).copyWith(
        displayLarge:  GoogleFonts.outfit(fontSize: 57, fontWeight: FontWeight.w800, color: const Color(0xFF111827), letterSpacing: -1.5),
        displayMedium: GoogleFonts.outfit(fontSize: 45, fontWeight: FontWeight.w700, color: const Color(0xFF111827), letterSpacing: -0.5),
        headlineLarge: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.w700, color: const Color(0xFF111827), letterSpacing: -0.4),
        headlineMedium:GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w700, color: const Color(0xFF111827), letterSpacing: -0.3),
        titleLarge:    GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w700, color: const Color(0xFF111827)),
        titleMedium:   GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600, color: const Color(0xFF111827)),
        titleSmall:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF111827)),
        bodyLarge:     GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w400, color: const Color(0xFF111827), height: 1.6),
        bodyMedium:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w400, color: const Color(0xFF374151), height: 1.55),
        bodySmall:     GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w400, color: const Color(0xFF374151)),
        labelLarge:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600, color: const Color(0xFF111827)),
        labelMedium:   GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600, color: const Color(0xFF374151), letterSpacing: 0.04),
        labelSmall:    GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.w600, color: const Color(0xFF6B7280), letterSpacing: 0.08),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        elevation: 0,
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 20, fontWeight: FontWeight.w700, color: const Color(0xFF0F172A),
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
          elevation: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF0F4F8),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  // ── Dark theme — brand-kit primary, used by MediMe app ───────────────────
  static ThemeData get darkTheme {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      // Primary
      primary:            AppColors.primary,
      onPrimary:          Colors.white,
      primaryContainer:   AppColors.navyDark,
      onPrimaryContainer: AppColors.accent,
      // Secondary (accent teal-400)
      secondary:            AppColors.accent,
      onSecondary:          AppColors.canvasBlack,
      secondaryContainer:   AppColors.navy,
      onSecondaryContainer: AppColors.textPrimary,
      // Tertiary (info blue)
      tertiary:            AppColors.info,
      onTertiary:          Colors.white,
      tertiaryContainer:   AppColors.navyDark,
      onTertiaryContainer: AppColors.textPrimary,
      // Error
      error:            AppColors.error,
      onError:          Colors.white,
      errorContainer:   AppColors.schedRed,
      onErrorContainer: Color(0xFFF87171),
      // Surface
      surface:            AppColors.navy,
      onSurface:          AppColors.textPrimary,
      surfaceContainerHighest: AppColors.navyDark,
      onSurfaceVariant:   AppColors.textSecondary,
      // Misc
      outline:         AppColors.border,
      outlineVariant:  AppColors.navyBorder,
      shadow:          Colors.black,
      scrim:           Colors.black,
      inverseSurface:  AppColors.textPrimary,
      onInverseSurface: AppColors.navy,
      inversePrimary:  AppColors.primaryDark,
      surfaceTint:     AppColors.primary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.canvasBlack,

      // ── Typography: Outfit ─────────────────────────────────────────────
      textTheme: GoogleFonts.outfitTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge:  GoogleFonts.outfit(fontSize: 57, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -1.5),
        displayMedium: GoogleFonts.outfit(fontSize: 45, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.5),
        headlineLarge: GoogleFonts.outfit(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.4),
        headlineMedium:GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary, letterSpacing: -0.3),
        titleLarge:    GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
        titleMedium:   GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        titleSmall:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        bodyLarge:     GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.textPrimary, height: 1.6),
        bodyMedium:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.55),
        bodySmall:     GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary),
        labelLarge:    GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
        labelMedium:   GoogleFonts.outfit(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textSecondary, letterSpacing: 0.04),
        labelSmall:    GoogleFonts.outfit(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.dim, letterSpacing: 0.08),
      ),

      // ── AppBar ─────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.navy,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
        iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
        actionsIconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      ),

      // ── Cards ─────────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color: AppColors.navy,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),

      // ── Elevated Button ────────────────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.navyBorder,
          disabledForegroundColor: AppColors.muted,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w700),
          elevation: 0,
          shadowColor: Colors.transparent,
        ).copyWith(
          overlayColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.pressed) ? AppColors.primaryDark.withOpacity(0.4) : null),
        ),
      ),

      // ── Outlined Button ────────────────────────────────────────────────
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accent,
          side: const BorderSide(color: AppColors.primary, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      // ── Text Button ────────────────────────────────────────────────────
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accent,
          textStyle: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),

      // ── Input Decoration ───────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.navyDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
        hintStyle: const TextStyle(color: AppColors.dim, fontSize: 14),
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: AppColors.accent, fontSize: 13),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // ── Bottom Navigation ──────────────────────────────────────────────
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.navy,
        selectedItemColor: AppColors.accent,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),

      // ── Divider ────────────────────────────────────────────────────────
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),

      // ── List Tile ──────────────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: AppColors.primary.withOpacity(0.1),
        iconColor: AppColors.textSecondary,
        textColor: AppColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),

      // ── Switch ────────────────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.accent : AppColors.textSecondary),
        trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
            ? AppColors.primary.withOpacity(0.4)
            : AppColors.border),
      ),

      // ── Checkbox ──────────────────────────────────────────────────────
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primary : AppColors.border),
        checkColor: WidgetStateProperty.all(Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: const BorderSide(color: AppColors.border, width: 1.5),
      ),

      // ── Chip ──────────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.navyDark,
        selectedColor: AppColors.primary.withOpacity(0.2),
        disabledColor: AppColors.navyBorder,
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),

      // ── Dialog ────────────────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.navy,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary,
        ),
      ),

      // ── Bottom Sheet ──────────────────────────────────────────────────
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.navy,
        modalBackgroundColor: AppColors.navy,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),

      // ── Snack Bar ─────────────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.border,
        contentTextStyle: GoogleFonts.outfit(
          color: AppColors.textPrimary, fontSize: 14, fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),

      // ── Progress Indicator ────────────────────────────────────────────
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.navyBorder,
        circularTrackColor: AppColors.navyBorder,
      ),

      // ── Icon ──────────────────────────────────────────────────────────
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 22),
      primaryIconTheme: const IconThemeData(color: AppColors.accent, size: 22),

      // ── Tab Bar ───────────────────────────────────────────────────────
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.accent,
        unselectedLabelColor: AppColors.textSecondary,
        indicatorColor: AppColors.primary,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.outfit(fontSize: 14, fontWeight: FontWeight.w500),
        dividerColor: AppColors.border,
      ),

      // ── Floating Action Button ────────────────────────────────────────
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: StadiumBorder(),
      ),

      // ── Popup Menu ────────────────────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.navy,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.border),
        ),
        textStyle: GoogleFonts.outfit(fontSize: 14, color: AppColors.textPrimary),
      ),

      // ── Tooltip ───────────────────────────────────────────────────────
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.border,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(color: AppColors.textPrimary, fontSize: 12),
      ),
    );
  }
}
