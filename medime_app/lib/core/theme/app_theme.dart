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

  // ── Light mode tokens ────────────────────────────────────────────────────
  static const bgLight       = Color(0xFFF0F4F8);
  static const surfaceLight  = Color(0xFFFFFFFF);
  static const surface2Light = Color(0xFFF8FAFB);
  static const borderLight   = Color(0xFFE2E8F0);
  static const textLight1    = Color(0xFF111827);
  static const textLight2    = Color(0xFF374151);
  static const textLight3    = Color(0xFF6B7280);

  // ── Dark mode tokens ─────────────────────────────────────────────────────
  static const bgDark       = Color(0xFF0D1117);
  static const surfaceDark  = Color(0xFF161B22);
  static const surface2Dark = Color(0xFF1F2937);
  static const borderDark   = Color(0xFF2D3748);
  static const textDark1    = Color(0xFFF1F5F9);
  static const textDark2    = Color(0xFF94A3B8);
  static const textDark3    = Color(0xFF64748B);

  // ── Brand tokens ─────────────────────────────────────────────────────────
  static const teal            = Color(0xFF00C9A7);
  static const blue            = Color(0xFF1A7FFF);
  static const primaryDarkMode = Color(0xFF2DD4BF);
  static const danger          = Color(0xFFEF4444);
  static const warn            = Color(0xFFF59E0B);
  static const LinearGradient gradientPrimary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF00C9A7), Color(0xFF1A7FFF)],
  );
}

// ─────────────────────────────────────────────────────────────────────────────

