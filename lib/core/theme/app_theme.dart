import 'package:animal/core/theme/app_colors.dart';
import 'package:animal/core/theme/app_spacing.dart';
import 'package:animal/core/theme/app_text_styles.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

ThemeData buildLightTheme() =>
    _buildTheme(AppColors.light, AppColors.lightStatus);

ThemeData buildDarkTheme() => _buildTheme(AppColors.dark, AppColors.darkStatus);

/// A 3px ring drawn inside a control while it has keyboard focus.
WidgetStateProperty<BorderSide?> _focusRing(Color color) =>
    WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.focused)
          ? BorderSide(color: color, width: 3)
          : null,
    );

ThemeData _buildTheme(ColorScheme scheme, StatusColors status) {
  final textTheme = AppTextStyles.build(scheme);
  final dark = scheme.brightness == Brightness.dark;
  final pill = BorderRadius.circular(AppRadius.pill);
  final control = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadius.button),
  );
  final focusTint = scheme.primary.withValues(alpha: 0.16);
  final softShadow = scheme.shadow.withValues(alpha: dark ? 0.6 : 0.5);

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    extensions: [status],
    textTheme: textTheme,
    fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
    scaffoldBackgroundColor: scheme.surface,
    focusColor: focusTint,
    cardTheme: CardThemeData(
      elevation: dark ? 2 : 4,
      shadowColor: softShadow,
      surfaceTintColor: AppColors.transparent,
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    appBarTheme: AppBarTheme(
      centerTitle: false,
      toolbarHeight: 64,
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: textTheme.titleLarge,
    ),
    navigationBarTheme: NavigationBarThemeData(
      elevation: 0,
      height: 72,
      backgroundColor: scheme.surfaceContainerLow,
      indicatorColor: scheme.primaryContainer,
      indicatorShape: const StadiumBorder(),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? scheme.onPrimaryContainer
              : scheme.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return AppTextStyles.withWeight(
          textTheme.labelSmall!,
          selected ? FontWeight.w700 : FontWeight.w600,
        ).copyWith(
          color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
        );
      }),
    ),
    tabBarTheme: TabBarThemeData(
      indicator: BoxDecoration(color: scheme.primary, borderRadius: pill),
      indicatorSize: TabBarIndicatorSize.tab,
      dividerHeight: 0,
      labelColor: scheme.onPrimary,
      unselectedLabelColor: scheme.onSurface,
      labelStyle: textTheme.labelLarge,
      unselectedLabelStyle: textTheme.labelLarge,
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? focusTint
            : scheme.primary.withValues(alpha: 0.08),
      ),
      splashBorderRadius: pill,
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: WidgetStateBorderSide.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? BorderSide(color: scheme.primary, width: 3)
            : BorderSide.none,
      ),
      backgroundColor: scheme.surfaceContainer,
      selectedColor: scheme.primary,
      disabledColor: scheme.surfaceContainer,
      checkmarkColor: scheme.onPrimary,
      showCheckmark: true,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      labelStyle: WidgetStateTextStyle.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        final disabled = states.contains(WidgetState.disabled);
        return AppTextStyles.withWeight(
          textTheme.labelLarge!,
          selected ? FontWeight.w700 : FontWeight.w600,
        ).copyWith(
          color: selected
              ? scheme.onPrimary
              : disabled
              ? scheme.onSurfaceVariant
              : scheme.onSurface,
        );
      }),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        side: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.focused)
              ? BorderSide(color: scheme.primary, width: 3)
              : BorderSide.none,
        ),
        visualDensity: VisualDensity.compact,
        minimumSize: const WidgetStatePropertyAll(Size(64, 40)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        ),
        elevation: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? 1 : 0,
        ),
        shadowColor: WidgetStatePropertyAll(softShadow),
        surfaceTintColor: const WidgetStatePropertyAll(AppColors.transparent),
        textStyle: WidgetStateProperty.resolveWith(
          (states) => AppTextStyles.withWeight(
            textTheme.labelLarge!,
            states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w600,
          ),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.surfaceContainerLow
              : scheme.surfaceContainer,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onSurface
              : scheme.onSurfaceVariant,
        ),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style:
          FilledButton.styleFrom(
            minimumSize: const Size(64, 52),
            padding: const EdgeInsets.symmetric(horizontal: 28),
            shape: control,
            textStyle: textTheme.titleMedium,
          ).copyWith(
            side: _focusRing(scheme.primaryContainer),
            shadowColor: WidgetStatePropertyAll(
              scheme.primary.withValues(alpha: dark ? 0.8 : 1),
            ),
            elevation: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) return 0;
              if (states.contains(WidgetState.pressed)) return 1;
              return 4;
            }),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style:
          OutlinedButton.styleFrom(
            minimumSize: const Size(64, 52),
            padding: const EdgeInsets.symmetric(horizontal: 28),
            shape: control,
            textStyle: textTheme.titleMedium,
          ).copyWith(
            side: WidgetStateProperty.resolveWith(
              (states) => BorderSide(
                color: states.contains(WidgetState.focused)
                    ? scheme.primary
                    : scheme.outline,
                width: states.contains(WidgetState.focused) ? 3 : 1.5,
              ),
            ),
          ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        shape: control,
        textStyle: textTheme.titleMedium,
      ).copyWith(side: _focusRing(scheme.primary)),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        side: _focusRing(scheme.primary),
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      constraints: const BoxConstraints(minHeight: 52),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: AppSpacing.md,
      ),
      hintStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      border: _inputBorder(BorderSide.none),
      enabledBorder: _inputBorder(BorderSide.none),
      focusedBorder: _inputBorder(BorderSide(color: scheme.primary, width: 3)),
      errorBorder: _inputBorder(BorderSide(color: scheme.error, width: 2)),
      focusedErrorBorder: _inputBorder(
        BorderSide(color: scheme.error, width: 3),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      modalBackgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: AppColors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      dragHandleSize: const Size(40, 4),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: AppColors.transparent,
      shadowColor: softShadow,
      elevation: dark ? 3 : 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.hero),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surfaceContainerLow,
      surfaceTintColor: AppColors.transparent,
      shadowColor: softShadow,
      elevation: dark ? 2 : 4,
      menuPadding: const EdgeInsets.symmetric(vertical: 6),
      textStyle: AppTextStyles.withWeight(
        textTheme.bodyLarge!,
        FontWeight.w500,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.menu),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: AppTextStyles.withWeight(
        textTheme.bodyMedium!,
        FontWeight.w600,
      ).copyWith(color: scheme.onInverseSurface),
      actionTextColor: scheme.inversePrimary,
      disabledActionTextColor: scheme.onInverseSurface.withValues(alpha: 0.5),
      closeIconColor: scheme.onInverseSurface,
      elevation: 3,
      shape: control,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(AppColors.iconLight),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? scheme.primary
            : scheme.surfaceContainerHigh,
      ),
      trackOutlineColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.transparent
            : scheme.outline,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    listTileTheme: ListTileThemeData(iconColor: scheme.onSurfaceVariant),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainer,
      linearMinHeight: 10,
      borderRadius: pill,
      trackGap: 4,
      stopIndicatorRadius: 0,
    ),
  );
}

OutlineInputBorder _inputBorder(BorderSide side) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(AppRadius.pill),
  borderSide: side,
);
