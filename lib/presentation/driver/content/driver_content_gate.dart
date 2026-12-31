import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:movera/widgets/movera_page_style.dart';
import 'package:movera/core/app_update/min_app_version.dart';
import 'package:movera/core/content/driver_app_texts.dart';
import 'package:movera/core/content/driver_content.dart';
import 'package:movera/core/content/driver_content_store.dart';
import 'package:movera/core/l10n/driver_l10n.dart';
import 'package:movera/core/legal/driver_legal.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/core/session/driver_session_controller.dart';
import 'package:movera/presentation/driver/content/new_terms_page.dart';
import 'package:movera/widgets/large_text.dart';
import 'package:url_launcher/url_launcher.dart';

/// Contract v0.10.0 §19 over every screen: the app-versions rule (below min
/// [MinAppVersion.mustUpdate], which Home's sheet says; a closable message
/// below recommended; only a small message during a trip) and the new terms
/// at app start (never during a trip).
class DriverContentGate extends StatefulWidget {
  const DriverContentGate({
    super.key,
    required this.session,
    required this.navigatorKey,
    required this.child,
    this.store,
    this.acceptTerms,
    this.openStore,
    this.legal,
  });

  /// Contract v0.18.5 `legal`: null is [DriverLegal.instance].
  final DriverLegal? legal;

  final DriverSessionController session;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;
  final DriverContentStore? store;

  /// `POST /account/terms/accept`; the live build's by default.
  final Future<bool> Function(int version)? acceptTerms;
  final Future<bool> Function(Uri store)? openStore;

  @override
  State<DriverContentGate> createState() => _DriverContentGateState();
}

class _DriverContentGateState extends State<DriverContentGate> {
  DriverContentStore get _store => widget.store ?? DriverContentStore.instance;
  DriverLegal get _legal => widget.legal ?? DriverLegal.instance;

  bool get _onTrip => widget.session.status == DriverOnlineStatus.onTrip;

  /// v0.18.154 P16c (`contract.json#appUpdate.apps`): a trip is active
  /// (accepted, to pickup, arrived, on trip): the minimum-version block
  /// waits for its end.
  bool get _tripActive => _onTrip || widget.session.activeTripId != null;

  /// The older switch: the content slot `app-versions`.
  bool get _slotBelow => _store.updateView(onTrip: false) == UpdateView.blocked;

  /// v0.18.154 P16c: below a minimum of this platform, by either switch.
  bool get _below => MinAppVersion.required || _slotBelow;

  /// Review S-D1 / S-D3 / O-2, for both switches (owner 2026-12-25): only
  /// when "no trip" is confirmed and no booked ride is held (unknown =
  /// held); else only the small line.
  bool get _mayBlock =>
      !_tripActive &&
      MinAppVersion.tripChecked.value &&
      MinAppVersion.bookedHeld.value == false;

