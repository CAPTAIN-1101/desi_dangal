import "package:desi_dangal/modules/fight/frame_rate_monitor.dart";
import "package:flutter_test/flutter_test.dart";

const Duration slow = Duration(milliseconds: 33); // ~30 fps
const Duration fast = Duration(microseconds: 16667); // 60 fps

int framesFor(Duration total, Duration d) => total.inMicroseconds ~/ d.inMicroseconds + 1;

void main() {
  test("steady 60 fps never downgrades", () {
    final FrameRateMonitor m = FrameRateMonitor();
    for (int i = 0; i < 60 * 20; i++) {
      expect(m.addFrame(fast), isFalse);
    }
  });

  test("sustained 30 fps downgrades once, after warmup + window", () {
    final FrameRateMonitor m = FrameRateMonitor();
    int fired = 0;
    int firstAt = -1;
    for (int i = 0; i < 30 * 20; i++) {
      if (m.addFrame(slow)) {
        fired++;
        firstAt = i;
      }
    }
    expect(fired, 1);
    expect(firstAt, greaterThanOrEqualTo(framesFor(const Duration(seconds: 5), slow) - 2));
  });

  test("a tab switch (one huge frame) does not downgrade", () {
    final FrameRateMonitor m = FrameRateMonitor();
    for (int i = 0; i < 200; i++) {
      m.addFrame(fast);
    }
    expect(m.addFrame(const Duration(seconds: 8)), isFalse);
    for (int i = 0; i < 60 * 10; i++) {
      expect(m.addFrame(fast), isFalse);
    }
  });

  test("a brief hitch inside a good window does not downgrade", () {
    final FrameRateMonitor m = FrameRateMonitor();
    for (int i = 0; i < 60 * 3; i++) {
      m.addFrame(fast);
    }
    for (int i = 0; i < 10; i++) {
      expect(m.addFrame(slow), isFalse);
    }
    for (int i = 0; i < 60 * 6; i++) {
      expect(m.addFrame(fast), isFalse);
    }
  });

  test("reset starts the warmup again", () {
    final FrameRateMonitor m = FrameRateMonitor();
    for (int i = 0; i < 30 * 4; i++) {
      m.addFrame(slow);
    }
    m.reset();
    // 4 s of slow frames after a reset is still inside warmup + window.
    for (int i = 0; i < 30 * 4; i++) {
      expect(m.addFrame(slow), isFalse);
    }
  });
}
