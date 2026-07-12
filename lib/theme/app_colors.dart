import 'package:flutter/material.dart';

/// App-specific colors the two-color [ColorScheme] does not carry.
///
/// A push-up app is full of "how did it go" signals — a set met, a workout
/// missed — that map to success/danger, not to primary/secondary. Holding them
/// in a [ThemeExtension] keeps them out of the widgets as literals and lets a
/// test read them back from the theme, the same reason the screens read their
/// accents from [ColorScheme].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.success,
    required this.onSuccess,
    required this.danger,
  });

  /// A goal met: a completed set, a workout at or above 100%.
  final Color success;

  /// Legible against [success].
  final Color onSuccess;

  /// A destructive action or a shortfall: clearing history, a missed target.
  final Color danger;

  /// The accent for a completion rate, worst to best: below 75% is [danger],
  /// up to 100% is warning, at or above 100% is [success].
  Color forCompletionRate(double rate, ColorScheme scheme) {
    if (rate >= 100) return success;
    if (rate >= 75) return scheme.secondary;
    return danger;
  }

  @override
  AppColors copyWith({Color? success, Color? onSuccess, Color? danger}) =>
      AppColors(
        success: success ?? this.success,
        onSuccess: onSuccess ?? this.onSuccess,
        danger: danger ?? this.danger,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

/// Reads [AppColors] from the theme, falling back to the app's dark values so a
/// widget test that omits the extension still renders.
extension AppColorsContext on BuildContext {
  AppColors get appColors =>
      Theme.of(this).extension<AppColors>() ?? _fallback;

  static const _fallback = AppColors(
    success: Colors.green,
    onSuccess: Colors.white,
    danger: Colors.red,
  );
}
