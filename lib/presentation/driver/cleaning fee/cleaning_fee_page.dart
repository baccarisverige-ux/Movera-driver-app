/// The driver's cleaning fee page (owner decisions 185 to 188, row J23b;
/// look approved in decision 187: plan/pictures/cleaning-fee-2-2026-12-23.png,
/// left side). "Dirty car?", photos of the car, the cleaning cost up to the
/// zone's highest amount, the ride, Send; afterwards where the claim stands.
///
/// Contract.json#cleaningClaims (v0.18.259, copied as 0.18.262): it opens
/// from Trip details ("Report a dirty car") only when the server says the
/// zone has it; the photos, the words and the amount go in one request.
library;

import 'package:flutter/material.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/cleaning_fee/cleaning_claim.dart';
import 'package:movera/core/contracts/driver_onboarding_rules.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/money/money.dart';
import 'package:movera/core/onboarding/document_upload.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/documents/document_file_picker.dart';
import 'package:movera/widgets/movera_auth_colours.dart';
import 'package:movera/widgets/movera_page_style.dart';

/// The picture's colours are the tokens fee* (dark mode G7; light = the
/// picture). Dark mode S9: the error red reads the auth palette of the
/// mode (light B3261E as before, dark DC665D), not the static AuthColors.
Color _errorRed(BuildContext context) => AuthPalette.of(context).error;

TextStyle _t(
  BuildContext context,
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
  double? height,
  double? spacing,
}) => AuthText.of(context).urbanist(
  size: size,
  weight: weight,
  color: color ?? MoveraTokens.of(context).feeInk,
  height: height,
  letterSpacing: spacing,
);

/// The most photos one claim takes (CleaningClaimUpload.photos, 1 to 4).
const int cleaningFeeMaxPhotos = 4;

/// The longest words (CleaningClaimUpload.words, 1 to 500).
const int cleaningFeeMaxWords = 500;

class CleaningFeePage extends StatefulWidget {
  const CleaningFeePage({
    super.key,
    required this.tripId,
    required this.rideEndedAt,
    required this.service,
    this.riderFirstName,
    this.picker = const DeviceDocumentFilePicker(),
    this.now = DateTime.now,
  });

  final String tripId;
  final DateTime rideEndedAt;

  /// The rider's first name as Trip details has it; null for a guest.
  final String? riderFirstName;
  final CleaningClaimService service;
  final DocumentFilePicker picker;
  final DateTime Function() now;

  @override
  State<CleaningFeePage> createState() => _CleaningFeePageState();
}

/// One photo on the page; it goes with the claim when Send is tapped.
class _Photo {
  _Photo(this.picked);

  final PickedDocumentFile picked;
}

class _CleaningFeePageState extends State<CleaningFeePage> {
  CleaningClaimStart? _start;
  bool _loadFailed = false;
  CleaningClaim? _claim;

  final List<_Photo> _photos = [];
  int _amountMinor = 0;
  bool _sending = false;
  String? _error;
  bool _cameraBlocked = false;
  final TextEditingController _words = TextEditingController();

  /// The same key for every try of one claim; a change makes a new one.
  String? _sendKey;

  @override
  void initState() {
    super.initState();
    _words.addListener(() {
      if (!mounted) return;
      setState(_changed);
    });
    _load();
  }

