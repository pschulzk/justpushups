/// The spacing scale.
///
/// One source for the gaps and insets the app repeats, so vertical rhythm stays
/// even and a change to it lands everywhere at once. The steps are a rough
/// 4-point scale; reach for the nearest one rather than inventing a new value.
abstract final class AppSpacing {
  /// 4 — hairline gaps, e.g. between a stat and its label.
  static const xxs = 4.0;

  /// 8 — tight gaps within a row.
  static const xs = 8.0;

  /// 12 — the gap between list rows.
  static const sm = 12.0;

  /// 16 — the default gap, and the standard card/screen inset.
  static const md = 16.0;

  /// 20 — between stacked cards.
  static const lg = 20.0;

  /// 24 — between sections.
  static const xl = 24.0;

  /// 32 — above a primary action.
  static const xxl = 32.0;
}
