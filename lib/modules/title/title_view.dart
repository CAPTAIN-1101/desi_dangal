import "dart:math" as math;

import "package:desi_dangal/app/theme/app_theme.dart";
import "package:desi_dangal/modules/title/title_controller.dart";
import "package:flutter/material.dart";
import "package:get/get.dart";

class TitleView extends GetView<TitleController> {
  const TitleView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: controller.start,
        child: const _TitleBody(),
      ),
    );
  }
}

class _TitleBody extends StatefulWidget {
  const _TitleBody();

  @override
  State<_TitleBody> createState() => _TitleBodyState();
}

class _TitleBodyState extends State<_TitleBody> with TickerProviderStateMixin {
  late final AnimationController _spin;
  late final AnimationController _bounce;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _spin = AnimationController(vsync: this, duration: const Duration(seconds: 40))
      ..repeat();
    _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
      ..repeat(reverse: true);
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _spin.dispose();
    _bounce.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        // Rotating starburst behind the logo.
        AnimatedBuilder(
          animation: _spin,
          builder: (BuildContext context, Widget? child) {
            return CustomPaint(painter: _StarburstPainter(_spin.value * math.pi * 2));
          },
        ),
        SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: MediaQuery.sizeOf(context).height - 48,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const SizedBox(height: 12),
                  AnimatedBuilder(
                    animation: _bounce,
                    builder: (BuildContext context, Widget? child) {
                      final double t = Curves.easeInOut.transform(_bounce.value);
                      return Transform.translate(
                        offset: Offset(0, -10 * t),
                        child: Transform.rotate(angle: -0.02 + 0.04 * t, child: child),
                      );
                    },
                    child: Column(
                      children: <Widget>[
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            "DESI",
                            style: text.displayLarge?.copyWith(
                              color: AppColors.yellow,
                              fontSize: 84,
                              shadows: const <Shadow>[
                                Shadow(color: AppColors.red, offset: Offset(5, 5)),
                                Shadow(color: AppColors.ink, offset: Offset(10, 10)),
                              ],
                            ),
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            "DANGAL",
                            style: text.displayLarge?.copyWith(
                              color: AppColors.cream,
                              fontSize: 96,
                              shadows: const <Shadow>[
                                Shadow(color: AppColors.orange, offset: Offset(5, 5)),
                                Shadow(color: AppColors.ink, offset: Offset(10, 10)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.teal,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.ink, width: 2),
                    ),
                    child: const Text(
                      "GALI KA CHAMPION",
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Nine gali legends. One champion. Zero downloads of drama —\njust tap and fight.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.creamDim, fontSize: 16, height: 1.4),
                  ),
                  const SizedBox(height: 34),
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (BuildContext context, Widget? child) {
                      return Opacity(opacity: 0.45 + 0.55 * _pulse.value, child: child);
                    },
                    child: const Text(
                      "▶  TAP TO START  ◀",
                      style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Icon(Icons.info_outline, color: AppColors.teal),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                "All fighters are original, fictional characters. "
                                "This is cartoon slapstick — please don't imitate "
                                "the moves in real life. No real persons, parties "
                                "or politicians are depicted.",
                                style: text.bodyMedium?.copyWith(color: AppColors.creamDim),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    "v1.0.0  •  100% frontend  •  No account needed",
                    style: TextStyle(color: AppColors.creamDim, fontSize: 13),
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

/// Alternating orange/yellow poster rays radiating from the centre.
class _StarburstPainter extends CustomPainter {
  const _StarburstPainter(this.rotation);

  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset centre = Offset(size.width / 2, size.height * 0.42);
    final double radius = math.max(size.width, size.height);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.16),
          radius: 1.0,
          colors: <Color>[Color(0xFF472716), AppColors.inkSoft, AppColors.ink],
          stops: <double>[0.0, 0.55, 1.0],
        ).createShader(Offset.zero & size),
    );
    const int rays = 24;
    for (int i = 0; i < rays; i++) {
      final double a0 = rotation + (i / rays) * math.pi * 2;
      final double a1 = rotation + ((i + 0.5) / rays) * math.pi * 2;
      final Paint paint = Paint()
        ..color = (i.isEven ? AppColors.orange : AppColors.yellow)
            .withValues(alpha: 0.16);
      final Path path = Path()
        ..moveTo(centre.dx, centre.dy)
        ..lineTo(centre.dx + math.cos(a0) * radius, centre.dy + math.sin(a0) * radius)
        ..lineTo(centre.dx + math.cos(a1) * radius, centre.dy + math.sin(a1) * radius)
        ..close();
      canvas.drawPath(path, paint);
    }
    // Soft dark vignette so text stays readable without blacking out the screen.
    final Paint vignette = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          AppColors.ink.withValues(alpha: 0),
          AppColors.ink.withValues(alpha: 0.52),
        ],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, vignette);
  }

  @override
  bool shouldRepaint(_StarburstPainter oldDelegate) => oldDelegate.rotation != rotation;
}
