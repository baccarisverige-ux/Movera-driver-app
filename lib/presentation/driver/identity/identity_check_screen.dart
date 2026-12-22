import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:movera/core/api/api_client.dart';
import 'package:movera/core/api/api_error.dart';
import 'package:movera/core/device/screen_awake.dart';
import 'package:movera/core/identity/app_proof.dart';
import 'package:movera/core/identity/device_face_camera.dart';
import 'package:movera/core/identity/face_camera.dart';
import 'package:movera/core/identity/head_turns.dart';
import 'package:movera/core/identity/identity_check_api.dart';
import 'package:movera/core/live/live_driver_services.dart';
import 'package:movera/presentation/driver/deferred_screens.dart';
import 'package:movera/presentation/driver/documents/info_session_screen.dart';
import 'package:movera/presentation/driver/identity/identity_pictures.dart';
import 'package:movera/presentation/driver/identity/identity_ring.dart';
import 'package:movera/presentation/driver/identity/identity_story.dart';
import 'package:movera/presentation/driver/identity/identity_style.dart';
import 'package:movera/presentation/driver/identity/identity_texts.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';

/// Why the scan cannot go on; the names are keys of [identityTextTable].
enum _Trouble {
  camera,
  noCamera,
  network,
  time,
  stopped,
  retry,
  tooMany,
  problem,
}

enum _Page { story, scan, ready, support, trouble, off }

/// Job 33 (approved 2026-12-22), the virtual session: the story, the scan
/// with the ring, and the end. It opens only when the server's reminder says
/// the scan is needed; else the driver sees today's page.
///
/// The pictures of the scan live in this State's memory until the server has
/// answered. They are never written to a file or a log.
/// Called with the deferred part, before the first screen shows.
Future<void> loadIdentityFonts() => IdentityFonts.load();

class IdentityCheckScreen extends StatefulWidget {
  const IdentityCheckScreen({
    super.key,
    this.api,
    this.camera = IdentityCheckScreen._phoneCamera,
    this.openSettings = Geolocator.openAppSettings,
    this.support = supportScreen,
  });

  final ApiClient? api;
  final FaceCamera Function() camera;

  final Future<bool> Function() openSettings;
  final Widget Function() support;

  /// The web page has no face part: the scan says so and shows support.
  static FaceCamera _phoneCamera() => kIsWeb
      ? const NoFaceCamera()
      : switch (defaultTargetPlatform) {
          TargetPlatform.android || TargetPlatform.iOS => DeviceFaceCamera(),
          _ => const NoFaceCamera(),
        };

  @override
  State<IdentityCheckScreen> createState() => _IdentityCheckScreenState();
}

