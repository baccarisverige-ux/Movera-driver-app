/// v0.18.198 (`contract.json#reopenGrace`): what Home does once a quick
/// reopen's resume may run (the server said resumeOnline).
enum ReopenResumeStep {
  /// Nothing: already online or going online, or a trip owns the state.
  skip,

  /// The usual Go online (the server already holds him online).
  goOnline,

  /// Offline + the restart card (decision 3): the resume cannot run.
  offline,
}

/// [homeCovered]: another route or sheet is above Home (the app-update
/// sheet opens on the first frame); it never stops the resume (kept for the
/// trace and the test).
ReopenResumeStep reopenResumeStep({
  required bool mounted,
  required bool tripCheckDone,
  required bool onlineOrGoing,
  required bool tripHeld,
  required bool homeCovered,
}) {
  if (!mounted || !tripCheckDone) return ReopenResumeStep.offline;
  if (onlineOrGoing) return ReopenResumeStep.skip;
  // Fable round 2: a sheet above Home (the app-update sheet on the first
  // frame) is no reason to drop the resume; only a held trip owns the state.
  if (tripHeld) return ReopenResumeStep.skip;
  return ReopenResumeStep.goOnline;
}
