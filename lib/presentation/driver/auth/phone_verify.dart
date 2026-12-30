import 'package:movera/core/api/api_error.dart';
import 'package:movera/presentation/driver/auth/biometric/biometric_screens.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:movera/core/auth/auth_controller.dart';
import 'package:movera/core/auth/auth_error_message.dart';
import 'package:movera/core/auth/auth_repository.dart';
import 'package:movera/core/auth/otp_challenge.dart';
import 'package:movera/core/auth/phone_country.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/presentation/driver/auth/auth_navigation.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_controls.dart';
import 'package:movera/presentation/driver/auth/widgets/slow_server_note.dart';
import 'package:movera/widgets/keep_above_keyboard.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:movera/widgets/owned_route_exit.dart';
import 'package:movera/widgets/movera_auth_colours.dart';
import 'package:movera/widgets/movera_page.dart';
import 'package:movera/presentation/driver/auth/code_top_bar.dart';
import 'package:pinput/pinput.dart';

/// Step 2: enter the code. It has as many boxes as the server says
/// ([OtpChallenge.codeLength]: 4 for a test number's code, 6 for a code
/// sent by SMS, contract v0.18.133). The last digit sends it (Verify also
/// unlocks then); a wrong code empties the boxes; resend unlocks when the
/// server's retry window has passed.
class DriverPhoneVerification extends StatefulWidget {
  /// Whether this build runs in a browser (tests set it).
  @visibleForTesting
  static bool? debugWeb;

  /// iPhone Safari (and Chrome on Android) open the keyboard only for a
  /// field the driver taps: a field the page focuses by itself gets no
  /// keyboard, and the first tap then lands on a field that is already
  /// focused, so nothing happens until a tap elsewhere and a second tap
  /// (owner, live test 2026-10-26). In a browser the code field waits for
  /// the tap; the installed apps open the keyboard at once.
  static bool get autofocusCode => !(debugWeb ?? kIsWeb);

  /// Owner 2026-10-29, decision 9b: in a browser EVERY tap on the code
  /// field must open the keyboard, also when the field still has focus
  /// (after a wrong code, after "Resend code", after the keyboard was
  /// closed by a swipe or a tap outside). A tap on a focused field asks
  /// for nothing new, so the browser keeps its keyboard closed; the tap
  /// therefore lets go of the focus and takes it again, inside the tap.
  static bool get refocusOnTap => debugWeb ?? kIsWeb;

  const DriverPhoneVerification({
    super.key,
    this.challenge,
    this.controller,
    this.clock,
  });

  final OtpChallenge? challenge;

  /// Null: the app root's controller ([DriverRuntimeScope.auth]).
  final AuthController? controller;

  /// The wall clock the resend window is measured on (tests).
  final DateTime Function()? clock;

  @override
  State<DriverPhoneVerification> createState() =>
      _DriverPhoneVerificationState();
}

class _DriverPhoneVerificationState extends State<DriverPhoneVerification> {
  final _pin = TextEditingController();
  final _pinFocus = FocusNode();
  OtpChallenge? _challenge;
  int _secondsUntilResend = 0;
  Timer? _ticker;
  bool _submitting = false;
  bool _resending = false;
  String? _error;
  String? _info;

  /// Owner decision 3: 5 wrong codes spent the code; the resend control is
  /// highlighted until a new code is sent.
  bool _tooManyWrong = false;

  AuthController? get _auth => widget.controller ?? authControllerOf(context);

  String? get _phone => _challenge?.phone;

  /// How many boxes: the challenge's code length (4 with no challenge).
  int get _codeLength =>
      _challenge?.codeLength ?? OtpChallenge.defaultCodeLength;

  bool _complete(String code) =>
      AuthRepository.isValidCode(code, length: _codeLength);