class _IdentityCheckScreenState extends State<IdentityCheckScreen>
    with WidgetsBindingObserver {
  _Page _page = _Page.story;
  _Trouble _trouble = _Trouble.problem;
  Map<int, String> _photos = const {};

  /// The scan now going; an answer to an older one is dropped.
  int _run = 0;
  FaceCamera? _camera;
  StreamSubscription<FaceReading>? _readings;
  Timer? _time;
  IdentitySession? _session;
  HeadTurns? _turns;
  List<IdentityFrame> _frames = [];
  bool _taking = false;
  String _key = '';

  /// All turns are made; the pictures wait for Next.
  bool _green = false;

  /// Next was tapped: the pictures are on their way.
  bool _sent = false;

  /// The proof that the app is real, asked for when the ring is green. Kept
  /// with the pictures: "Try again" after no answer sends the same text.
  Future<ScanProof?>? _made;
  Future<ScanProof?>? _proof;

  /// Five seconds before the scan's time is over: no more waiting for it.
  Completer<void> _late = Completer();
  Timer? _lateTime;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(
      identityPhotos().then((photos) {
        if (mounted && photos.isNotEmpty) setState(() => _photos = photos);
      }),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _run++;
    _stopScan();
    _forget();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `inactive` is also the question for the camera: the scan goes on.
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused) {
      return;
    }
    if (_page == _Page.scan && !_sent) _fail(_Trouble.stopped);
  }

  ApiClient? get _api => widget.api ?? LiveDriverServices.instance?.api;

  void _stopScan() {
    _time?.cancel();
    _time = null;
    _stopCamera();
    ScreenAwake.instance.release(this);
  }

  void _stopCamera() {
    unawaited(_readings?.cancel());
    _readings = null;
    unawaited(_camera?.close());
    _camera = null;
  }

  void _forget() {
    for (final frame in _frames) {
      // Also the copy "All done" drew.
      unawaited(MemoryImage(frame.jpeg).evict());
    }
    _frames = [];
    _made = _proof = null;
    _lateTime?.cancel();
    _session = null;
    _turns = null;
    _green = false;
    _sent = false;
    _taking = false;
  }

  /// Ends the scan and shows [page].
  void _end(_Page page) {
    _run++;
    _stopScan();
    _forget();
    if (mounted) setState(() => _page = page);
  }

  void _fail(_Trouble trouble) {
    _trouble = trouble;
    _end(_Page.trouble);
  }

  /// The camera first (its question must not eat the 60 seconds), then the
  /// server's turns.
  Future<void> _start() async {
    if (_page == _Page.scan) return;
    _stopScan();
    _forget();
    final run = ++_run;
    final camera = _camera = widget.camera();
    setState(() => _page = _Page.scan);
    ScreenAwake.instance.hold(this, keep: true);
    try {
      await camera.open();
    } catch (error) {
      if (run != _run) return;
      final refused =
          error is FaceCameraException &&
          error.problem == FaceCameraProblem.refused;
      _fail(refused ? _Trouble.camera : _Trouble.noCamera);
      return;
    }
    if (run != _run) {
      // He left while the camera was opening.
      unawaited(camera.close());
      return;
    }
    setState(() {}); // the live picture
    final api = _api;
    if (api == null) return _fail(_Trouble.network);
    final IdentitySession session;
    try {
      session = await IdentityCheckApi(api).start();
    } catch (error) {
      if (run == _run) _refused(error);
      return;
    }
    if (run != _run) return;
    _session = session;
    _key = ApiClient.randomKey();
    _time = Timer(IdentityCheckApi.time, () => _fail(_Trouble.time));
    final late = _late = Completer();
    _lateTime = Timer(
      IdentityCheckApi.time - const Duration(seconds: 5),
      late.complete,
    );
    setState(() => _turns = HeadTurns(session.steps));
    _readings = camera.readings.listen(
      _read,
      onError: (Object _) => _fail(_Trouble.noCamera),
    );
  }

  Future<void> _read(FaceReading reading) async {
    final turns = _turns, camera = _camera;
    if (turns == null || camera == null || _taking || _green) return;
    final label = turns.add(reading);
    setState(() {});
    if (label == null) return;
    final run = _run;
    _taking = true;
    try {
      final jpeg = await camera.photo(maxBytes: IdentityCheckApi.maxFrameBytes);
      if (run != _run) return;
      _frames.add((label: label, jpeg: jpeg));
    } catch (_) {
      if (run == _run) _fail(_Trouble.noCamera);
      return;
    }
    _taking = false;
    if (!turns.complete) return;
    // The 60 seconds go on until Next.
    _stopCamera();
    final session = _session;
    if (session != null) {
      // Only a hash goes to Apple or Google.
      _made = AppProof.instance.make(session.id, [
        for (final frame in _frames) frame.jpeg,
      ])..ignore();
    }
    setState(() => _green = true);
  }

  void _next() {
    if (!_green || _sent) return;
    _stopScan();
    setState(() => _sent = true);
    unawaited(_send());
  }

  /// Only after Next: going back before it sends nothing.
  Future<void> _send() async {
    final run = _run, session = _session, api = _api, made = _made;
    if (session == null || api == null || made == null) return;
    try {
      // Null: without it a person at support looks at the scan.
      final proof = await (_proof ??= AppProof.instance.inTime(
        made,
        _late.future,
      ));
      if (run != _run) return;
      final result = await _finish(api, session, proof?.text);
      await AppProof.instance.answered(proof, result);
      if (run != _run) return;
      return switch (result) {
        'ready' => _end(_Page.ready),
        'sent_to_support' => _end(_Page.support),
        'retry' => _fail(_Trouble.retry),
        _ => _fail(_Trouble.problem),
      };
    } catch (error) {
      if (run == _run) _refused(error);
    }
  }

  /// `identity_session_used` = the first upload is still being judged: the
  /// same request again after a moment brings the real answer.
  Future<String> _finish(
    ApiClient api,
    IdentitySession session,
    String? attestation,
  ) async {
    final run = _run;
    for (var again = 0; ; again++) {
      try {
        return await IdentityCheckApi(
          api,
        ).finish(session, _frames, key: _key, attestation: attestation);
      } on ApiError catch (error) {
        if (error.detail != 'identity_session_used' || again >= 5) rethrow;
        await Future<void>.delayed(const Duration(seconds: 2));
        if (run != _run) rethrow;
      }
    }
  }

  void _refused(Object error) {
    if (error is! ApiError) return _fail(_Trouble.problem);
    switch (error.detail) {
      case 'identity_check_off':
        _end(_Page.off);
      case 'identity_waiting_for_review':
        _end(_Page.ready);
      case 'identity_sent_to_support':
        _end(_Page.support);
      case 'identity_already_approved' || 'identity_session_closed':
        _leave();
      case 'identity_session_expired':
        _fail(_Trouble.time);
      case 'identity_too_many_checks':
        _fail(_Trouble.tooMany);
      default:
        if (error.neverReachedServer || error.detail == 'identity_no_answer') {
          _hold(error);
        } else {
          _fail(_Trouble.problem);
        }
    }
  }

  /// No answer: when the pictures were on their way they are kept, and
  /// "Try again" sends the same ones once more.
  void _hold(ApiError error) {
    _trouble = error.neverReachedServer ? _Trouble.network : _Trouble.problem;
    if (!_sent) return _fail(_trouble);
    setState(() => _page = _Page.trouble);
  }

  void _tryAgain() {
    if (!_sent) {
      unawaited(_start());
      return;
    }
    setState(() => _page = _Page.scan);
    unawaited(_send());
  }

  void _leave() {
    _end(_Page.story);
    if (mounted) Navigator.of(context).pop();
  }

  void _openSupport() => unawaited(
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => widget.support())),
  );

  @override
  Widget build(BuildContext context) {
    if (_page == _Page.off) {
      return const InfoSessionScreen(status: 'waiting_for_movera');
    }
    final back = _page == _Page.scan || _page == _Page.trouble;
    return PopScope(
      canPop: !back,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _end(_Page.story);
      },
      child: switch (_page) {
        _Page.scan => _scan(),
        _Page.ready => _finished(4, 'ready'),
        _Page.support => _finished(5, 'sentToSupport'),
        _Page.trouble => _troubled(),
        _ => _story(),
      },
    );
  }

  Widget _story() => SignupScaffold(
    key: const ValueKey('identity-story'),
    onBack: () => Navigator.of(context).maybePop(),
    button: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IdentityButton(it('start'), onPressed: () => unawaited(_start())),
        const SizedBox(height: 4),
        IdentityLink(it('support'), onPressed: _openSupport),
      ],
    ),
    children: [IdentityStory(photos: _photos)],
  );

  Widget _scan() {
    final turns = _turns;
    final green = _green;
    // The arrow waits for the straight look, taken as the first picture.
    final asked = green || _frames.isEmpty ? null : turns?.asked;
    final gap = (MediaQuery.sizeOf(context).height * 0.1).clamp(24.0, 86.0);
    return SignupScaffold(
      key: const ValueKey('identity-scan'),
      onBack: () => _end(_Page.story),
      button: IdentityButton(
        it('next'),
        busy: _sent,
        onPressed: _green ? _next : null,
      ),
      children: [
        Semantics(
          liveRegion: true,
          child: IdentityWords(
            it(green ? 'scanDone' : 'scan'),
            it(green ? 'scanDoneText' : 'story3Text'),
          ),
        ),
        SizedBox(height: gap),
        Center(
          child: IdentityRing(
            done: {...?turns?.steps.take(turns.done)},
            asked: asked,
            part: turns?.part ?? 0,
            camera: _green ? _ownPicture() : _camera?.preview(context),
          ),
        ),
      ],
    );
  }

  /// The camera is off when the ring is green: his own straight look stays,
  /// from memory, mirrored like the live picture.
  Widget? _ownPicture() => _frames.isEmpty
      ? null
      : Transform.flip(
          flipX: true,
          child: Image.memory(
            _frames.first.jpeg,
            key: const ValueKey('identity-own-picture'),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );

  Widget _finished(int picture, String words) => SignupScaffold(
    key: ValueKey('identity-$words'),
    button: IdentityButton(
      it('done'),
      onPressed: () => Navigator.of(context).pop(),
    ),
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: IdentityPicture.heightOf(context),
          child: IdentityPicture(picture, photos: _photos),
        ),
      ),
      const SizedBox(height: 26),
      Semantics(
        liveRegion: true,
        child: IdentityWords(it(words), itText(words)),
      ),
    ],
  );

  Widget _troubled() {
    final settings = _trouble == _Trouble.camera;
    final again = switch (_trouble) {
      _Trouble.noCamera || _Trouble.tooMany => false,
      _ => true,
    };
    return SignupScaffold(
      key: ValueKey('identity-trouble-${_trouble.name}'),
      onBack: () => _end(_Page.story),
      button: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (settings)
            IdentityButton(
              it('settings'),
              onPressed: () => unawaited(widget.openSettings()),
            )
          else if (again)
            IdentityButton(it('tryAgain'), onPressed: _tryAgain)
          else
            IdentityButton(it('support'), onPressed: _openSupport),
          const SizedBox(height: 4),
          if (settings) IdentityLink(it('tryAgain'), onPressed: _tryAgain),
          if (again) IdentityLink(it('support'), onPressed: _openSupport),
        ],
      ),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: SizedBox(
            height: IdentityPicture.heightOf(context),
            child: IdentityPicture(
              _trouble == _Trouble.retry ? 1 : 0,
              photos: _photos,
            ),
          ),
        ),
        const SizedBox(height: 26),
        Semantics(
          liveRegion: true,
          child: IdentityWords(
            it(_trouble.name),
            itText(_trouble == _Trouble.retry ? 'story2' : _trouble.name),
          ),
        ),
      ],
    );
  }
}
