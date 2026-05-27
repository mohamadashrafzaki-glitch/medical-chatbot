import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

// Brand gradient: linear-gradient(135deg, #00C9A7 0%, #1A7FFF 100%)
const Color _kTeal = Color(0xFF00C9A7);
const Color _kBlue = Color(0xFF1A7FFF);
const LinearGradient _kGrad = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [_kTeal, _kBlue],
);

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    // Make status bar icons white on gradient background
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ));
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) context.go('/login');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: _kGrad),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // EKG logo icon
              _EkgIcon(size: 120),

              const SizedBox(height: 20),

              // "MediMe" wordmark
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 42,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                  ),
                  children: [
                    TextSpan(text: 'Medi', style: TextStyle(color: Colors.white)),
                    TextSpan(text: 'Me', style: TextStyle(color: Color(0xFFA5F3FC))),
                  ],
                ),
              ),

              const SizedBox(height: 10),

              // Tagline
              Text(
                'Your Health, Simplified',
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withOpacity(0.75),
                ),
              ),

              const Spacer(),

              // Bottom indicator pill
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
  }
}

/// EKG heartbeat path rendered as a CustomPainter.
class _EkgIcon extends StatelessWidget {
  final double size;
  const _EkgIcon({this.size = 120});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.8,
      child: CustomPaint(painter: _EkgPainter()),
    );
  }
}

class _EkgPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = size.width * 0.07
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Viewbox 0 0 90 72 — scale to actual size
    final double scaleX = size.width / 90;
    final double scaleY = size.height / 72;

    final path = Path();
    // M 8 64 L 8 8 L 30 44 L 35 44 L 38 24 L 44 63 L 49 44 L 54 44 L 82 8 L 82 64
    path.moveTo(8 * scaleX, 64 * scaleY);
    path.lineTo(8 * scaleX, 8 * scaleY);
    path.lineTo(30 * scaleX, 44 * scaleY);
    path.lineTo(35 * scaleX, 44 * scaleY);
    path.lineTo(38 * scaleX, 24 * scaleY);
    path.lineTo(44 * scaleX, 63 * scaleY);
    path.lineTo(49 * scaleX, 44 * scaleY);
    path.lineTo(54 * scaleX, 44 * scaleY);
    path.lineTo(82 * scaleX, 8 * scaleY);
    path.lineTo(82 * scaleX, 64 * scaleY);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EkgPainter old) => false;
}
