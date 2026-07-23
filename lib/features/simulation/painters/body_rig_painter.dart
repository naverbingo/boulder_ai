import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/body_rig.dart';
import '../simulation_display_settings.dart';
import '../simulation_state.dart';

class BodyRigPainter extends CustomPainter {
  const BodyRigPainter({
    required this.rig,
    required this.highlightedLimb,
    this.settings = defaultSimulationDisplaySettings,
    this.debugEnabled = false,
  });

  final BodyRig rig;
  final SimulationLimb highlightedLimb;
  final SimulationDisplaySettings settings;
  final bool debugEnabled;

  @override
  void paint(Canvas canvas, Size size) {
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = settings.limbStrokeWidth + 3.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final body = Paint()
      ..color = Colors.white.withValues(alpha: 0.93)
      ..style = PaintingStyle.stroke
      ..strokeWidth = settings.limbStrokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final torsoFill = Paint()
      ..color = const Color(0xFF111318).withValues(alpha: 0.50)
      ..style = PaintingStyle.fill;
    final torsoStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = settings.limbStrokeWidth
      ..strokeJoin = StrokeJoin.round;
    final joint = Paint()
      ..color = const Color(0xFFE9EDF5)
      ..style = PaintingStyle.fill;
    final headPaint = Paint()
      ..color = const Color(0xFF111318).withValues(alpha: 0.82)
      ..style = PaintingStyle.fill;
    final headBorder = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeWidth = settings.limbStrokeWidth;

    void drawSegment(Offset a, Offset b) {
      canvas.drawLine(a, b, shadow);
      canvas.drawLine(a, b, body);
    }

    final torso = Path()
      ..moveTo(rig.leftShoulder.dx, rig.leftShoulder.dy)
      ..lineTo(rig.rightShoulder.dx, rig.rightShoulder.dy)
      ..lineTo(rig.rightHip.dx, rig.rightHip.dy)
      ..lineTo(rig.leftHip.dx, rig.leftHip.dy)
      ..close();

    drawSegment(rig.leftHip, rig.leftKnee);
    drawSegment(rig.leftKnee, rig.leftFoot);
    drawSegment(rig.rightHip, rig.rightKnee);
    drawSegment(rig.rightKnee, rig.rightFoot);

    canvas.drawPath(torso, torsoFill);
    canvas.drawPath(torso, torsoStroke);
    drawSegment(rig.neckCenter, rig.shoulderCenter);

    drawSegment(rig.leftShoulder, rig.leftElbow);
    drawSegment(rig.leftElbow, rig.leftHand);
    drawSegment(rig.rightShoulder, rig.rightElbow);
    drawSegment(rig.rightElbow, rig.rightHand);

    final headRadius = math.max(
      7.0,
      (rig.headCenter - rig.neckCenter).distance * 0.42,
    );
    canvas.drawCircle(rig.headCenter, headRadius, headPaint);
    canvas.drawCircle(rig.headCenter, headRadius, headBorder);

    for (final point in [
      rig.neckCenter,
      rig.leftShoulder,
      rig.rightShoulder,
      rig.leftElbow,
      rig.rightElbow,
      rig.leftHand,
      rig.rightHand,
      rig.leftHip,
      rig.rightHip,
      rig.leftKnee,
      rig.rightKnee,
      rig.leftFoot,
      rig.rightFoot,
    ]) {
      canvas.drawCircle(point, settings.jointMarkerSize, joint);
    }

    _drawHighlight(canvas, _pointForLimb(highlightedLimb));
    if (debugEnabled) _drawDebug(canvas);
  }

  void _drawHighlight(Canvas canvas, Offset point) {
    final accent = Paint()
      ..color = Colors.lightBlueAccent.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = settings.limbStrokeWidth;
    canvas.drawCircle(point, settings.handFootMarkerSize, accent);
  }

  void _drawDebug(Canvas canvas) {
    final comPaint = Paint()
      ..color = switch (rig.balanceStatus) {
        BalanceStatus.stable => Colors.greenAccent,
        BalanceStatus.nearLimit => Colors.orangeAccent,
        BalanceStatus.unstable => Colors.redAccent,
      }
      ..style = PaintingStyle.fill;
    final axisPaint = Paint()
      ..color = Colors.amberAccent.withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final boundsPaint = Paint()
      ..color = comPaint.color.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final polygonPaint = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;
    final polygonFill = Paint()
      ..color = Colors.cyanAccent.withValues(alpha: 0.08)
      ..style = PaintingStyle.fill;

    canvas.drawCircle(rig.centerOfMass, 6, comPaint);
    canvas.drawLine(rig.leftShoulder, rig.rightShoulder, axisPaint);
    canvas.drawLine(rig.leftHip, rig.rightHip, axisPaint);
    if (rig.supportPolygon.length >= 3) {
      final path = Path()
        ..moveTo(rig.supportPolygon.first.dx, rig.supportPolygon.first.dy);
      for (final point in rig.supportPolygon.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, polygonFill);
      canvas.drawPath(path, polygonPaint);
    } else {
      for (final point in rig.supportPolygon) {
        canvas.drawCircle(point, 5, polygonPaint);
      }
    }
    final supportBounds = rig.supportBounds;
    if (supportBounds != null) {
      canvas.drawRect(supportBounds, boundsPaint);
      canvas.drawRect(supportBounds.inflate(34), boundsPaint..strokeWidth = 1);
    }

    final textPainter = TextPainter(
      text: TextSpan(
        text:
            'torso ${(rig.torsoAngle * 180 / math.pi).toStringAsFixed(0)}°  '
            'sh ${(rig.shoulderAngle * 180 / math.pi).toStringAsFixed(0)}째  '
            'hip ${(rig.pelvisAngle * 180 / math.pi).toStringAsFixed(0)}째  '
            'bal ${rig.balanceScore.toStringAsFixed(0)} '
            'smear ${rig.smearStability.toStringAsFixed(0)} '
            '${rig.balanceStatus.name}',
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(canvas, rig.centerOfMass + const Offset(8, -18));
  }

  Offset _pointForLimb(SimulationLimb limb) {
    return switch (limb) {
      SimulationLimb.leftHand => rig.leftHand,
      SimulationLimb.rightHand => rig.rightHand,
      SimulationLimb.leftFoot => rig.leftFoot,
      SimulationLimb.rightFoot => rig.rightFoot,
    };
  }

  @override
  bool shouldRepaint(covariant BodyRigPainter oldDelegate) {
    return rig != oldDelegate.rig ||
        highlightedLimb != oldDelegate.highlightedLimb ||
        settings != oldDelegate.settings ||
        debugEnabled != oldDelegate.debugEnabled;
  }
}
