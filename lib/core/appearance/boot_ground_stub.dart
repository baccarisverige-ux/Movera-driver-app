/// Phones: nothing to remember (the launch screen is native).
void rememberBootGround(String look) {}

/// Phones: the saved start look is taken away (the dark-mode flag is off).
void forgetBootGround() {}

/// Phones: main() starts (the boot trace's clock).
void markBootStart() {}

/// Phones: main() is about to call runApp (one boot trace line).
void traceBootDone() {}
