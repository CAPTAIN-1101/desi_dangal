/// Watches fight frame times and says when the device is too slow for High
/// graphics.
///
/// Frames during the first [warmup] are ignored (shader warm-up, first
/// loads). After that, each full [window] of frames is averaged; the first
/// window below [minFps] makes [addFrame] return true, once. A single frame
/// longer than 250 ms (switching tabs, a breakpoint) clears the window
/// instead of counting.
class FrameRateMonitor {
  FrameRateMonitor({
    this.minFps = 45,
    this.window = const Duration(seconds: 3),
    this.warmup = const Duration(seconds: 2),
  });

  final double minFps;
  final Duration window;
  final Duration warmup;

  static const Duration _stall = Duration(milliseconds: 250);

  Duration _warmed = Duration.zero;
  Duration _windowTime = Duration.zero;
  int _windowFrames = 0;
  bool _fired = false;

  /// Feeds one frame's duration; true exactly once, when the device is slow.
  bool addFrame(Duration delta) {
    if (_fired) return false;
    if (delta > _stall) {
      _windowTime = Duration.zero;
      _windowFrames = 0;
      return false;
    }
    if (_warmed < warmup) {
      _warmed += delta;
      return false;
    }
    _windowTime += delta;
    _windowFrames++;
    if (_windowTime < window) return false;

    final double fps = _windowFrames / (_windowTime.inMicroseconds / 1e6);
    _windowTime = Duration.zero;
    _windowFrames = 0;
    if (fps < minFps) {
      _fired = true;
      return true;
    }
    return false;
  }

  /// Starts over, warmup included (after pause / resume).
  void reset() {
    _warmed = Duration.zero;
    _windowTime = Duration.zero;
    _windowFrames = 0;
  }
}
