/// Global low-end performance switches. Kept dependency-free so theme,
/// image and background layers can read it without importing the app shell.
class PerfMode {
  static bool potato = false;

  /// Multiplier applied to image decode widths. Lower = less memory/CPU.
  static double imageScale = 1.0;

  static void setPotato(bool enabled) {
    potato = enabled;
    imageScale = enabled ? 0.7 : 1.0;
  }
}
