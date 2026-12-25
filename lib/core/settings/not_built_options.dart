/// Owner 2026-12-25: a choice that is not built yet is not shown (it used to
/// say "coming soon"). The one switch per choice, as [SafetyAudioOption] is
/// for the audio recording; set it to true when the choice works. Its rows,
/// words and dialogs stay in the code.
abstract final class NotBuiltOptions {
  /// The driver's own trip link: "Share trip" and "Automatic trip sharing".
  static bool get tripSharing => _tripSharing;

  /// Accessibility › Hearing: telling riders that he is deaf or hard of
  /// hearing.
  static bool get hearing => _hearing;

  static const bool _tripSharing = false;
  static const bool _hearing = false;
}