  late final Listenable _version = Listenable.merge([
    _store,
    MinAppVersion.rule,
    MinAppVersion.serverSaid,
    MinAppVersion.tripChecked,
    MinAppVersion.bookedHeld,
  ]);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSession);
    _version.addListener(_onVersion);
    MinAppVersion.sessionTrip(active: _tripActive);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncUpdate());
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    _version.removeListener(_onVersion);
    super.dispose();
  }

  /// v0.18.154 P16c review S-D3: a trip makes "no trip" unknown again; the
  /// block may come only after Home asked the server once more after it
  /// (a queued next trip or a started booked ride then opens instead).
  void _onSession() {
    MinAppVersion.sessionTrip(active: _tripActive);
    _onVersion();
  }

  /// Home listens to the outcome: never told while the tree is built.
  void _onVersion() {
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncUpdate());
    } else {
      _syncUpdate();
    }
  }

  void _syncUpdate() {
    if (!mounted) return;
    final below = _below;
    if (below && MinAppVersion.bookedHeld.value == null) _askBooked();
    final must = below && _mayBlock;
    MinAppVersion.mustUpdate.value = must;
    // The existing set-offline path (LiveDriverServices follows the
    // session): no rider waits on offers this phone may not take. Home did
    // it already where it is open.
    if (must && widget.session.status == DriverOnlineStatus.online) {
      scheduleMicrotask(() {
        if (mounted &&
            MinAppVersion.mustUpdate.value &&
            widget.session.status == DriverOnlineStatus.online) {
          widget.session.setOnline(false);
        }
      });
    }
  }

  /// Review O-2: the held booked rides are read once while below the
  /// minimum and not known.
  bool _bookedAsked = false;

  void _askBooked() {
    if (_bookedAsked) return;
    final reservations = LiveDriverServices.instance?.reservations;
    if (reservations == null) return;
    _bookedAsked = true;
    unawaited(
      reservations.load().then<void>(
        (_) {},
        onError: (Object _) {
          _bookedAsked = false;
        },
      ),
    );
  }

  Future<bool> _accept(int version) {
    final accept =
        widget.acceptTerms ??
        LiveDriverServices.instance?.content.acceptTerms ??
        (int v) async {
          await _store.accepted(v);
          return true;
        };
    return accept(version);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _store,
        widget.session,
        _legal,
        MinAppVersion.rule,
        MinAppVersion.serverSaid,
        MinAppVersion.tripChecked,
        MinAppVersion.bookedHeld,
      ]),
      builder: (context, _) {
        final view = _store.updateView(onTrip: _onTrip);
        final terms = _store.termsDue;
        // The minimum itself is a reminder in Home's sheet (owner
        // 2026-12-25, home_update_reminder.dart); here only the small line
        // while it waits.
        final smallLine = _below && !_mayBlock;
        Widget? cover;
        if (!_onTrip && terms != null && _store.termsScreenWanted) {
          cover = TermsAcceptScreen(
            item: _store.legal!,
            version: terms,
            accept: _accept,
          );
        } else if (!_onTrip && _legal.screenWanted) {
          // Contract v0.18.5 `legal.apps`: a new version of the country's
          // terms at the next app start, never during a trip.
          cover = LegalAcceptScreen(legal: _legal);
        }
        return Stack(
          children: [
            widget.child,
            if (view == UpdateView.recommendedMessage && cover == null)
              _Banner(
                key: const ValueKey<String>('content-update-recommended'),
                text: tr.contentUpdateRecommended,
                onClose: _store.closeRecommended,
                onTap: () => unawaited(_launchStore(widget.openStore)),
              ),
            if (view == UpdateView.tripMessage || smallLine)
              _Banner(
                key: const ValueKey<String>('content-update-trip'),
                text: tr.contentUpdateAfterTrip,
                small: true,
              ),
            if (cover != null) cover,
          ],
        );
      },
    );
  }
}

/// The store for this phone.
Uri driverStoreUri([TargetPlatform? platform]) => Uri.parse(
  (platform ?? defaultTargetPlatform) == TargetPlatform.iOS
      ? DriverAppVersion.appStore
      : DriverAppVersion.playStore,
);

