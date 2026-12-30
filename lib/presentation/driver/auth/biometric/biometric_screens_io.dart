import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:movera/widgets/movera_page.dart';
import 'package:flutter/material.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/biometric/biometric_sign_in.dart';
import 'package:movera/core/auth/signed_out_notice.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/widgets/whole_words_text.dart';
import 'package:movera/widgets/button_label.dart';
import 'package:movera/widgets/movera_auth_colours.dart';

/// Contract v0.18.189 (`contract.json#biometricSignIn.apps`; owner
/// 2026-11-29 "Build now", mockups v5 + flow video "Yes, build"): the opt-in
/// sheet after an SMS sign-in, the unlock screen behind the phone's own scan,
/// the fallback, and the settings switch. Black and white, Apple-simple:
/// a thin Face ID glyph, a title, one short line, one black button, a link.

/// The phone's method in the driver's language (`methodNames`).
String biometricMethodName(BiometricMethod? method) => switch (method) {
  BiometricMethod.faceId => 'Face ID',
  BiometricMethod.touchId => 'Touch ID',
  BiometricMethod.fingerprint => tr.bioMethodFingerprint,
  BiometricMethod.faceUnlock => tr.bioMethodFaceUnlock,
  _ => tr.bioMethodBiometrics,
};

TextStyle _title(BuildContext context) => TextStyle(
  color: AuthPalette.of(context).bioInk,
  fontSize: 22,
  fontWeight: FontWeight.w500,
  letterSpacing: -0.2,
  height: 1.25,
);
TextStyle _body(BuildContext context) => TextStyle(
  color: AuthPalette.of(context).bioGrey,
  fontSize: 15,
  fontWeight: FontWeight.w400,
  height: 1.4,
);

/// The Face ID glyph (four thin corner brackets, eyes, nose, smile); a
/// fingerprint for a phone that signs in with a finger.
class BiometricGlyph extends StatelessWidget {
  const BiometricGlyph({super.key, this.method, this.size = 110, this.color});

  final BiometricMethod? method;
  final double size;

  /// The theme's black ([AuthPalette.bioInk]) when none is given.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? AuthPalette.of(context).bioInk;
    if (method == BiometricMethod.touchId ||
        method == BiometricMethod.fingerprint) {
      return Icon(Icons.fingerprint, size: size, color: color, weight: 200);
    }
    return CustomPaint(size: Size.square(size), painter: _FaceIdPainter(color));
  }
}

class _FaceIdPainter extends CustomPainter {
  _FaceIdPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 96;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset p(double x, double y) => Offset(x * s, y * s);
    final r = Radius.circular(10 * s);
    // Corners.
    canvas.drawPath(
      Path()
        ..moveTo(4 * s, 26 * s)
        ..lineTo(4 * s, 14 * s)
        ..arcToPoint(p(14, 4), radius: r)
        ..lineTo(26 * s, 4 * s),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(70 * s, 4 * s)
        ..lineTo(82 * s, 4 * s)
        ..arcToPoint(p(92, 14), radius: r)
        ..lineTo(92 * s, 26 * s),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(92 * s, 70 * s)
        ..lineTo(92 * s, 82 * s)
        ..arcToPoint(p(82, 92), radius: r)
        ..lineTo(70 * s, 92 * s),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(26 * s, 92 * s)
        ..lineTo(14 * s, 92 * s)
        ..arcToPoint(p(4, 82), radius: r)
        ..lineTo(4 * s, 70 * s),
      paint,
    );
    // Eyes, nose, smile.
    canvas.drawLine(p(32, 34), p(32, 42), paint);
    canvas.drawLine(p(64, 34), p(64, 42), paint);
    canvas.drawPath(
      Path()
        ..moveTo(49 * s, 34 * s)
        ..lineTo(49 * s, 54 * s)
        ..arcToPoint(p(46, 57), radius: Radius.circular(3 * s))
        ..lineTo(43 * s, 57 * s),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(34 * s, 68 * s)
        ..quadraticBezierTo(48 * s, 78 * s, 62 * s, 68 * s),
      paint,
    );
  }

  @override
  bool shouldRepaint(_FaceIdPainter old) => old.color != color;
}

class _BlackButton extends StatelessWidget {
  const _BlackButton({super.key, required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => HeightOrMore(
    width: double.infinity,
    height: 48,
    child: FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AuthPalette.of(context).bioInk,
        foregroundColor: AuthPalette.of(context).onBioInk,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        // The app's own face (labelLarge), smaller and lighter (v5).
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      child: ButtonLabel(label),
    ),
  );
}

/// The one layout of every screen here: glyph, title, line; button, link.
class _BiometricPage extends StatelessWidget {
  const _BiometricPage({
    required this.method,
    required this.title,
    required this.body,
    this.button,
  });