  @override
  void dispose() {
    _words.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadFailed = false);
    try {
      final start = await widget.service.start(widget.tripId);
      if (!mounted) return;
      setState(() {
        _start = start;
        _claim = start.claim;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  /// The server no longer takes a claim for this ride (or the time is up).
  bool get _tooLate {
    final start = _start;
    if (start == null) return false;
    final until = start.askUntil;
    return !start.canAsk || (until != null && !widget.now().isBefore(until));
  }

  bool get _canSend =>
      !_sending &&
      _amountMinor > 0 &&
      _photos.isNotEmpty &&
      _words.text.trim().isNotEmpty;

  void _changed() {
    _sendKey = null;
    _error = null;
  }

  void _setAmount(double value) {
    final start = _start!;
    final step = start.stepMinor;
    final max = start.maxAmount.minorUnits;
    final snapped = ((value / step).round() * step).clamp(0, max);
    if (snapped == _amountMinor) return;
    setState(() {
      _amountMinor = snapped;
      _changed();
    });
  }

  Future<void> _addPhoto() async {
    final how = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: MoveraTokens.of(context).feePage,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      // Large text makes the two rows taller than the sheet: it scrolls.
      builder: (sheet) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (id, icon, label) in [
                ('camera', Icons.photo_camera_outlined, tr.guidePickTakePhoto),
                ('gallery', Icons.photo_library_outlined, tr.guidePickLibrary),
              ])
                ListTile(
                  key: ValueKey('cleaning-pick-$id'),
                  leading: Icon(icon, color: MoveraTokens.of(context).feeInk),
                  title: Text(
                    label,
                    style: _t(context, 16, weight: FontWeight.w500),
                  ),
                  onTap: () => Navigator.of(sheet).pop(id),
                ),
            ],
          ),
        ),
      ),
    );
    if (how == null || !mounted) return;
    PickedDocumentFile? picked;
    try {
      picked = how == 'camera'
          ? await widget.picker.takePhoto()
          : await widget.picker.choosePhoto();
    } catch (error) {
      if (mounted && isCameraBlocked(error)) {
        setState(() => _cameraBlocked = true);
      }
      return;
    }
    if (picked == null || !mounted) return;
    if (picked.bytes.length > DriverOnboardingRules.uploadMaxBytes) {
      setState(() => _error = tr.docFileTooLarge);
      return;
    }
    if (_photos.length >= cleaningFeeMaxPhotos) return;
    setState(() {
      _cameraBlocked = false;
      _photos.add(_Photo(picked!));
      _changed();
    });
  }

  void _remove(_Photo photo) => setState(() {
    _photos.remove(photo);
    _changed();
  });

  Future<void> _send() async {
    final start = _start!;
    final key = _sendKey ??= ApiClient.randomKey();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final claim = await widget.service.send(
        tripId: widget.tripId,
        amount: Money(
          minorUnits: _amountMinor,
          currency: start.maxAmount.currency,
        ),
        words: _words.text.trim(),
        photos: [
          for (final p in _photos)
            (
              bytes: p.picked.bytes,
              fileName: p.picked.fileName,
              mediaType: p.picked.mediaType,
            ),
        ],
        idempotencyKey: key,
      );
      if (!mounted) return;
      setState(() {
        _claim = claim;
        _sending = false;
      });
    } on CleaningClaimRefused catch (refused) {
      if (!mounted) return;
      // Too late, or a claim already there: the server's view again (the
      // page then says it is too late, or shows the claim).
      setState(() => _sending = false);
      if (refused.tooLate || refused.exists) {
        await _load();
      } else {
        setState(() => _error = tr.cleaningFeeSendFailed);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr.cleaningFeeSendFailed;
      });
    }
  }

  String get _rideLine {
    final at = widget.rideEndedAt.toLocal();
    final now = widget.now().toLocal();
    final time = DriverDates.time(at);
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(at.year, at.month, at.day)).inDays;
    final when = switch (days) {
      0 => tr.whenToday(time),
      1 => '${tr.yesterday} $time',
      _ => '${DriverDates.dayMonth(at)} $time',
    };
    final name = widget.riderFirstName?.trim() ?? '';
    return name.isEmpty ? when : tr.cleaningFeeRide(when, name);
  }

  @override
  Widget build(BuildContext context) {
    final start = _start;
    final Widget body;
    if (start == null) {
      body = _loadFailed ? _LoadFailed(onRetry: _load) : const _Loading();
    } else if (_claim case final claim?) {
      body = _SentView(claim: claim, rideLine: _rideLine);
    } else {
      body = _form(start);
    }
    return Scaffold(
      backgroundColor: MoveraTokens.of(context).feePage,
      body: SafeArea(child: body),
    );
  }

  Widget _form(CleaningClaimStart start) {
    final late = _tooLate;
    final currency = start.maxAmount.currency;
    final scale = _t(
      context,
      13,
      weight: FontWeight.w500,
      color: MoveraTokens.of(context).feeScale,
    );
    // Send sits at the foot of a tall screen, as in the picture; on a small
    // screen or with large text the whole page scrolls. No intrinsic sizes
    // (the photo grid measures its width).
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Back(),
                    const SizedBox(height: 22),
                    Text(
                      tr.cleaningFeeTitle,
                      style: _t(
                        context,
                        30,
                        weight: FontWeight.w700,
                        spacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr.cleaningFeeIntro,
                      style: _t(
                        context,
                        16,
                        color: MoveraTokens.of(context).feeMuted,
                        height: 23 / 16,
                      ),
                    ),
                    const SizedBox(height: 26),
                    if (late)
                      Text(
                        switch (start.askUntil) {
                          final until? => tr.cleaningFeeTooLate(
                            DriverDates.time(until),
                          ),
                          null => tr.cleaningFeeLoadFailed,
                        },
                        key: const ValueKey('cleaning-too-late'),
                        style: _t(context, 16, weight: FontWeight.w500),
                      )
                    else ...[
                      _PhotoGrid(
                        photos: _photos,
                        canAdd: _photos.length < cleaningFeeMaxPhotos,
                        onAdd: _sending ? null : _addPhoto,
                        onRemove: _sending ? null : _remove,
                      ),
                      if (_cameraBlocked) ...[
                        const SizedBox(height: 10),
                        Text(
                          tr.guideCameraBlockedTitle,
                          style: _t(
                            context,
                            14,
                            weight: FontWeight.w500,
                            color: _errorRed(context),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      // CleaningClaimUpload.words (1 to 500): required.
                      TextField(
                        key: const ValueKey('cleaning-words'),
                        controller: _words,
                        enabled: !_sending,
                        minLines: 1,
                        maxLines: 4,
                        maxLength: cleaningFeeMaxWords,
                        textCapitalization: TextCapitalization.sentences,
                        style: _t(context, 16),
                        decoration: InputDecoration(
                          labelText: tr.cleaningFeeWordsLabel,
                          labelStyle: _t(
                            context,
                            15,
                            color: MoveraTokens.of(context).feeMuted,
                          ),
                          counterText: '',
                          filled: true,
                          fillColor: MoveraTokens.of(context).feeTile,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        tr.cleaningFeeCost,
                        style: _t(
                          context,
                          15,
                          weight: FontWeight.w500,
                          color: MoveraTokens.of(context).feeMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      _Amount(
                        Money(minorUnits: _amountMinor, currency: currency),
                      ),
                      const SizedBox(height: 18),
                      _AmountSlider(
                        value: _amountMinor,
                        max: start.maxAmount.minorUnits,
                        step: start.stepMinor,
                        currency: currency,
                        onChanged: _sending ? null : _setAmount,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text('0', style: scale),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              start.maxAmount.formatted,
                              textAlign: TextAlign.end,
                              style: scale,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 24),
                    Text(
                      _rideLine,
                      textAlign: TextAlign.center,
                      style: _t(
                        context,
                        14,
                        weight: FontWeight.w500,
                        color: MoveraTokens.of(context).feeFaint,
                      ),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 10),
                      Text(
                        error,
                        key: const ValueKey('cleaning-error'),
                        textAlign: TextAlign.center,
                        style: _t(
                          context,
                          14,
                          weight: FontWeight.w600,
                          color: _errorRed(context),
                        ),
                      ),
                    ],
                    if (!late) ...[
                      const SizedBox(height: 16),
                      _SendButton(
                        sending: _sending,
                        onPressed: _canSend ? _send : null,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Back extends StatelessWidget {
  const _Back();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: MoveraTokens.of(context).feeTile,
        shape: const CircleBorder(),
        child: InkWell(
          key: const ValueKey('cleaning-back'),
          customBorder: const CircleBorder(),
          onTap: () => Navigator.of(context).maybePop(),
          child: Semantics(
            button: true,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                Icons.arrow_back,
                size: 22,
                color: MoveraTokens.of(context).feeInk,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// "600,00 kr": the number big, the currency smaller, as in the picture.
class _Amount extends StatelessWidget {
  const _Amount(this.money);

  final Money money;

  @override
  Widget build(BuildContext context) {
    final text = money.formatted;
    final cut = text.lastIndexOf(' ');
    final number = cut < 0 ? text : text.substring(0, cut);
    final unit = cut < 0 ? '' : text.substring(cut);
    return Align(
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text.rich(
          key: const ValueKey('cleaning-amount-value'),
          TextSpan(
            children: [
              TextSpan(
                text: number,
                style: _t(
                  context,
                  52,
                  weight: FontWeight.w700,
                  height: 60 / 52,
                  spacing: -2,
                ),
              ),
              TextSpan(
                text: unit,
                style: _t(
                  context,
                  24,
                  weight: FontWeight.w600,
                  color: MoveraTokens.of(context).feeMuted,
                ),
              ),
            ],
          ),
          maxLines: 1,
        ),
      ),
    );
  }
}

class _AmountSlider extends StatelessWidget {
  const _AmountSlider({
    required this.value,
    required this.max,
    required this.step,
    required this.currency,
    required this.onChanged,
  });

  final int value;
  final int max;
  final int step;
  final String currency;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final divisions = step > 0 && max > 0 ? (max / step).round() : null;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 6,
        activeTrackColor: MoveraTokens.of(context).feeInk,
        inactiveTrackColor: MoveraTokens.of(context).feeTrack,
        disabledActiveTrackColor: MoveraTokens.of(context).feeInk,
        disabledInactiveTrackColor: MoveraTokens.of(context).feeTrack,
        thumbColor: Colors.white,
        disabledThumbColor: Colors.white,
        overlayColor: MoveraTokens.of(context).feeInk.withValues(alpha: 0.06),
        thumbShape: const _Thumb(),
        trackShape: const RoundedRectSliderTrackShape(),
        tickMarkShape: SliderTickMarkShape.noTickMark,
        showValueIndicator: ShowValueIndicator.never,
      ),
      child: Slider(
        key: const ValueKey('cleaning-amount'),
        // The track runs the full width, as in the picture.
        padding: EdgeInsets.zero,
        value: value.clamp(0, max).toDouble(),
        max: max <= 0 ? 1 : max.toDouble(),
        divisions: divisions,
        semanticFormatterCallback: (v) =>
            Money(minorUnits: v.round(), currency: currency).formatted,
        onChanged: onChanged,
      ),
    );
  }
}

/// The white 28 pt thumb with its soft shadow.
class _Thumb extends SliderComponentShape {
  const _Thumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.square(28);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(
      center.translate(0, 2),
      14,
      Paint()
        ..color = const Color(0x33000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(center, 14, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      14,
      Paint()
        ..color = const Color(0x22000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
  }
}

/// The photos as in the picture: the first one big on the left, the next
/// two small on the right, any more in a row of small ones under them; the
/// "Add photo" tile takes the next free place.
class _PhotoGrid extends StatelessWidget {
  const _PhotoGrid({
    required this.photos,
    required this.canAdd,
    required this.onAdd,
    required this.onRemove,
  });

  final List<_Photo> photos;
  final bool canAdd;
  final VoidCallback? onAdd;
  final ValueChanged<_Photo>? onRemove;

  static const double _gap = 10;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth;
      // 236 + 10 + 116 in the picture's 362 pt.
      final small = (width - _gap) * 116 / 352;
      final big = width - _gap - small;
      final smallHeight = small * 107 / 116;
      final bigHeight = smallHeight * 2 + _gap;
      final tiles = <Widget>[
        for (final photo in photos)
          _PhotoTile(
            key: ObjectKey(photo),
            photo: photo,
            onRemove: onRemove == null ? null : () => onRemove!(photo),
          ),
        if (canAdd) _AddTile(onTap: onAdd),
      ];
      if (tiles.length == 1) {
        return SizedBox(height: bigHeight, child: tiles.single);
      }
      final right = tiles.skip(1).take(2).toList();
      final rest = tiles.skip(3).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: bigHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: big, height: bigHeight, child: tiles.first),
                const SizedBox(width: _gap),
                SizedBox(
                  width: small,
                  child: Column(
                    children: [
                      for (final (i, tile) in right.indexed) ...[
                        if (i > 0) const SizedBox(height: _gap),
                        SizedBox(height: smallHeight, child: tile),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: _gap),
            Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final tile in rest)
                  SizedBox(width: small, height: smallHeight, child: tile),
              ],
            ),
          ],
        ],
      );
    },
  );
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: MoveraTokens.of(context).feeTile,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: const ValueKey('cleaning-add-photo'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.add,
                  size: 26,
                  color: MoveraTokens.of(context).feeInk,
                ),
                const SizedBox(height: 5),
                Text(
                  tr.cleaningFeeAddPhoto,
                  style: _t(
                    context,
                    13,
                    weight: FontWeight.w500,
                    color: MoveraTokens.of(context).feeAddPhoto,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({super.key, required this.photo, required this.onRemove});

  final _Photo photo;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(22),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Image.memory(
          photo.picked.bytes,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              ColoredBox(color: MoveraTokens.of(context).feeTile),
        ),
        if (onRemove != null)
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              key: const ValueKey('cleaning-photo-remove'),
              tooltip: tr.cleaningFeeRemovePhoto,
              onPressed: onRemove,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0x99000000),
                minimumSize: const Size.square(32),
                fixedSize: const Size.square(32),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.close, size: 18, color: Colors.white),
            ),
          ),
      ],
    ),
  );
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.sending, required this.onPressed});

  final bool sending;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    key: const ValueKey('cleaning-send'),
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: MoveraTokens.of(context).feeInk,
      foregroundColor: MoveraTokens.of(context).feeOnInk,
      disabledBackgroundColor: MoveraTokens.of(context).feeOff,
      disabledForegroundColor: MoveraTokens.of(context).feeOffText,
      minimumSize: const Size.fromHeight(58),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      textStyle: _t(context, 17.5, weight: FontWeight.w600),
    ),
    child: sending
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: MoveraTokens.of(context).feeOnInk,
            ),
          )
        : Text(tr.cleaningFeeSend, textAlign: TextAlign.center),
  );
}

