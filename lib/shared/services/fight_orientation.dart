import "package:desi_dangal/shared/services/web_landscape_stub.dart"
    if (dart.library.js_interop) "package:desi_dangal/shared/services/web_landscape_web.dart" as web;
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";

/// Landscape is only wanted while a fight is on screen; menus and the rest
/// of the app stay in whatever orientation the phone is held.
///
/// [enter] when a fight opens, [exit] when it closes. Calls are counted, so
/// fight → result → fight (where the next fight may open before the last one
/// closes) never drops out of landscape midway.
///
/// - Native apps: locks the device to landscape.
/// - Web on phones: goes fullscreen and locks landscape where the browser
///   allows it (Android Chrome); see `web/index.html`.
/// - Everywhere: [active] tells `ForceLandscape` to draw the app sideways
///   if the screen is still portrait (iOS Safari can't be locked).
class FightOrientation {
  FightOrientation._();

  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);
  static int _open = 0;

  static void enter() {
    _open++;
    if (_open != 1) return;
    active.value = true;
    if (kIsWeb) {
      web.enterLandscape();
    } else {
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  static void exit() {
    if (_open == 0) return;
    _open--;
    if (_open != 0) return;
    active.value = false;
    if (kIsWeb) {
      web.exitLandscape();
    } else {
      SystemChrome.setPreferredOrientations(const <DeviceOrientation>[]);
    }
  }
}
