/// Shared breakpoints for the adaptive layout (project convention).
///
/// Base editor rule: below [sidebarMin] the side panel does not fit
/// comfortably (≈340px panel + minimum space to write) → it switches to the
/// "dock" layout at the bottom, as in the mockup.
abstract final class Breakpoints {
  /// Minimum width to show the panel as a sidebar on the right.
  static const double sidebarMin = 720;

  /// Generic "compact" threshold (phones in portrait).
  static const double compact = 600;
}