/// A sent claim: the amount, the ride, and the steps in the look of the
/// customer's page (decision 187, right side).
class _SentView extends StatelessWidget {
  const _SentView({required this.claim, required this.rideLine});

  final CleaningClaim claim;
  final String rideLine;

  @override
  Widget build(BuildContext context) {
    final state = claim.state;
    final supportDone = state.supportApproved;
    final steps = <_Step>[
      const _Step('photos', done: true),
      if (state == CleaningClaimState.refused)
        const _Step('refused', done: false, refused: true)
      else ...[
        _Step('support', done: supportDone),
        _Step('paid', done: state == CleaningClaimState.paid),
      ],
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Back(),
          const SizedBox(height: 22),
          Text(
            tr.cleaningFeeSentTitle,
            style: _t(
              context,
              15,
              weight: FontWeight.w500,
              color: MoveraTokens.of(context).feeMuted,
            ),
          ),
          const SizedBox(height: 8),
          _Amount(claim.amount),
          const SizedBox(height: 8),
          Text(
            rideLine,
            style: _t(
              context,
              16,
              color: MoveraTokens.of(context).feeMuted,
              height: 23 / 16,
            ),
          ),
          const SizedBox(height: 20),
          for (final (i, step) in steps.indexed)
            _StepRow(step: step, last: i == steps.length - 1),
        ],
      ),
    );
  }
}

