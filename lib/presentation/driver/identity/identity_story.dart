import 'package:flutter/material.dart';
import 'package:movera/presentation/driver/account/account_style.dart';
import 'package:movera/presentation/driver/identity/identity_pictures.dart';
import 'package:movera/presentation/driver/identity/identity_style.dart';
import 'package:movera/presentation/driver/identity/identity_texts.dart';

/// The start of the identity check: four pictures, 5 seconds each. A tap on
/// the right or left half and a swipe change the picture, a finger held on it
/// pauses, and it stays at the last. With reduced motion it does not play.
class IdentityStory extends StatefulWidget {
  const IdentityStory({super.key, required this.photos});

  final Map<int, String> photos;

  static const pages = 4;
  static const each = Duration(seconds: 5);

  @override
  State<IdentityStory> createState() => _IdentityStoryState();
}

class _IdentityStoryState extends State<IdentityStory>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(vsync: this, duration: IdentityStory.each)
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed) _go(_page + 1);
        });
  int _page = 0;
  bool _still = false;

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
    if (page >= IdentityStory.pages) return; // it stays at the last
    setState(() => _page = page < 0 ? 0 : page);
    _time.value = 0;
    _play();
  }

  @override
  Widget build(BuildContext context) {
    Widget fade(Widget child) => AnimatedSwitcher(
      duration: _still ? Duration.zero : const Duration(milliseconds: 300),
      // From the top: a longer sentence does not move the title.
      layoutBuilder: (now, before) =>
          Stack(alignment: Alignment.topCenter, children: [...before, ?now]),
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
                for (var i = 0; i < IdentityStory.pages; i++) ...[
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
          value: '${_page + 1} / ${IdentityStory.pages}',
          increasedValue: _page + 1 < IdentityStory.pages
              ? '${_page + 2} / ${IdentityStory.pages}'
              : null,
          decreasedValue: _page > 0 ? '$_page / ${IdentityStory.pages}' : null,
          onIncrease: _page + 1 < IdentityStory.pages
              ? () => _go(_page + 1)
              : null,
          onDecrease: _page > 0 ? () => _go(_page - 1) : null,
          child: LayoutBuilder(
            builder: (context, box) => GestureDetector(
              key: const ValueKey('identity-picture'),
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapUp: (tap) => _go(
                tap.localPosition.dx < box.maxWidth / 2 ? _page - 1 : _page + 1,
              ),
              onLongPressStart: (_) => _time.stop(),
              onLongPressEnd: (_) => _play(),
              onLongPressCancel: _play,
              onHorizontalDragEnd: (drag) {
                final speed = drag.primaryVelocity ?? 0;
                if (speed != 0) _go(speed < 0 ? _page + 1 : _page - 1);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(
                  height: IdentityPicture.heightOf(context),
                  child: fade(
                    IdentityPicture(
                      _page,
                      key: ValueKey(_page),
                      photos: widget.photos,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        // Always the same height: nothing jumps.
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(92),
          ),
          child: fade(
            Semantics(
              key: ValueKey(_page),
              liveRegion: true,
              child: IdentityWords(
                it('story${_page + 1}'),
                itText('story${_page + 1}'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
