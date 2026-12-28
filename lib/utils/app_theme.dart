
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.primary,
    onPrimary: AppColors.white,

    primaryContainer: AppColors.primaryLight,
    onPrimaryContainer: AppColors.primaryDark,

    secondary: AppColors.primaryDark,
    onSecondary: AppColors.white,

    secondaryContainer: AppColors.primarySoft,
    onSecondaryContainer: AppColors.primaryDark,

    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,

    onSurfaceVariant: AppColors.textSecondary,

    error: AppColors.error,
    onError: AppColors.white,

    outline: AppColors.border,
    outlineVariant: AppColors.divider,
  );

  return ThemeData(
    useMaterial3: true,

    brightness: Brightness.light,

    colorScheme: colorScheme,

    primaryColor: AppColors.primary,

    scaffoldBackgroundColor: AppColors.background,

    // =====================================
    // TYPOGRAPHY
    // =====================================

    textTheme: const TextTheme(
      displayLarge: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.2,
      ),

      displayMedium: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.8,
      ),

      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),

      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
      ),

      headlineSmall: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
      ),

      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),

      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),

      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),

      bodyLarge: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),

      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),

      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),

      labelLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),

      labelMedium: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),

      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
      ),
    ),

    // =====================================
    // APP BAR
    // =====================================

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,

      surfaceTintColor: Colors.transparent,

      elevation: 0,
      scrolledUnderElevation: 0,

      centerTitle: false,
      toolbarHeight: 64,
    ),

    // =====================================
    // ELEVATED BUTTON
    // =====================================

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,

        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.textDisabled,

        minimumSize: const Size(
          0,
          AppSpacing.buttonHeight,
        ),

        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 14,
        ),

        elevation: 0,

        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            AppSpacing.radiusLarge,
          ),
        ),
      ),
    ),

    // =====================================
    // FILLED BUTTON
    // =====================================

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.white,

        minimumSize: const Size(
          0,
          AppSpacing.buttonHeight,
        ),

        padding: const EdgeInsets.symmetric(
          horizontal: 24,
          vertical: 14,
        ),

        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            AppSpacing.radiusLarge,
          ),
        ),
      ),
    ),

    // =====================================
    // OUTLINED BUTTON
    // =====================================

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,

        minimumSize: const Size(
          0,
          AppSpacing.buttonHeight,
        ),

        side: const BorderSide(
          color: AppColors.border,
          width: 1.2,
        ),

        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            AppSpacing.radiusLarge,
          ),
        ),
      ),
    ),

    // =====================================
    // TEXT BUTTON
    // =====================================

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,

        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),

    // =====================================
    // INPUT FIELD
    // =====================================

    inputDecorationTheme: InputDecorationTheme(
      filled: true,

      fillColor: AppColors.surface,

      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 18,
      ),

      hintStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 14,
      ),

      labelStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 14,
      ),

      prefixIconColor: AppColors.textSecondary,
      suffixIconColor: AppColors.textSecondary,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),

        borderSide: const BorderSide(
          color: AppColors.border,
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),

        borderSide: const BorderSide(
          color: AppColors.border,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),

        borderSide: const BorderSide(
          color: AppColors.primary,
          width: 1.5,
        ),
      ),

      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),

        borderSide: const BorderSide(
          color: AppColors.error,
        ),
      ),

      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),

        borderSide: const BorderSide(
          color: AppColors.error,
          width: 1.5,
        ),
      ),
    ),

    // =====================================
    // CARD
    // =====================================

    cardTheme: CardThemeData(
      color: AppColors.surface,

      surfaceTintColor: Colors.transparent,

      elevation: 0,
      margin: EdgeInsets.zero,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusLarge,
        ),

        side: const BorderSide(
          color: AppColors.border,
        ),
      ),
    ),

    // =====================================
    // BOTTOM NAVIGATION
    // =====================================

    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,

      surfaceTintColor: Colors.transparent,

      indicatorColor: AppColors.primaryLight,

      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),

      elevation: 0,
      height: 72,

      labelBehavior:
          NavigationDestinationLabelBehavior.alwaysShow,

      iconTheme:
          WidgetStateProperty.resolveWith<IconThemeData>(
        (states) {
          final selected = states.contains(
            WidgetState.selected,
          );

          return IconThemeData(
            color: selected
                ? AppColors.primary
                : AppColors.textSecondary,

            size: 24,
          );
        },
      ),

      labelTextStyle:
          WidgetStateProperty.resolveWith<TextStyle>(
        (states) {
          final selected = states.contains(
            WidgetState.selected,
          );

          return TextStyle(
            fontSize: 12,

            fontWeight: selected
                ? FontWeight.w700
                : FontWeight.w400,

            color: selected
                ? AppColors.primary
                : AppColors.textSecondary,
          );
        },
      ),
    ),

    // =====================================
    // DIVIDER
    // =====================================

    dividerTheme: const DividerThemeData(
      color: AppColors.divider,
      thickness: 1,
      space: 20,
    ),

    // =====================================
    // PROGRESS INDICATOR
    // =====================================

    progressIndicatorTheme:
        const ProgressIndicatorThemeData(
      color: AppColors.primary,
    ),

    // =====================================
    // SNACKBAR
    // =====================================

    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.textPrimary,

      contentTextStyle: const TextStyle(
        color: AppColors.white,
        fontSize: 14,
      ),

      behavior: SnackBarBehavior.floating,

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          AppSpacing.radiusMedium,
        ),
      ),
    ),

    // =====================================
    // CHIP
    // =====================================

    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surface,

      selectedColor: AppColors.primaryLight,

      disabledColor: AppColors.background,

      side: const BorderSide(
        color: AppColors.border,
      ),

      labelStyle: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),

      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 8,
      ),

      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    ),
  );
}