  final BiometricMethod? method;
  final String title;
  final String body;
  final Widget? button;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AuthPalette.of(context).bioPage,
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          children: [
            const Spacer(flex: 3),
            BiometricGlyph(method: method),
            const SizedBox(height: 36),
            Text(title, textAlign: TextAlign.center, style: _title(context)),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: _body(context)),
            const Spacer(flex: 5),
            // The same place for the glyph on every screen, with or without
            // the buttons (behind the system prompt there are none).
            SizedBox(
              height: 104,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [?button],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// After the first SMS sign-in on this phone (at most 2 offers per phone):
/// the Face ID choice screen (owner 2026-12-02 "Yes, build this",
/// [showBiometricChoice]). Never on app start.
Future<void> offerBiometricSignIn(
  BuildContext context, {
  BiometricSignIn? service,
  String? phone,
}) async {
  final bio = service ?? BiometricSignIn.instance;
  if (bio == null) return;
  // A shared phone: another account's Face ID never stays after this sign-in.
  await bio.afterSmsSignIn();
  // v0.18.195 (`apps.quickSignIn`): the masked number for "Välkommen tillbaka".
  if (phone != null) await bio.rememberPhone(phone);
  if (!await bio.shouldOffer()) return;
  // v0.18.195 (`setting.askScreen`): the admin can turn the screen off.
  if (!await bio.reportStatus()) return;
  await bio.offered();
  if (!context.mounted) return;
  await showBiometricChoice(context, bio);
}

/// What the choice screen answered.
enum BiometricChoice { use, never, later }

/// v0.18.195 (owner 2026-12-02 "Yes, build this", mockup
/// plan/screens-2026-12-02/face-id/mockup-faceid-choice-style.png,
/// `contract.json#biometricSignIn.apps.choice`): the full Face ID screen in
/// the Movera design. "Använd Face ID": the system's own scan, then enrol.
/// "Använd inte Face ID": never asked again (the settings switch can still
/// turn it on). "Ställ in senare i Inställningar" or "Tillbaka": asked once
/// more after askAgainDays, then never (owner 2026-12-02 answer 3).
Future<void> showBiometricChoice(
  BuildContext context,
  BiometricSignIn bio,
) async {
  final method = await bio.method();
  if (!context.mounted) return;
  final choice = await Navigator.of(context).push<BiometricChoice>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => BiometricChoiceScreen(
        method: method,
        onUse: () => bio.enable(reason: tr.bioEnableReason),
      ),
    ),
  );
  switch (choice) {
    case BiometricChoice.use:
      // Turned on by the screen itself (the success flow).
      break;
    case BiometricChoice.never:
      await bio.neverAsk();
      // The server learns it, so the one-time push never goes to this person.
      unawaited(bio.reportStatus());
    case BiometricChoice.later:
    case null:
      await bio.later();
      unawaited(bio.reportStatus());
  }
}

TextStyle _choiceFont(
  double size,
  FontWeight weight,
  Color color, {
  double? height,
}) => TextStyle(
  fontFamily: AuthText.fontFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: height,
);

class BiometricChoiceScreen extends StatefulWidget {
  const BiometricChoiceScreen({super.key, required this.method, this.onUse});
  final BiometricMethod? method;

  /// "Använd Face ID": the system scan and enrol; true when it is on. With
  /// it the screen shows the success flow itself (owner 2026-12-02).
  final Future<bool> Function()? onUse;

  @override
  State<BiometricChoiceScreen> createState() => _BiometricChoiceScreenState();
}

class _BiometricChoiceScreenState extends State<BiometricChoiceScreen> {
  BiometricMethod? get method => widget.method;

  /// The system scan runs: the big glyph is faded out (its space kept).
  bool _scanning = false;

  /// The scan worked: "Klart!" in place of the glyph for about 1.5 s.
  bool _done = false;

  /// Owner 2026-12-02 "Yes, build this" (video-faceid-success-text.mp4, the
  /// glyph fully gone per the correction): fade out in 300 ms while the
  /// system scan runs (iOS draws its own in the Dynamic Island); success:
  /// "Klart!" + the green line, 1.5 s, then on; cancel or failure: back.
  Future<void> _use() async {
    final onUse = widget.onUse;
    if (onUse == null) {
      Navigator.of(context).pop(BiometricChoice.use);
      return;
    }
    if (_scanning || _done) return;
    setState(() => _scanning = true);
    final ok = await onUse();
    if (!mounted) return;
    setState(() {
      _scanning = false;
      _done = ok;
    });
    if (!ok) return;
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (mounted) Navigator.of(context).pop(BiometricChoice.use);
  }