  @override
  void initState() {
    super.initState();
    _challenge = widget.challenge;
    final challenge = _challenge;
    if (challenge != null) _startResendWindow(challenge.retryAfter);
    _pin.addListener(_pinChanged);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pin.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  void _pinChanged() {
    setState(() {
      // "Too many wrong tries" stays until a new code is sent.
      if (_error != null && !_tooManyWrong) _error = null;
    });
  }

  /// Counts the server's retry window down once a second.
  ///
  /// A suspended app or a throttled web tab fires the timer once after a
  /// long gap, so the wait left is measured, not counted per callback:
  /// whichever of the wall clock and the timer's own tick count has seen
  /// more time pass.
  /// Contract v0.18.14 `otp_locked_today`: Send code stays off for the
  /// server's wait (and no code is taken meanwhile).
  void _lockedToday(Object error) {
    if (!isLockedToday(error)) return;
    _tooManyWrong = true;
    if (error is ApiError && error.retryAfter != null) {
      _startResendWindow(error.retryAfter!);
    }
  }

  void _startResendWindow(Duration wait) {
    _ticker?.cancel();
    final seconds = wait.inSeconds + (wait.inMilliseconds % 1000 == 0 ? 0 : 1);
    _secondsUntilResend = seconds;
    if (seconds <= 0) return;
    final now = widget.clock ?? DateTime.now;
    final allowedAt = now().add(Duration(seconds: seconds));
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      final byClock = allowedAt.difference(now()).inMilliseconds;
      final left = min(seconds - timer.tick, (byClock / 1000).ceil());
      setState(() => _secondsUntilResend = max(0, left));
      if (_secondsUntilResend <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    if (_resending) return;
    final phone = _phone?.trim();
    final auth = _auth;
    if (phone == null || phone.isEmpty || auth == null) {
      setState(() => _error = tr.authReenterPhone);
      return;
    }
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      final next = await auth.requestCode(phone);
      if (!mounted) return;
      _pin.clear();
      setState(() {
        _challenge = next;
        _info = tr.authNewCodeSent;
        _tooManyWrong = false;
      });
      _startResendWindow(next.retryAfter);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(error, AuthAction.sendCode));
      _lockedToday(error);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _verify() async {
    if (_submitting) return;
    final challenge = _challenge;
    final code = _pin.text.trim();
    final auth = _auth;
    if (challenge == null || auth == null) {
      setState(() => _error = tr.authRequestNewCode);
      return;
    }
    // No device-clock expiry check: the server answers 410 for an expired
    // code and authErrorMessage says so.
    if (!_complete(code)) return;
    // Contract v0.18.5 G1-B3: after "Too many wrong tries" this code
    // session is spent; only Send new code goes on.
    if (_tooManyWrong) return;
    setState(() {
      _submitting = true;
      _error = null;
      _info = null;
    });
    try {
      await auth.verify(challenge: challenge, code: code);
      if (!mounted) return;
      _ticker?.cancel();
      // v0.18.189 (contract.json#biometricSignIn.apps.offer): after an SMS
      // sign-in, "Använd Face ID nästa gång?" (at most twice per phone).
      await offerBiometricSignIn(context, phone: challenge.phone);
      if (!mounted) return;
      // enterDriverApp decides: the details screen for a new or still
      // pending driver, else Home.
      await enterDriverApp(context);
    } catch (error) {
      if (!mounted) return;
      // Contract v0.18.2 `auth.codeClearOnWrong` (owner 2026-10-30, "Clear
      // boxes"): a wrong code empties the boxes (before the error is set,
      // so the emptying does not take the error line away) and the field
      // keeps its focus for the next code.
      if (isWrongCode(error) || isTooManyWrongCodes(error)) {
        _pin.clear();
        if (!_pinFocus.hasFocus) _pinFocus.requestFocus();
      }
      setState(() {
        _error = authErrorMessage(error, AuthAction.verifyCode);
        if (isTooManyWrongCodes(error)) _tooManyWrong = true;
      });
      _lockedToday(error);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = _phone;
    final complete = _complete(_pin.text.trim());
    // No way back while the code is being checked: leaving here would
    // unmount the screen that opens the app once the verify signs the
    // driver in.
    return PopScope(
      canPop: !_submitting,
      child: _content(context, phone, complete),
    );
  }

  Widget _content(BuildContext context, String? phone, bool complete) {
    final six = _codeLength == OtpChallenge.smsCodeLength;
    final grey = MoveraPageText.style(
      15.64,
      color: MoveraTokens.of(context).textSecond,
    );
    // Picture 18 (wall4, approved 24 Dec): a white page, back, the step
    // dots in blue and the language at the top over a line; the heading,
    // the two grey lines, the code boxes filled grey (the one being typed
    // in blue), the boxes' name under them, Verify, the resend line and the
    // note, all centred. The first sign-in screen (17) keeps AuthScaffold.
    return Scaffold(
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
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 10),
                child: CodeTopBar(
                  step: 2,
                  totalSteps: 3,
                  onBack: () => maybePopOwned(context),
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                30,
                20,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: KeepWordsText(
                      '${tr.authEnterYourCodeHead}${tr.authEnterYourCodeAccent}',
                      style: MoveraPageText.style(
                        22.8,
                        weight: FontWeight.w600,
                        color: MoveraTokens.of(context).text,
                        line: 28.7,
                        spacing: -.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  KeepWordsText(tr.authCodeSentToPhone, style: grey),
                  if (phone != null && phone.trim().isNotEmpty)
                    KeepWordsText(
                      '${tr.authSentTo}${displayPhoneNumber(phone.trim())}',
                      style: grey,
                    ),
                  const SizedBox(height: 18),
                  // Owner G1-B6: the code boxes have a name for a screen reader.
                  Semantics(
                    label: six
                        ? tr.authCodeFieldLabelSix
                        : tr.authCodeFieldLabel,
                    child: _codeBoxes(),
                  ),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: KeepWordsText(
                      six ? tr.authCodeFieldLabelSix : tr.authCodeFieldLabel,
                      style: MoveraPageText.style(
                        14.3,
                        color: MoveraTokens.of(context).textSecond,
                      ),
                    ),
                  ),
                  if (_error != null) AuthErrorText(_error!),
                  if (_info != null && _error == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _info!,
                          textAlign: TextAlign.center,
                          style: MoveraPageText.style(
                            14.3,
                            color: MoveraTokens.of(context).success,
                          ),
                        ),
                      ),
                    ),
                  SlowServerNote(busy: _submitting || _resending),
                  const SizedBox(height: 18),
                  // Owner 2026-10-30 (keyboard video): Verify stays visible
                  // just above the keyboard.
                  KeepAboveKeyboard(
                    child: MoveraButton(
                      key: const ValueKey('auth-verify'),
                      label: tr.authVerify,
                      busy: _submitting,
                      // Contract v0.18.5 G1-B3 (owner "Fix it"): Verify is off
                      // once the 5th wrong code says "Too many wrong tries".
                      onTap: complete && !_tooManyWrong ? _verify : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(child: _resendRow()),
                  const SizedBox(height: 14),
                  KeepWordsText(
                    tr.authNeverAskCode,
                    textAlign: TextAlign.center,
                    style: MoveraPageText.style(
                      13.4,
                      color: MoveraTokens.of(context).textSecond,
                      line: 19.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The width of one code box. Four boxes keep their 68 (as before); six
  /// share the row, at most 68 and never under 36 each.
  static const _boxWidth = 68.0;
  static const _boxGap = 8.0;
  static const _boxHeight = 55.4;
  static const _digitSize = 26.0;

  /// The code boxes: [_codeLength] of them, one row.
  Widget _codeBoxes() {
    final length = _codeLength;
    // The page keeps 20 from each edge, so the row is that much narrower
    // than the screen.
    final room = MediaQuery.sizeOf(context).width - 2 * 20;
    final width = length <= OtpChallenge.defaultCodeLength
        ? _boxWidth
        : ((room - (length - 1) * _boxGap) / length)
              .clamp(36.0, _boxWidth)
              .toDouble();
    // From text 1.6 a digit is held to the width of its box, and the box
    // grows to its height.
    final phone = MediaQuery.textScalerOf(context);
    final large = isLargeText(context);
    final digits = large
        ? phone.clamp(maxScaleFactor: width * 1.4 / _digitSize)
        : phone;
    final height = large
        ? max(_boxHeight, digits.scale(_digitSize) * 1.45 + 4)
        : _boxHeight;
    final boxes = Pinput(
      key: const ValueKey('auth-code'),
      length: length,
      controller: _pin,
      focusNode: _pinFocus,
      autofocus: DriverPhoneVerification.autofocusCode,
      onTap: _refocus,
      // Owner decision 7: one-time-code autofill (iOS, the web's
      // autocomplete="one-time-code", Android autofill services).
      autofillHints: const [AutofillHints.oneTimeCode],
      keyboardType: TextInputType.number,
      forceErrorState: _error != null,
      // Contract v0.18.2 `auth.codeAutoSubmit` (owner 2026-10-30,
      // "Check by itself"): the last digit sends the code at once;
      // Verify stays, and [_verify] sends one call at a time.
      onCompleted: (_) => _verify(),
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      defaultPinTheme: _box(width: width, height: height),
      focusedPinTheme: _box(width: width, height: height, focused: true),
      submittedPinTheme: _box(width: width, height: height),
      errorPinTheme: _box(width: width, height: height, error: true),
    );
    if (!large) return boxes;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: digits),
      child: boxes,
    );
  }

  void _refocus() {
    if (!DriverPhoneVerification.refocusOnTap || !_pinFocus.hasFocus) return;
    // Both changes are applied at once, not in the next microtask, so the
    // browser sees its text field blurred and focused again while the tap
    // (pointerup) is still being handled; only then does it open the
    // keyboard.
    _pinFocus.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    _pinFocus.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
  }

  /// Picture 18: each digit in a grey box with round corners; blue edge
  /// while it is the one being typed, red after a wrong code.
  PinTheme _box({
    double width = _boxWidth,
    double height = _boxHeight,
    bool focused = false,
    bool error = false,
  }) {
    return PinTheme(
      width: width,
      height: height,
      textStyle: MoveraPageText.style(
        _digitSize,
        weight: FontWeight.w500,
        color: MoveraTokens.of(context).text,
      ),
      decoration: BoxDecoration(
        color: focused
            ? MoveraTokens.of(context).surfaceRaised
            : AuthPalette.of(context).codeBox,
        borderRadius: BorderRadius.circular(8.5),
        border: Border.all(
          color: error
              ? MoveraTokens.of(context).danger
              : focused
              ? MoveraTokens.of(context).brand
              : Colors.transparent,
          width: 1.8,
        ),
      ),
    );
  }

  Widget _resendRow() {
    final wait = _secondsUntilResend;
    final style = MoveraPageText.style(
      15.64,
      color: MoveraTokens.of(context).textSecond,
    );
    if (_resending) {
      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: MoveraTokens.of(context).brand,
        ),
      );
    }
    if (wait > 0 && _tooManyWrong) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: MoveraTokens.of(context).brand.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: _waitRow(wait, style),
        ),
      );
    }
    if (wait > 0) return _waitRow(wait, style);
    return _resendButton();
  }

  Widget _waitRow(int wait, TextStyle style) {
    final mm = wait ~/ 60;
    final ss = (wait % 60).toString().padLeft(2, '0');
    return Row(
      key: ValueKey(
        _tooManyWrong ? 'auth-resend-wait-highlight' : 'auth-resend-wait',
      ),
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: KeepWordsText.rich(
            TextSpan(
              text: tr.authResendCodeIn,
              children: [
                TextSpan(
                  text: '$mm:$ss',
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            style: style,
          ),
        ),
      ],
    );
  }

  Widget _resendButton() {
    return TextButton(
      key: ValueKey(_tooManyWrong ? 'auth-resend-highlight' : 'auth-resend'),
      onPressed: _resend,
      style: TextButton.styleFrom(
        foregroundColor: _tooManyWrong
            ? MoveraTokens.of(context).onBrand
            : MoveraTokens.of(context).brandText,
        backgroundColor: _tooManyWrong ? MoveraTokens.of(context).brand : null,
        shape: const StadiumBorder(),
        padding: EdgeInsets.symmetric(horizontal: _tooManyWrong ? 18 : 8),
        minimumSize: const Size(0, 36),
      ),
      child: Text(
        tr.authResendCode,
        style: MoveraPageText.style(
          15.64,
          weight: FontWeight.w500,
          color: _tooManyWrong
              ? MoveraTokens.of(context).onBrand
              : MoveraTokens.of(context).brandText,
        ),
      ),
    );
  }
}
