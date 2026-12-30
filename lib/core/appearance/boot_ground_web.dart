import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Web: remembers the look the app shows (`dark`, `light` or `system`) for
/// the next start, so web/index.html paints its loading page in the same
/// look before the app has loaded (no white flash at night). On this
/// browser only (Rule 0).
void rememberBootGround(String look) {
  try {
    final storage = globalContext['localStorage'] as JSObject?;
    storage?.callMethod<JSAny?>(
      'setItem'.toJS,
      'movera.bootGround'.toJS,
      look.toJS,
    );
  } catch (_) {
    // Private mode or no storage: the loading page stays light.
  }
}