class _Step {
  const _Step(this.id, {required this.done, this.refused = false});

  final String id;
  final bool done;
  final bool refused;

  String get label => switch (id) {
    'photos' => tr.cleaningFeeStepPhotos,
    'support' => tr.cleaningFeeStepSupport,
    'paid' => tr.cleaningFeeStepPaid,
    _ => tr.cleaningFeeRefused,
  };
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.last});

  final _Step step;
  final bool last;

  Widget _mark(BuildContext context) {
    final String kind;
    final BoxDecoration look;
    Widget? icon;
    if (step.done) {
      kind = 'done';
      look = BoxDecoration(
        color: MoveraTokens.of(context).feeDone,
        shape: BoxShape.circle,
      );
      icon = const Icon(Icons.check, size: 14, color: Colors.white);
    } else if (step.refused) {
      kind = 'refused';
      look = BoxDecoration(color: _errorRed(context), shape: BoxShape.circle);
      icon = const Icon(Icons.close, size: 14, color: Colors.white);
    } else {
      kind = 'open';
      look = BoxDecoration(
        color: MoveraTokens.of(context).feePage,
        shape: BoxShape.circle,
        border: Border.all(color: MoveraTokens.of(context).feeInk, width: 2),
      );
    }
    return Container(
      key: ValueKey('cleaning-step-$kind-${step.id}'),
      width: 22,
      height: 22,
      decoration: look,
      child: icon,
    );
  }

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 22,
          child: Column(
            children: [
              const SizedBox(height: 8),
              _mark(context),
              if (!last)
                Expanded(
                  child: Center(
                    child: SizedBox(
                      width: 2,
                      child: ColoredBox(
                        color: MoveraTokens.of(context).feeStepLine,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              step.label,
              style: _t(context, 15.5, weight: FontWeight.w500),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _Back()),
      Expanded(
        child: Center(
          child: CircularProgressIndicator(
            color: MoveraTokens.of(context).feeInk,
          ),
        ),
      ),
    ],
  );
}

class _LoadFailed extends StatelessWidget {
  const _LoadFailed({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    children: [
      const _Back(),
      const SizedBox(height: 40),
      Text(
        tr.cleaningFeeLoadFailed,
        textAlign: TextAlign.center,
        style: _t(context, 16, weight: FontWeight.w500),
      ),
      const SizedBox(height: 16),
      Center(
        child: OutlinedButton(
          key: const ValueKey('cleaning-load-retry'),
          onPressed: onRetry,
          child: Text(tr.guideTryAgain),
        ),
      ),
    ],
  );
}