  Widget _glyphArea(bool face) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 72),
    child: _done
        ? Column(
            key: const ValueKey('bio-choice-done'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr.bioDoneTitle,
                textAlign: TextAlign.center,
                style: _heading(context),
              ),
              const SizedBox(height: 6),
              Text(
                face ? tr.bioDoneBodyFace : tr.bioDoneBodyFinger,
                textAlign: TextAlign.center,
                style: MoveraPageText.style(
                  15.64,
                  weight: FontWeight.w500,
                  color: MoveraTokens.of(context).success,
                ),
              ),
            ],
          )
        : Center(
            child: AnimatedOpacity(
              key: const ValueKey('bio-choice-glyph'),
              opacity: _scanning ? 0 : 1,
              duration: const Duration(milliseconds: 300),
              // Picture 26: the blue face in a light blue circle.
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: MoveraTokens.of(context).brand.withValues(alpha: .1),
                ),
                alignment: Alignment.center,
                child: face
                    ? MoveraPageIcon(
                        MoveraIcon.faceScanSquare,
                        size: 42,
                        color: MoveraTokens.of(context).brand,
                      )
                    : BiometricGlyph(
                        method: method,
                        color: MoveraTokens.of(context).brand,
                        size: 42,
                      ),
              ),
            ),
          ),
  );

  void _privacy(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AuthPalette.of(context).card,
      title: WholeWordsText(
        tr.bioChoicePrivacyLink(biometricMethodName(method)),
        style: _choiceFont(17, FontWeight.w600, AuthPalette.of(context).ink),
      ),
      content: Text(
        tr.bioPrivacyText,
        key: const ValueKey('bio-choice-privacy-text'),
        style: _choiceFont(
          15,
          FontWeight.w400,
          AuthPalette.of(context).bioText,
          height: 1.45,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            tr.bioChoiceBack,
            style: _choiceFont(
              15,
              FontWeight.w600,
              AuthPalette.of(context).green,
            ),
          ),
        ),
      ],
      // Job 35: from text 1.6 a long dialog scrolls; its buttons stay.
      scrollable: isLargeText(context),
    ),
  );

  static TextStyle _heading(BuildContext context) => MoveraPageText.style(
    22.8,
    weight: FontWeight.w600,
    color: MoveraTokens.of(context).text,
    line: 28.7,
    spacing: -.3,
  );

  @override
  Widget build(BuildContext context) {
    final name = biometricMethodName(method);
    final face = method == null || method!.isFace;
    final grey = MoveraPageText.style(
      14.3,
      color: MoveraTokens.of(context).textSecond,
      line: 19.5,
    );
    // Picture 26 (wall5, approved 24 Dec): white, back over a grey line;
    // the face in a light blue circle, the title, the grey text; Use (blue)
    // and Don't use (white) buttons, the grey lines, the blue privacy
    // link. Same words, keys and answers as before; "Set up later" stays
    // at the bottom (the picture has none, its answer is Back's).
    return Scaffold(
      key: const ValueKey('bio-choice'),
      backgroundColor: MoveraTokens.of(context).surfaceRaised,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: MoveraTokens.of(context).headerLine,
                  width: 1.6,
                ),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    key: const ValueKey('bio-choice-back'),
                    tooltip: tr.bioChoiceBack,
                    onPressed: () =>
                        Navigator.of(context).pop(BiometricChoice.later),
                    icon: MoveraStrokeIcon(
                      MoveraStroke.back,
                      size: 21.5,
                      color: MoveraTokens.of(context).text,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 56, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _glyphArea(face),
                  const SizedBox(height: 18),
                  KeepWordsText(
                    tr.bioQuickButton(name),
                    textAlign: TextAlign.center,
                    style: _heading(context),
                  ),
                  const SizedBox(height: 8),
                  KeepWordsText(
                    face ? tr.bioChoiceBodyFace : tr.bioChoiceBodyFinger,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      15.64,
                      color: MoveraTokens.of(context).textSecond,
                      line: 21.5,
                    ),
                  ),
                  const SizedBox(height: 22),
                  MoveraButton(
                    key: const ValueKey('bio-choice-use'),
                    label: tr.bioChoiceUseTitle(name),
                    onTap: _use,
                  ),
                  const SizedBox(height: 8),
                  MoveraButton.white(
                    key: const ValueKey('bio-choice-no'),
                    label: tr.bioChoiceNoTitle(name),
                    onTap: () =>
                        Navigator.of(context).pop(BiometricChoice.never),
                  ),
                  const SizedBox(height: 10),
                  KeepWordsText(
                    tr.bioOptInBody,
                    textAlign: TextAlign.center,
                    style: grey,
                  ),
                  KeepWordsText(
                    tr.bioChoiceNoLine,
                    textAlign: TextAlign.center,
                    style: grey,
                  ),
                  const SizedBox(height: 4),
                  Center(
                    child: MoveraTextButton(
                      key: const ValueKey('bio-choice-privacy'),
                      label: tr.bioChoicePrivacyLink(name),
                      onTap: () => _privacy(context),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Center(
                child: TextButton(
                  key: const ValueKey('bio-choice-later'),
                  onPressed: () =>
                      Navigator.of(context).pop(BiometricChoice.later),
                  style: TextButton.styleFrom(
                    foregroundColor: MoveraTokens.of(context).textSecond,
                    minimumSize: const Size(44, 44),
                  ),
                  child: KeepWordsText(
                    tr.bioChoiceLater,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      15.64,
                      color: MoveraTokens.of(context).textSecond,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// The old choice card and crossed glyph: unused since picture 26 (24 Dec),
// kept (Rule 21).
// ignore: unused_element
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    // ignore: unused_element_parameter
    super.key,
    required this.leading,
    required this.title,
    required this.line,
    required this.onTap,
  });
  final Widget leading;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    // Owner 2026-12-02: very light grey cards, no shadow.
    color: AuthPalette.of(context).bioTile,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 16, 12, 16),
        child: Row(
          children: [
            SizedBox(width: 36, child: Center(child: leading)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _choiceFont(
                      16,
                      FontWeight.w600,
                      AuthPalette.of(context).ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    style: _choiceFont(
                      14,
                      FontWeight.w400,
                      AuthPalette.of(context).bioText,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: AuthPalette.of(context).bioChevron,
            ),
          ],
        ),
      ),
    ),
  );
}

/// Corner brackets crossed by one line: "Använd inte Face ID".
// ignore: unused_element
class _CrossedGlyph extends StatelessWidget {
  const _CrossedGlyph({required this.size});
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _CrossedPainter());
}

