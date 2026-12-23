import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";

/// Keeps a screen in landscape on phones and tablets while [enabled] is
/// true (the app turns it on only during a fight).
///
/// Mobile browsers (iOS Safari in particular) don't let a web page lock the
/// screen orientation, so when the viewport is portrait we draw the whole app
/// turned 90° clockwise: the player turns the phone sideways and gets a full
/// landscape game. Hit-testing goes through [RotatedBox], so taps, the
/// joystick and buttons keep working. Descendants see a landscape
/// [MediaQuery] (size and safe-area insets rotated to match).
///
/// Desktop and already-landscape screens are left untouched.
class ForceLandscape extends StatelessWidget {
  const ForceLandscape({super.key, required this.enabled, required this.child});

  final ValueListenable<bool> enabled;
  final Widget child;

  static bool get _isMobilePlatform =>
      defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;

  /// Screen insets → the app's insets after a 90° clockwise turn: the
  /// screen's right edge becomes the app's top, its top becomes the app's left.
  static EdgeInsets _rotate(EdgeInsets e) =>
      EdgeInsets.fromLTRB(e.top, e.right, e.bottom, e.left);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: enabled,
      child: child,
      builder: (BuildContext context, bool on, Widget? child) {
        final MediaQueryData mq = MediaQuery.of(context);
        final bool rotate =
            on && _isMobilePlatform && mq.size.height > mq.size.width;
        // Always the same widget shape, only the turn changes: swapping the
        // wrapper in and out would rebuild the Navigator and lose its routes.
        return RotatedBox(
          quarterTurns: rotate ? 1 : 0,
          child: MediaQuery(
            data: rotate
                ? mq.copyWith(
                    size: mq.size.flipped,
                    padding: _rotate(mq.padding),
                    viewPadding: _rotate(mq.viewPadding),
                    viewInsets: _rotate(mq.viewInsets),
                  )
                : mq,
            child: child!,
          ),
        );
      },
    );
  }
}
