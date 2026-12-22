import 'dart:io';

import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/auth/widgets/auth_style.dart';
import 'package:movera/presentation/driver/signup/signup_common.dart';

import 'job33_drawings.dart';

/// Job 33, MOCKUP ONLY: the start screen of the virtual session, a story of
/// 4 or 5 pictures above the Start button.

/// The app's font Urbanist in Light and Regular. NOTE: the app itself ships
/// only 500, 600 and 800 today.
TextStyle thin(
  double size, {
  FontWeight weight = FontWeight.w300,
  Color color = AccountStyle.ink,
}) => AuthText.urbanist(size: size, weight: weight, color: color, height: 1.35);

/// The sign-up pages' black button, with a lighter label.
Widget blackButton(String label, VoidCallback? onPressed) => SizedBox(
  height: 54,
  width: double.infinity,
  child: FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: AccountStyle.ink,
      disabledBackgroundColor: AccountStyle.ink.withValues(alpha: 0.35),
      foregroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    onPressed: onPressed,
    child: Text(label, style: AuthText.urbanist(size: 16, color: Colors.white)),
  ),
);

typedef StoryPage = ({String title, String text});

const List<StoryPage> storyPages = [
  (
    title: 'Verify your identity',
    text: 'A short face scan before you can drive.',
  ),
  (title: 'Get ready', text: 'Good light, no sunglasses or cap.'),
  (
    title: 'Turn your head',
    text: 'Right, left, up and down, until the ring is green.',
  ),
  (
    title: 'We check it',
    text:
        'We compare it with your ID and your profile photo, '
        'and let you know.',
  ),
];

/// The chosen photos, in name order (`JOB33_PHOTOS=<dir>`), else none.
final List<File> storyPhotos = () {
  final dir = Platform.environment['JOB33_PHOTOS'];
  if (dir == null) return const <File>[];
  return [
    for (final f in Directory(dir).listSync())
      if (f is File && RegExp(r'\.(jpe?g|png|webp)$').hasMatch(f.path)) f,
  ]..sort((a, b) => a.path.compareTo(b.path));
}();

class StartScreen extends StatelessWidget {
  const StartScreen({super.key});

  @override
  Widget build(BuildContext context) => SignupScaffold(
    onBack: () {},
    button: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        blackButton('Start', () {}),
        const SizedBox(height: 4),
        TextButton(
          onPressed: () {},
          child: Text(
            'Contact support',
            style: thin(14, weight: FontWeight.w400, color: AccountStyle.muted),
          ),
        ),
      ],
    ),
    children: const [Story()],
  );
}

class Story extends StatefulWidget {
  const Story({super.key});
  @override
  State<Story> createState() => _StoryState();
}

class _StoryState extends State<Story> with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && !_last) _go(_page + 1);
        });
  int _page = 0;
  bool _still = false;
  bool get _last => _page == storyPages.length - 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _play();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  void _play() {
    if (_still) {
      _time.stop();
    } else if (!_time.isCompleted) {
      _time.forward();
    }
  }

  void _go(int page) {
    if (page >= storyPages.length) return; // it stays at the last
    setState(() => _page = page < 0 ? 0 : page);
    _time.value = 0;
    _play();
  }

  @override
  Widget build(BuildContext context) {
    final page = storyPages[_page];
    final height = storyPictureHeight(context);
    Widget fade(Widget child) => AnimatedSwitcher(
      duration: _still ? Duration.zero : const Duration(milliseconds: 300),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: AnimatedBuilder(
            animation: _time,
            builder: (context, _) => Row(
              children: [
                for (var i = 0; i < storyPages.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(1),
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: AccountStyle.ink,
                        backgroundColor: AccountStyle.line,
                        value: i < _page || (i == _page && _still)
                            ? 1
                            : i == _page
                            ? _time.value
                            : 0,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Semantics(
          label: 'Picture ${_page + 1} of ${storyPages.length}',
          onIncrease: () => _go(_page + 1),
          onDecrease: () => _go(_page - 1),
          value: '${_page + 1}',
          increasedValue: '${_page + 2}',
          decreasedValue: '$_page',
          child: GestureDetector(
            key: const ValueKey('story-picture'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (tap) => _go(
              tap.localPosition.dx < context.size!.width / 2
                  ? _page - 1
                  : _page + 1,
            ),
            onLongPressStart: (_) => _time.stop(),
            onLongPressEnd: (_) => _play(),
            onHorizontalDragEnd: (drag) {
              final speed = drag.primaryVelocity ?? 0;
              if (speed != 0) _go(speed < 0 ? _page + 1 : _page - 1);
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(height: height, child: fade(storyPicture(_page))),
            ),
          ),
        ),
        const SizedBox(height: 22),
        // Always the same height: nothing jumps.
        SizedBox(
          height: 92,
          child: fade(
            Semantics(
              key: ValueKey(_page),
              liveRegion: true,
              child: Column(
                children: [
                  Text(
                    page.title,
                    key: const ValueKey('story-title'),
                    textAlign: TextAlign.center,
                    style: thin(26, weight: FontWeight.w400),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    page.text,
                    textAlign: TextAlign.center,
                    style: thin(15.5, color: AccountStyle.muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Picture [page] (4 = the screen "done"): a chosen photo, else the drawing.
Widget storyPicture(int page) {
  if (page < storyPhotos.length) {
    return Image.file(
      storyPhotos[page],
      key: ValueKey('photo-$page'),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
    );
  }
  return StoryDrawing(page, key: ValueKey('photo-$page'));
}

double storyPictureHeight(BuildContext context) =>
    (MediaQuery.sizeOf(context).height * 0.45).clamp(200.0, 380.0);

/// Screen 3. [toSupport]: three tries did not confirm the scan.
class DoneScreen extends StatelessWidget {
  const DoneScreen({super.key, this.toSupport = false});
  final bool toSupport;

  @override
  Widget build(BuildContext context) => SignupScaffold(
    button: blackButton('Done', () {}),
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: storyPictureHeight(context),
          // Not confirmed: the calm picture of the check, not the road.
          child: storyPicture(toSupport ? 5 : 4),
        ),
      ),
      const SizedBox(height: 26),
      Text(
        toSupport ? 'We will check it for you' : 'Your virtual session is done',
        textAlign: TextAlign.center,
        style: thin(26, weight: FontWeight.w400),
      ),
      const SizedBox(height: 8),
      Text(
        toSupport
            ? 'Support looks at your scan and sends you a message.'
            : 'Thank you. We compare your scan with your ID and profile '
                  'photo, and let you know when it is approved.',
        textAlign: TextAlign.center,
        style: thin(15.5, color: AccountStyle.muted),
      ),
    ],
  );
}