Future<bool> _launchStore(Future<bool> Function(Uri)? open) async {
  try {
    return await (open ??
        (uri) => launchUrl(uri, mode: LaunchMode.externalApplication))(
      driverStoreUri(),
    );
  } catch (_) {
    return false;
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    super.key,
    required this.text,
    this.onClose,
    this.onTap,
    this.small = false,
  });

  final String text;
  final VoidCallback? onClose;
  final VoidCallback? onTap;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 16,
      right: 16,
      // Above Home's radar button and bottom bar.
      bottom: small ? null : 128,
      top: small ? MediaQuery.paddingOf(context).top + 72 : null,
      child: SafeArea(
        top: false,
        child: Center(
          child: Material(
            color: const Color(0xFF111614),
            borderRadius: BorderRadius.circular(small ? 20 : 14),
            elevation: 6,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(small ? 20 : 14),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  small ? 14 : 16,
                  small ? 7 : 10,
                  onClose == null ? (small ? 14 : 16) : 4,
                  small ? 7 : 10,
                ),
                child: Row(
                  mainAxisSize: small ? MainAxisSize.min : MainAxisSize.max,
                  children: [
                    Icon(
                      Icons.system_update_rounded,
                      color: Colors.white,
                      size: small ? 16 : 20,
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      fit: small ? FlexFit.loose : FlexFit.tight,
                      child: Text(
                        text,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: small ? 12.5 : 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (onClose != null)
                      // Above the Navigator: no Overlay for a tooltip.
                      Semantics(
                        button: true,
                        label: tr.close,
                        child: InkResponse(
                          key: const ValueKey<String>('content-update-close'),
                          onTap: onClose,
                          radius: 22,
                          child: const Padding(
                            padding: EdgeInsets.all(12),
                            child: Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Below the minimum version: the full page until 2026-12-25, now a reminder
/// in Home's sheet (home_update_reminder.dart). Kept, not opened.
class UpdateRequiredScreen extends StatefulWidget {
  const UpdateRequiredScreen({super.key, required this.onSos, this.openStore});

  final VoidCallback onSos;
  final Future<bool> Function(Uri)? openStore;

  @override
  State<UpdateRequiredScreen> createState() => _UpdateRequiredScreenState();
}

class _UpdateRequiredScreenState extends State<UpdateRequiredScreen> {
  bool _failed = false;

  Future<void> _open() async {
    final opened = await _launchStore(widget.openStore);
    if (mounted) setState(() => _failed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return _FullScreen(
      key: const ValueKey<String>('content-update-required'),
      icon: Icons.system_update_rounded,
      title: tr.contentUpdateTitle,
      body: Text(
        tr.contentUpdateBody,
        textAlign: TextAlign.center,
        style: _bodyStyle(context),
      ),
      actions: [
        if (_failed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              tr.contentUpdateStoreFailed,
              textAlign: TextAlign.center,
              style: TextStyle(color: MoveraTokens.of(context).contentRed),
            ),
          ),
        FilledButton(
          key: const ValueKey<String>('content-update-store'),
          onPressed: _open,
          style: _primary(context),
          child: Text(tr.contentUpdateStore, style: _label),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const ValueKey<String>('content-update-sos'),
          onPressed: widget.onSos,
          style: OutlinedButton.styleFrom(
            // SOS red: fixed, the same in both modes.
            foregroundColor: MoveraSafetyColors.sos,
            minimumSize: const Size.fromHeight(50),
            side: BorderSide(color: MoveraSafetyColors.sos),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          icon: const Icon(Icons.sos_rounded),
          label: Text(tr.safetySos),
        ),
      ],
    );
  }
}

/// The new terms (legal with reaccept) at app start.
class TermsAcceptScreen extends StatefulWidget {
  const TermsAcceptScreen({
    super.key,
    required this.item,
    required this.version,
    required this.accept,
  });

  final DriverContentItem item;
  final int version;
  final Future<bool> Function(int version) accept;

  @override
  State<TermsAcceptScreen> createState() => _TermsAcceptScreenState();
}

class _TermsAcceptScreenState extends State<TermsAcceptScreen> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _accept() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await widget.accept(widget.version);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return NewTermsPage(
      key: const ValueKey<String>('content-terms'),
      title: item.title.isEmpty ? tr.contentTermsTitle : item.title,
      text: [
        Text(
          item.textIn(DriverAppTexts.language),
          style: NewTermsPage.body(context),
        ),
      ],
      acceptKey: const ValueKey<String>('content-terms-accept'),
      failed: _failed,
      onAccept: _busy ? null : _accept,
    );
  }
}

/// Contract v0.18.5 `legal` (owner G1-B2): the new terms of use and
/// privacy policy of the driver's country, with "I accept"
/// (`POST /account/legal/accept`).
class LegalAcceptScreen extends StatefulWidget {
  const LegalAcceptScreen({super.key, required this.legal});

  final DriverLegal legal;

  @override
  State<LegalAcceptScreen> createState() => _LegalAcceptScreenState();
}

class _LegalAcceptScreenState extends State<LegalAcceptScreen> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _accept() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final ok = await widget.legal.accept();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _failed = !ok;
    });
  }

  @override
  Widget build(BuildContext context) {
    final texts = widget.legal.current;
    final language = DriverAppTexts.language;
    final docs = [
      if (texts != null) ...[texts.terms, texts.privacy],
    ];
    return NewTermsPage(
      key: const ValueKey<String>('legal-accept'),
      title: tr.contentTermsTitle,
      text: [
        for (final (i, doc) in docs.indexed) ...[
          if (i > 0) const SizedBox(height: 14.9),
          Semantics(
            header: true,
            child: KeepWordsText(
              doc.titleIn(language),
              style: NewTermsPage.part(context),
            ),
          ),
          const SizedBox(height: 4.4),
          for (final (k, paragraph) in doc.paragraphsIn(language).indexed)
            Padding(
              padding: EdgeInsets.only(top: k == 0 ? 0 : 10),
              child: Text(paragraph, style: NewTermsPage.body(context)),
            ),
        ],
      ],
      acceptKey: const ValueKey<String>('legal-accept-button'),
      failed: _failed,
      onAccept: _busy ? null : _accept,
    );
  }
}

const _label = TextStyle(fontSize: 16, fontWeight: FontWeight.w700);

TextStyle _bodyStyle(BuildContext context) => TextStyle(
  color: MoveraTokens.of(context).contentMuted,
  fontSize: 15,
  height: 1.45,
);

ButtonStyle _primary(BuildContext context) => FilledButton.styleFrom(
  backgroundColor: MoveraTokens.of(context).contentInk,
  foregroundColor: MoveraTokens.of(context).contentOnInk,
  minimumSize: const Size.fromHeight(52),
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
);

class _FullScreen extends StatelessWidget {
  const _FullScreen({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.actions,
  });

  final IconData icon;
  final String title;
  final Widget body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Material(
        color: MoveraTokens.of(context).contentGround,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Icon(
                  icon,
                  size: 56,
                  color: MoveraTokens.of(context).contentInk,
                ),
                const SizedBox(height: 18),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: MoveraTokens.of(context).contentInk,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                body,
                const Spacer(),
                const SizedBox(height: 16),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