class _CrossedPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF8E8E93)
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width / 18
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final c = w * 0.28;
    final r = w * 0.12;
    for (final corner in [
      Offset.zero,
      Offset(w, 0),
      Offset(0, w),
      Offset(w, w),
    ]) {
      final dx = corner.dx == 0 ? 1.0 : -1.0;
      final dy = corner.dy == 0 ? 1.0 : -1.0;
      final path = Path()
        ..moveTo(corner.dx, corner.dy + dy * c)
        ..lineTo(corner.dx, corner.dy + dy * r)
        ..quadraticBezierTo(corner.dx, corner.dy, corner.dx + dx * r, corner.dy)
        ..lineTo(corner.dx + dx * c, corner.dy);
      canvas.drawPath(path, paint);
    }
    canvas.drawLine(Offset(w * 0.2, w * 0.2), Offset(w * 0.8, w * 0.8), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

enum _Phase { quick, changed, refused, sms }

/// v0.18.195 (owner 2026-12-02 "Yes, build", mockup
/// plan/screens-2026-12-02/face-id/mockup-faceid-v3.png; `contract.json#
/// biometricSignIn.apps.quickSignIn`): what today's sign-in screen gets when
/// this phone keeps a Face ID token. [block] replaces its bottom block;
/// [back] is the small "Logga in med Face ID" tap at the very bottom of
/// today's block after "Annan metod".
class BiometricQuick {
  const BiometricQuick({required this.block, required this.back});
  final Widget Function(VoidCallback onOtherMethod) block;
  final Widget Function(VoidCallback onBack) back;
}

/// With a kept biometric token, today's sign-in screen stays as it is (top
/// art, logo, language, steps) and only its bottom block changes:
/// "Välkommen tillbaka" + the masked number, a black "Logga in med Face ID"
/// button (the system's own scan) and a white "Annan metod" button (today's
/// block, with a small way back). A cancel or a failed scan stays here.
///
/// Owner 2026-12-02: "Yes, automatic" (`apps.autoScan`, admin setting): the
/// scan starts by itself once this screen is fully shown in the foreground,
/// once per showing (no loop). "Blur it" (`apps.scanBlur`): a white frosted
/// blur while the system scan checks. "Yes, build this" (`apps.signingIn`):
/// after the scan, a green spinner, "Loggar in…" and Avbryt while the server
/// signs in; Avbryt or a server error goes back here (an error with a line).
class BiometricUnlockGate extends StatefulWidget {
  const BiometricUnlockGate({
    super.key,
    required this.auth,
    required this.signIn,
    this.service,
    this.onSignedIn,
  });

  final AuthController auth;

  /// Today's sign-in screen; a non-null [BiometricQuick] adds the Face ID block.
  final Widget Function(BiometricQuick? quick) signIn;
  final BiometricSignIn? service;

  /// After the unlock; default `enterDriverApp`.
  final Future<void> Function(BuildContext context)? onSignedIn;

  @override
  State<BiometricUnlockGate> createState() => _BiometricUnlockGateState();
}

class _BiometricUnlockGateState extends State<BiometricUnlockGate> {
  BiometricSignIn? get _bio => widget.service ?? BiometricSignIn.instance;
  _Phase? _phase;
  BiometricMethod? _method;
  String? _phone;
  bool _busy = false;

  /// The system scan checks: the screen is blurred.
  bool _scanning = false;

  /// The scan worked and the server signs in: "Loggar in…" + Avbryt.
  bool _signingIn = false;

  /// Fable round 2 (B3): each run has a number; Avbryt or a newer run makes
  /// the older one stale (its answer only keeps the next token).
  int _runId = 0;

  /// The line under the block: no answer or a server error, a lockout,
  /// broken hardware (Fable round 3 item 24); null: none.
  String? _errorText;

  /// The automatic scan ran (or is waiting) for this showing.
  bool _autoTried = false;
  Future<void>? _inFlight;
  AppLifecycleListener? _lifecycle;

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (_bio != null) unawaited(_start());
  }

  Future<void> _start() async {
    final bio = _bio!;
    // v0.18.195 revoke fix 2 (`apps.endedByMovera`): a session the server
    // ended (not by its own expiry) never offers Face ID; the token goes.
    final refused = SignedOutNotice.refused;
    final reason = SignedOutNotice.refusedReason;
    SignedOutNotice.refused = false;
    SignedOutNotice.refusedReason = null;
    if (!BiometricSignIn.scanAllowedAfter(refused: refused, reason: reason)) {
      await bio.forget();
    }
    if (!await bio.isOn()) {
      if (mounted) setState(() => _phase = _Phase.sms);
      return;
    }
    _method = await bio.method();
    _phone = await bio.maskedPhone();
    final auto = await bio.autoScan();
    if (!mounted) return;
    setState(() => _phase = _Phase.quick);
    // Owner 2026-12-03 "Wait for a tap" (`apps.signedOut`): right after the
    // person's own Logga ut the scan waits for a tap; a cold start scans.
    if (auto && !SignedOutNotice.ownSignOut) _autoStartWhenShown();
  }

  /// Owner 2026-12-02 "Yes, automatic": once the route is fully shown and the
  /// app is in the foreground (iOS shows Face ID only then), once.
  void _autoStartWhenShown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _autoTried || _phase != _Phase.quick) return;
      final animation = ModalRoute.of(context)?.animation;
      if (animation != null && animation.status != AnimationStatus.completed) {
        void shown(AnimationStatus status) {
          if (status != AnimationStatus.completed) return;
          animation.removeStatusListener(shown);
          _autoStartWhenShown();
        }

        animation.addStatusListener(shown);
        return;
      }
      final state = WidgetsBinding.instance.lifecycleState;
      if (state != null && state != AppLifecycleState.resumed) {
        _lifecycle ??= AppLifecycleListener(
          onResume: () {
            _lifecycle?.dispose();
            _lifecycle = null;
            _autoStartWhenShown();
          },
        );
        return;
      }
      _autoTried = true;
      unawaited(_unlock());
    });
  }

  Future<void> _unlock() async {
    if (_busy) return;
    // Fable round 2 (B3): claimed before any await, so a second tap returns
    // here and the same token is never sent twice.
    _busy = true;
    final myRun = ++_runId;
    // A cancelled run still finishing keeps the next token first (S2).
    final previous = _inFlight;
    if (previous != null) {
      // Fable round 4: a spinner while the cancelled one finishes.
      setState(() => _signingIn = true);
      await previous;
    }
    if (!mounted || myRun != _runId) return;
    final run = Completer<void>();
    _inFlight = run.future;
    setState(() {
      _busy = true;
      _scanning = true;
      _signingIn = false;
      _errorText = null;
    });
    final BiometricUnlock result;
    try {
      result = await widget.auth.unlockWithBiometrics(
        _bio!,
        reason: tr.bioSystemReason,
        onScanned: () {
          if (mounted && myRun == _runId) {
            setState(() {
              _scanning = false;
              _signingIn = true;
            });
          }
        },
        // Fable round 5: the screen gone (or Avbryt / a newer run): the
        // answer only keeps the next token, no session opens.
        cancelled: () => !mounted || myRun != _runId,
      );
    } finally {
      run.complete();
      if (identical(_inFlight, run.future)) _inFlight = null;
    }
    // Avbryt or a newer run: this answer only kept the next token.
    if (!mounted || myRun != _runId) return;
    setState(() {
      _busy = false;
      _scanning = false;
      _signingIn = false;
    });
    switch (result.state) {
      case BiometricUnlockState.ok:
        await (widget.onSignedIn ?? enterDriverApp)(context);
      case BiometricUnlockState.off:
        setState(() => _phase = _Phase.sms);
      // A cancel or a failed scan: stay on this screen; a lockout or broken
      // hardware stays too, with a line (Fable round 3 item 24).
      case BiometricUnlockState.cancelled:
        final name = biometricMethodName(_method);
        final line = switch (result.reason) {
          'lockout' => tr.bioScanLocked(name),
          'unavailable' => tr.bioScanUnavailable(name),
          'failed' => tr.bioScanFailed(name),
          _ => null,
        };
        if (line != null && mounted) setState(() => _errorText = line);
      // No answer or a server error: stay, with a short line.
      case BiometricUnlockState.offline:
        setState(() => _errorText = tr.bioSignInError);
      case BiometricUnlockState.changed:
        setState(() => _phase = _Phase.changed);
      case BiometricUnlockState.refused:
        setState(() => _phase = _Phase.refused);
    }
  }

  void _sms() => setState(() => _phase = _Phase.sms);

  /// Avbryt under "Loggar in…": back to the clear screen at once; the answer
  /// still in flight only keeps the next token.
  void _cancelSigningIn() => setState(() {
    _runId++;
    _signingIn = false;
    _scanning = false;
    _busy = false;
  });

  Widget _blurred(Widget screen) => Stack(
    children: [
      screen,
      if (_scanning)
        Positioned.fill(
          child: ClipRect(
            key: const ValueKey('bio-scan-blur'),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: ColoredBox(
                color: AuthPalette.of(context).bioPage.withValues(alpha: 0.45),
              ),
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (_bio == null || _phase == _Phase.sms) return widget.signIn(null);
    final name = biometricMethodName(_method);
    return switch (_phase) {
      // Reading the phone's store (a frame or two): the block's room only.
      null => widget.signIn(
        BiometricQuick(
          // Fable round 3 (item 27): a spinner while the store is read.
          block: (_) => const SizedBox(
            key: ValueKey('bio-quick-loading'),
            height: 220,
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          ),
          back: (_) => const SizedBox.shrink(),
        ),
      ),
      _Phase.quick => _blurred(
        widget.signIn(
          BiometricQuick(
            block: (onOtherMethod) => _signingIn
                ? BiometricSigningInBlock(onCancel: _cancelSigningIn)
                : BiometricQuickBlock(
                    method: _method,
                    maskedPhone: _phone,
                    busy: _busy,
                    error: _errorText,
                    onUnlock: () => unawaited(_unlock()),
                    onOtherMethod: onOtherMethod,
                  ),
            back: (onBack) => BiometricBackLink(method: _method, onTap: onBack),
          ),
        ),
      ),
      _ => KeyedSubtree(
        key: ValueKey(_phase == _Phase.changed ? 'bio-changed' : 'bio-refused'),
        child: _BiometricPage(
          method: _method,
          title: tr.bioUnlockTitle,
          body: _phase == _Phase.changed
              ? tr.bioChangedBody(name)
              : tr.bioRevokedBody(name),
          button: _BlackButton(
            key: const ValueKey('bio-use-sms'),
            label: tr.bioUseSms,
            onPressed: _sms,
          ),
        ),
      ),
    };
  }
}

TextStyle _font(double size, FontWeight weight, Color color) => TextStyle(
  fontFamily: AuthText.fontFamily,
  fontSize: size,
  fontWeight: weight,
  color: color,
);

/// The bottom block (mockup v3 left): Movera's fonts, button radius and colours.
class BiometricQuickBlock extends StatelessWidget {
  const BiometricQuickBlock({
    super.key,
    required this.method,
    required this.maskedPhone,
    required this.busy,
    required this.onUnlock,
    required this.onOtherMethod,
    this.error,
  });

  final BiometricMethod? method;
  final String? maskedPhone;
  final bool busy;

  /// A short line when the last Face ID sign-in failed on the server side.
  final String? error;
  final VoidCallback onUnlock;
  final VoidCallback onOtherMethod;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('bio-quick'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      KeepWordsText(
        tr.bioWelcomeBack,
        style: _font(22, FontWeight.w600, AuthPalette.of(context).ink),
      ),
      if (maskedPhone != null) ...[
        const SizedBox(height: 2),
        Text(
          maskedPhone!,
          key: const ValueKey('bio-quick-phone'),
          style: _font(15, FontWeight.w400, AuthPalette.of(context).muted),
        ),
      ],
      const SizedBox(height: 22),
      if (error != null) ...[
        Text(
          error!,
          key: const ValueKey('bio-quick-error'),
          style: _font(14, FontWeight.w500, AuthPalette.of(context).error),
        ),
        const SizedBox(height: 10),
      ],
      Semantics(
        button: true,
        label: tr.bioQuickButton(biometricMethodName(method)),
        excludeSemantics: true,
        onTap: busy ? null : onUnlock,
        child: HeightOrMore(
          height: 56,
          child: Material(
            color: AuthPalette.of(context).ink,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              key: const ValueKey('bio-quick-unlock'),
              borderRadius: BorderRadius.circular(16),
              onTap: busy ? null : onUnlock,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  BiometricGlyph(
                    method: method,
                    color: AuthPalette.of(context).onButton,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: isLargeText(context)
                        ? ButtonLabel(
                            tr.bioQuickButton(biometricMethodName(method)),
                            style: _font(
                              16,
                              FontWeight.w600,
                              AuthPalette.of(context).onButton,
                            ),
                          )
                        : Text(
                            tr.bioQuickButton(biometricMethodName(method)),
                            overflow: TextOverflow.ellipsis,
                            style: _font(
                              16,
                              FontWeight.w600,
                              AuthPalette.of(context).onButton,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      HeightOrMore(
        height: 52,
        child: OutlinedButton(
          key: const ValueKey('bio-quick-other'),
          onPressed: onOtherMethod,
          style: OutlinedButton.styleFrom(
            foregroundColor: AuthPalette.of(context).ink,
            backgroundColor: AuthPalette.of(context).card,
            side: BorderSide(color: AuthPalette.of(context).line, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: ButtonLabel(
            tr.bioOtherMethod,
            style: _font(16, FontWeight.w600, AuthPalette.of(context).ink),
          ),
        ),
      ),
    ],
  );
}

/// Owner 2026-12-02 (mockup-faceid-login-flow-wait.png, `apps.signingIn`):
/// the bottom block while the server signs in after the scan: a green
/// spinner, "Loggar in…" and a white Avbryt button.
class BiometricSigningInBlock extends StatelessWidget {
  const BiometricSigningInBlock({super.key, required this.onCancel});
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('bio-signing-in'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 8),
      Center(
        child: SizedBox(
          width: 34,
          height: 34,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            color: AuthPalette.of(context).green,
          ),
        ),
      ),
      const SizedBox(height: 14),
      Text(
        tr.bioSigningIn,
        textAlign: TextAlign.center,
        style: _font(17, FontWeight.w600, AuthPalette.of(context).ink),
      ),
      const SizedBox(height: 22),
      HeightOrMore(
        height: 52,
        child: OutlinedButton(
          key: const ValueKey('bio-signing-in-cancel'),
          onPressed: onCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: AuthPalette.of(context).ink,
            backgroundColor: AuthPalette.of(context).card,
            side: BorderSide(color: AuthPalette.of(context).line, width: 1.2),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: ButtonLabel(
            tr.bioSigningInCancel,
            style: _font(16, FontWeight.w600, AuthPalette.of(context).ink),
          ),
        ),
      ),
    ],
  );
}

/// The small "Logga in med Face ID" tap at the very bottom of today's block.
class BiometricBackLink extends StatelessWidget {
  const BiometricBackLink({
    super.key,
    required this.method,
    required this.onTap,
  });
  final BiometricMethod? method;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      key: const ValueKey('bio-back-to-quick'),
      onPressed: onTap,
      style: TextButton.styleFrom(foregroundColor: AuthPalette.of(context).ink),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          BiometricGlyph(method: method, size: 18),
          const SizedBox(width: 8),
          Text(
            tr.bioQuickButton(biometricMethodName(method)),
            style: _font(14, FontWeight.w600, AuthPalette.of(context).ink),
          ),
        ],
      ),
    ),
  );
}

/// v0.18.195 (owner 2026-12-02 "Yes, build this", `apps.askSignedIn`): a
/// person already signed in who was never asked gets the Face ID choice
/// screen ONCE on the next app open; after it only askAgain (once more after
/// askAgainDays) applies; never over another screen.
Future<void> askBiometricOnOpen(
  BuildContext context, {
  BiometricSignIn? service,
}) async {
  final bio = service ?? BiometricSignIn.instance;
  if (bio == null) return;
  // v0.18.195 (`status`): every open with a session tells the server what
  // this phone can do; the answer says whether the screen may be shown.
  final askScreen = await bio.reportStatus();
  if (!askScreen || !await bio.shouldAskOnOpen()) return;
  if (!context.mounted) return;
  // Fable round 3 (item 29): never over another screen (an active trip);
  // not used up, so it comes on a later open on Home.
  if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
  await bio.askedOnOpen();
  if (!context.mounted) return;
  await showBiometricChoice(context, bio);
}

/// v0.18.195 (owner 2026-12-02, `contract.json#biometricSignIn.invitePush`):
/// a tap on the one-time "Logga in med Face ID" push opens the choice screen
/// (nothing when Face ID is already on). False when nothing could open.
Future<bool> openBiometricChoiceFromPush(
  BuildContext? context, {
  BiometricSignIn? service,
}) async {
  final bio = service ?? BiometricSignIn.instance;
  if (bio == null || context == null || !context.mounted) return false;
  if (await bio.isOn()) return true;
  if (!context.mounted) return false;
  await showBiometricChoice(context, bio);
  return true;
}

/// Home when the app opened with a kept session: [askBiometricOnOpen] once,
/// after the first frame.
class BiometricAskOnOpen extends StatefulWidget {
  const BiometricAskOnOpen({super.key, required this.child, this.service});
  final Widget child;
  final BiometricSignIn? service;

  @override
  State<BiometricAskOnOpen> createState() => _BiometricAskOnOpenState();
}

class _BiometricAskOnOpenState extends State<BiometricAskOnOpen> {
  @override
  void initState() {
    super.initState();
    if ((widget.service ?? BiometricSignIn.instance) == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(askBiometricOnOpen(context, service: widget.service));
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Settings: "Logga in med Face ID". On: the scan, then the token is kept.
/// Off: the server forgets this phone and the token goes. Hidden on the web,
/// in the demo and on a phone with no biometrics.
class BiometricSettingRow extends StatefulWidget {
  const BiometricSettingRow({super.key, this.service});
  final BiometricSignIn? service;

  @override
  State<BiometricSettingRow> createState() => _BiometricSettingRowState();
}

class _BiometricSettingRowState extends State<BiometricSettingRow> {
  BiometricSignIn? get _bio => widget.service ?? BiometricSignIn.instance;
  BiometricMethod? _method;
  bool _on = false;
  bool _ready = false;

  /// Fable round 3 (item 28): hidden when the country has Face ID off.
  bool _countryOn = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  Future<void> _read() async {
    final bio = _bio;
    if (bio == null) return;
    final method = await bio.method();
    final on = await bio.isOn();
    final countryOn = await bio.countryOn();
    if (!mounted) return;
    setState(() {
      _countryOn = countryOn;
      _method = method;
      _on = on;
      _ready = true;
    });
  }

  Future<void> _set(bool value) async {
    final bio = _bio;
    if (bio == null || _busy) return;
    setState(() => _busy = true);
    if (value) {
      final ok = await bio.enable(reason: tr.bioEnableReason);
      // Fable round 3 (item 28): a failed turn-on says so.
      if (!ok && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(tr.bioSwitchFailed(biometricMethodName(_method))),
          ),
        );
      }
    } else {
      await bio.disable();
    }
    final on = await bio.isOn();
    if (!mounted) return;
    setState(() {
      _on = on;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_bio == null || !_ready || _method == null || !_countryOn) {
      return const SizedBox.shrink();
    }
    // Dark mode G7: the row follows the mode (light = today).
    final k = MoveraTokens.of(context);
    return Padding(
      key: const ValueKey('settings-biometric'),
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: BiometricGlyph(
                method: _method,
                size: 22,
                color: k.textBlack,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr.bioSettingRow(biometricMethodName(_method)),
              style: TextStyle(
                color: k.bioRowInk,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          // Fable round 3 (item 27): a spinner while it turns on or off.
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: SizedBox(
                key: ValueKey('settings-biometric-busy'),
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          Switch(
            key: const ValueKey('settings-biometric-switch'),
            value: _on,
            activeTrackColor: k.textBlack,
            // Light: Material's own thumb, as today; dark: the dark ground.
            activeThumbColor: Theme.of(context).brightness == Brightness.dark
                ? k.surface
                : null,
            onChanged: _busy ? null : _set,
          ),
        ],
      ),
    );
  }
}
