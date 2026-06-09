import 'package:flutter/material.dart';

class EkgLogo extends StatelessWidget {
  final double width;
  final double height;
  final Color color;

  const EkgLogo({super.key, this.width = 32, this.height = 26, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(width, height),
      painter: _EkgPainter(color: color),
    );
  }
}

class _EkgPainter extends CustomPainter {
  final Color color;
  _EkgPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.width * 0.072
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Official MediMe_Logo_White.svg icon geometry, normalized to a
    // 82.214 x 62.216 box. M frame with a downward QRS spike at the valley.
    final sx = size.width / 82.214;
    final sy = size.height / 62.216;

    final path = Path()
      ..moveTo(0 * sx,      62.216 * sy)  // bottom-left
      ..lineTo(0 * sx,      0 * sy)       // up: left vertical
      ..lineTo(24.442 * sx, 39.996 * sy)  // diagonal down: left valley
      ..lineTo(29.997 * sx, 39.996 * sy)  // baseline segment
      ..lineTo(33.330 * sx, 17.776 * sy)  // Q: small upstroke
      ..lineTo(39.996 * sx, 61.105 * sy)  // R: sharp spike down
      ..lineTo(45.551 * sx, 39.996 * sy)  // S: recover to baseline
      ..lineTo(51.106 * sx, 39.996 * sy)  // baseline segment
      ..lineTo(82.214 * sx, 0 * sy)       // diagonal up: right slope of M
      ..lineTo(82.214 * sx, 62.216 * sy); // down: right vertical

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EkgPainter old) => old.color != color;
}
