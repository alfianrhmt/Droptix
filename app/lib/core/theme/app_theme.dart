import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';
import 'app_text_styles.dart';

/// Kurva geser ringkas untuk bottom sheet di Droptix.
const AnimationStyle kSheetAnimationStyle = AnimationStyle(
  duration: Duration(milliseconds: 220),
  reverseDuration: Duration(milliseconds: 180),
  curve: Curves.easeOutCubic,
  reverseCurve: Curves.easeInCubic,
);

/// Transisi halaman Material 3 Shared-Axis Horizontal (2 fase bersih):
/// - Fase 1 (0–35%): halaman lama geser sangat tipis ke kiri (-4%) sambil fade-out habis.
/// - Fase 2 (30–100%): halaman baru geser tipis dari kanan (+4%) sambil fade-in masuk.
/// Karena kedua `AppBackground` tidak saling menumpuk saat semi-transparan,
/// tidak pernah muncul garis vertikal tepi maupun teks yang bertabrakan.
class _SubtleGlidePageTransitionsBuilder extends PageTransitionsBuilder {
  const _SubtleGlidePageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // Fase masuk halaman baru (Push: t=0.35..1.0; Pop keluar dulu: t=1.0..0.65)
    final inCurve = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.65, 1.0, curve: Curves.easeOutCubic),
    );
    final inSlide = Tween<Offset>(
      begin: const Offset(0.04, 0.0),
      end: Offset.zero,
    ).animate(inCurve);

    // Fase keluar halaman lama (Push keluar dulu: t=0.0..0.35; Pop masuk balik: t=0.65..0.0)
    final outCurve = CurvedAnimation(
      parent: secondaryAnimation,
      curve: const Interval(0.0, 0.35, curve: Curves.easeInCubic),
      reverseCurve: const Interval(0.0, 0.65, curve: Curves.easeInCubic),
    );
    final outOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(outCurve);
    final outSlide = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(-0.04, 0.0),
    ).animate(outCurve);

    return FadeTransition(
      opacity: outOpacity,
      child: SlideTransition(
        position: outSlide,
        child: FadeTransition(
          opacity: inCurve,
          child: SlideTransition(
            position: inSlide,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Membangun [ThemeData] gelap Droptix.
ThemeData buildAppTheme() {
  final base = ThemeData.dark(useMaterial3: true);

  return base.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final platform in TargetPlatform.values)
          platform: const _SubtleGlidePageTransitionsBuilder(),
      },
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.surface,
      modalBarrierColor: Colors.black.withValues(alpha: 0.62),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppColors.hairline),
      ),
    ),
    colorScheme: ColorScheme.dark(
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.primary,
      onSecondary: AppColors.onPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.urgent,
      onError: AppColors.textPrimary,
      outline: AppColors.outlineTeal,
    ),
    textTheme: GoogleFonts.plusJakartaSansTextTheme(base.textTheme).copyWith(
      displayLarge: AppTextStyles.titleLarge,
      displayMedium: AppTextStyles.titleMedium,
      bodyLarge: AppTextStyles.body,
      bodyMedium: AppTextStyles.bodySmall,
      labelLarge: AppTextStyles.label,
      labelSmall: AppTextStyles.caption,
    ),
    dividerColor: AppColors.divider,
    dividerTheme: const DividerThemeData(color: AppColors.divider),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return AppTextStyles.caption.copyWith(
          fontSize: 10.5,
          color: active ? AppColors.primary : AppColors.textSecondary,
          fontWeight: active ? FontWeight.w600 : FontWeight.w500,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final active = states.contains(WidgetState.selected);
        return IconThemeData(
          color: active ? AppColors.primary : AppColors.textSecondary,
          size: 22,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surfaceHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      hintStyle: AppTextStyles.body.copyWith(color: AppColors.textSecondary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        textStyle: AppTextStyles.label,
        minimumSize: const Size.fromHeight(52),
        shape: const StadiumBorder(),
        elevation: 0,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: AppTextStyles.titleMedium,
      iconTheme: const IconThemeData(color: AppColors.textPrimary),
    ),
  );
}

