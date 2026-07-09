import 'package:flutter/material.dart';

class StickFigurePainter extends CustomPainter {
  const StickFigurePainter({
    required this.shoulder,
    required this.hip,
    required this.leftHand,
    required this.rightHand,
    required this.leftFoot,
    required this.rightFoot,
    this.highlightedPoint,
  });

  final Offset shoulder;
  final Offset hip;
  final Offset leftHand;
  final Offset rightHand;
  final Offset leftFoot;
  final Offset rightFoot;
  final Offset? highlightedPoint;

  @override
  void paint(Canvas canvas, Size size) {
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final body = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final joint = Paint()
      ..color = const Color(0xFFE9EDF5)
      ..style = PaintingStyle.fill;
    final headPaint = Paint()
      ..color = const Color(0xFF111318).withValues(alpha: 0.82)
      ..style = PaintingStyle.fill;
    final headBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;

    final headCenter = shoulder - const Offset(0, 28);

    void drawLine(Offset a, Offset b) {
      canvas.drawLine(a, b, shadow);
      canvas.drawLine(a, b, body);
    }

    drawLine(shoulder, hip);
    drawLine(shoulder, leftHand);
    drawLine(shoulder, rightHand);
    drawLine(hip, leftFoot);
    drawLine(hip, rightFoot);

    canvas.drawCircle(headCenter, 13, headPaint);
    canvas.drawCircle(headCenter, 13, headBorder);

    for (final point in [
      shoulder,
      hip,
      leftHand,
      rightHand,
      leftFoot,
      rightFoot,
    ]) {
      canvas.drawCircle(point, 4.5, joint);
    }

    final highlighted = highlightedPoint;
    if (highlighted != null) {
      final accent = Paint()
        ..color = Colors.lightBlueAccent.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3;
      canvas.drawCircle(highlighted, 13, accent);
    }
  }

  @override
  bool shouldRepaint(covariant StickFigurePainter oldDelegate) {
    return shoulder != oldDelegate.shoulder ||
        hip != oldDelegate.hip ||
        leftHand != oldDelegate.leftHand ||
        rightHand != oldDelegate.rightHand ||
        leftFoot != oldDelegate.leftFoot ||
        rightFoot != oldDelegate.rightFoot ||
        highlightedPoint != oldDelegate.highlightedPoint;
  }
}
