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

    // ViewBox 90x72. M outer frame with QRS at the valley.
    final sx = size.width / 90;
    final sy = size.height / 72;

    final path = Path()
      ..moveTo(6 * sx,  66 * sy)   // bottom-left
      ..lineTo(6 * sx,  6 * sy)    // up: left vertical
      ..lineTo(30 * sx, 48 * sy)   // diagonal down: left slope of M
      ..lineTo(36 * sx, 54 * sy)   // Q: small dip
      ..lineTo(45 * sx, 6 * sy)    // R: sharp spike to top
      ..lineTo(54 * sx, 54 * sy)   // S: dip back down
      ..lineTo(60 * sx, 48 * sy)   // recover to right-center
      ..lineTo(84 * sx, 6 * sy)    // diagonal up: right slope of M
      ..lineTo(84 * sx, 66 * sy);  // down: right vertical

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EkgPainter old) => old.color != color;
}