class AppTheme {
  // ── Light theme ───────────────────────────────────────────────────────────
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        // Primary — #0d9488 (teal-600)
        primary:              AppColors.primary,
        onPrimary:            Colors.white,
        primaryContainer:     Color(0xFFCCFBF1),
        onPrimaryContainer:   Color(0xFF00403A),
        // Secondary — brand teal #00C9A7
        secondary:            AppColors.teal,
        onSecondary:          Color(0xFF003733),
        secondaryContainer:   Color(0xFFB2F5EA),
        onSecondaryContainer: Color(0xFF00524C),
        // Tertiary — brand blue #1A7FFF
        tertiary:             AppColors.blue,
        onTertiary:           Colors.white,
        tertiaryContainer:    Color(0xFFDEEAFD),
        onTertiaryContainer:  Color(0xFF0A2966),
        error:                AppColors.danger,
        onError:              Colors.white,
        errorContainer:       Color(0xFFFEE2E2),
        onErrorContainer:     Color(0xFF7F1D1D),
        // Surface — #fff per design tokens
        surface:              AppColors.surfaceLight,
        onSurface:            AppColors.textLight1,
        surfaceContainerHighest: AppColors.bgLight,
        onSurfaceVariant:     AppColors.textLight2,
        outline:              AppColors.borderLight,
        outlineVariant:       Color(0xFFCBD5E1),
        shadow:               Colors.black,
        scrim:                Colors.black,
        inverseSurface:       AppColors.textLight1,
        onInverseSurface:     Colors.white,
        inversePrimary:       AppColors.primaryDarkMode,
        surfaceTint:          AppColors.primary,
      ),
      // Scaffold — #f0f4f8 per design tokens
      scaffoldBackgroundColor: AppColors.bgLight,
      textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).copyWith(
        displayLarge:  GoogleFonts.inter(fontSize: 57, fontWeight: FontWeight.w800, color: AppColors.textLight1, letterSpacing: -1.5),
        displayMedium: GoogleFonts.inter(fontSize: 45, fontWeight: FontWeight.w700, color: AppColors.textLight1, letterSpacing: -0.5),
        headlineLarge: GoogleFonts.inter(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textLight1, letterSpacing: -0.4),
        headlineMedium:GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textLight1, letterSpacing: -0.3),
        titleLarge:    GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textLight1),
        titleMedium:   GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textLight1),
        titleSmall:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textLight1),
        bodyLarge:     GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.textLight1, height: 1.6),
        bodyMedium:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textLight2, height: 1.55),
        bodySmall:     GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textLight2),
        labelLarge:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textLight1),
        labelMedium:   GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textLight2, letterSpacing: 0.04),
        labelSmall:    GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textLight3, letterSpacing: 0.08),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surfaceLight,
        foregroundColor: AppColors.textLight1,
        elevation: 0,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textLight1,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceLight,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.borderLight),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
          elevation: 0,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceLight,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderLight),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        hintStyle: const TextStyle(color: AppColors.textLight3, fontSize: 14),
        labelStyle: const TextStyle(color: AppColors.textLight2, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: AppColors.primary, fontSize: 13),
        prefixIconColor: AppColors.textLight2,
        suffixIconColor: AppColors.textLight2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }

  // ── Dark theme ───────────────────────────────────────────────────────────
  static ThemeData get darkTheme {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      // Primary — #2dd4bf per dark-mode design tokens
      primary:            AppColors.primaryDarkMode,
      onPrimary:          Colors.white,
      primaryContainer:   AppColors.navyDark,
      onPrimaryContainer: AppColors.teal,
      // Secondary — brand teal (#00C9A7)
      secondary:            AppColors.teal,
      onSecondary:          AppColors.canvasBlack,
      secondaryContainer:   AppColors.surfaceDark,
      onSecondaryContainer: AppColors.textDark1,
      // Tertiary — brand blue (#1A7FFF)
      tertiary:            AppColors.blue,
      onTertiary:          Colors.white,
      tertiaryContainer:   AppColors.navyDark,
      onTertiaryContainer: AppColors.textDark1,
      // Error
      error:            AppColors.danger,
      onError:          Colors.white,
      errorContainer:   AppColors.schedRed,
      onErrorContainer: Color(0xFFF87171),
      // Surface — #161b22 per dark-mode design tokens
      surface:            AppColors.surfaceDark,
      onSurface:          AppColors.textDark1,
      surfaceContainerHighest: AppColors.surface2Dark,
      onSurfaceVariant:   AppColors.textDark2,
      // Misc
      outline:         AppColors.borderDark,
      outlineVariant:  AppColors.navyBorder,
      shadow:          Colors.black,
      scrim:           Colors.black,
      inverseSurface:  AppColors.textDark1,
      onInverseSurface: AppColors.surfaceDark,
      inversePrimary:  AppColors.primary,
      surfaceTint:     AppColors.primaryDarkMode,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      // Scaffold — #0d1117 per dark-mode design tokens
      scaffoldBackgroundColor: AppColors.bgDark,

      // ── Typography: Inter ──────────────────────────────────────────────
      textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
        displayLarge:  GoogleFonts.inter(fontSize: 57, fontWeight: FontWeight.w800, color: AppColors.textDark1, letterSpacing: -1.5),
        displayMedium: GoogleFonts.inter(fontSize: 45, fontWeight: FontWeight.w700, color: AppColors.textDark1, letterSpacing: -0.5),
        headlineLarge: GoogleFonts.inter(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textDark1, letterSpacing: -0.4),
        headlineMedium:GoogleFonts.inter(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textDark1, letterSpacing: -0.3),
        titleLarge:    GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textDark1),
        titleMedium:   GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textDark1),
        titleSmall:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark1),
        bodyLarge:     GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w400, color: AppColors.textDark1, height: 1.6),
        bodyMedium:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textDark2, height: 1.55),
        bodySmall:     GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textDark2),
        labelLarge:    GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textDark1),
        labelMedium:   GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textDark2, letterSpacing: 0.04),
        labelSmall:    GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textDark3, letterSpacing: 0.08),
      ),

      // ── AppBar ─────────────────────────────────────────────────────────
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.surfaceDark,
        foregroundColor: AppColors.textDark1,
        elevation: 0,
        scrolledUnderElevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        titleTextStyle: GoogleFonts.inter(
          fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textDark1,
        ),
        iconTheme: const IconThemeData(color: AppColors.textDark2, size: 22),
        actionsIconTheme: const IconThemeData(color: AppColors.textDark2, size: 22),
      ),

      // ── Cards ─────────────────────────────────────────────────────────
      cardTheme: CardThemeData(
        color: AppColors.surfaceDark,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.borderDark, width: 1),
        ),
      ),

      // ── Elevated Button ────────────────────────────────────────────────
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryDarkMode,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.navyBorder,
          disabledForegroundColor: AppColors.muted,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w700),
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
          foregroundColor: AppColors.teal,
          side: const BorderSide(color: AppColors.primaryDarkMode, width: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      // ── Text Button ────────────────────────────────────────────────────
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.teal,
          textStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        ),
      ),

      // ── Input Decoration ───────────────────────────────────────────────
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.navyDark,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.borderDark),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.primaryDarkMode, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        hintStyle: const TextStyle(color: AppColors.textDark3, fontSize: 14),
        labelStyle: const TextStyle(color: AppColors.textDark2, fontSize: 14),
        floatingLabelStyle: const TextStyle(color: AppColors.teal, fontSize: 13),
        prefixIconColor: AppColors.textDark2,
        suffixIconColor: AppColors.textDark2,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),

      // ── Bottom Navigation ──────────────────────────────────────────────
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.surfaceDark,
        selectedItemColor: AppColors.teal,
        unselectedItemColor: AppColors.textDark2,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        unselectedLabelStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
      ),

      // ── Divider ────────────────────────────────────────────────────────
      dividerTheme: const DividerThemeData(
        color: AppColors.borderDark,
        thickness: 1,
        space: 1,
      ),

      // ── List Tile ──────────────────────────────────────────────────────
      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        selectedTileColor: AppColors.primaryDarkMode.withOpacity(0.1),
        iconColor: AppColors.textDark2,
        textColor: AppColors.textDark1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),

      // ── Switch ────────────────────────────────────────────────────────
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.teal : AppColors.textDark2),
        trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
            ? AppColors.primaryDarkMode.withOpacity(0.4)
            : AppColors.borderDark),
      ),

      // ── Checkbox ──────────────────────────────────────────────────────
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primaryDarkMode : AppColors.borderDark),
        checkColor: WidgetStateProperty.all(Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: const BorderSide(color: AppColors.borderDark, width: 1.5),
      ),

      // ── Chip ──────────────────────────────────────────────────────────
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface2Dark,
        selectedColor: AppColors.primaryDarkMode.withOpacity(0.2),
        disabledColor: AppColors.navyBorder,
        labelStyle: const TextStyle(color: AppColors.textDark2, fontSize: 13),
        side: const BorderSide(color: AppColors.borderDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      ),

      // ── Dialog ────────────────────────────────────────────────────────
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.borderDark),
        ),
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textDark1,
        ),
      ),

      // ── Bottom Sheet ──────────────────────────────────────────────────
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surfaceDark,
        modalBackgroundColor: AppColors.surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),

      // ── Snack Bar ─────────────────────────────────────────────────────
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surface2Dark,
        contentTextStyle: GoogleFonts.inter(
          color: AppColors.textDark1, fontSize: 14, fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        behavior: SnackBarBehavior.floating,
        elevation: 0,
      ),

      // ── Progress Indicator ────────────────────────────────────────────
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primaryDarkMode,
        linearTrackColor: AppColors.navyBorder,
        circularTrackColor: AppColors.navyBorder,
      ),

      // ── Icon ──────────────────────────────────────────────────────────
      iconTheme: const IconThemeData(color: AppColors.textDark2, size: 22),
      primaryIconTheme: const IconThemeData(color: AppColors.teal, size: 22),

      // ── Tab Bar ───────────────────────────────────────────────────────
      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.teal,
        unselectedLabelColor: AppColors.textDark2,
        indicatorColor: AppColors.primaryDarkMode,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500),
        dividerColor: AppColors.borderDark,
      ),

      // ── Floating Action Button ────────────────────────────────────────
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primaryDarkMode,
        foregroundColor: Colors.white,
        elevation: 0,
        shape: StadiumBorder(),
      ),

      // ── Popup Menu ────────────────────────────────────────────────────
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: AppColors.borderDark),
        ),
        textStyle: GoogleFonts.inter(fontSize: 14, color: AppColors.textDark1),
      ),

      // ── Tooltip ───────────────────────────────────────────────────────
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.surface2Dark,
          borderRadius: BorderRadius.circular(6),
        ),
        textStyle: const TextStyle(color: AppColors.textDark1, fontSize: 12),
      ),
    );
  }
}
