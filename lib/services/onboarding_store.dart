/// In-memory store for data collected during the post-registration
/// onboarding flow. Not persisted yet (no backend wiring) — values only
/// live for the running session.
class OnboardingStore {
  OnboardingStore._();

  static final OnboardingStore instance = OnboardingStore._();

  /// Email of the caregiver / person-in-charge the user linked during
  /// onboarding. Null when they chose to set it up later.
  String? picEmail;
}
