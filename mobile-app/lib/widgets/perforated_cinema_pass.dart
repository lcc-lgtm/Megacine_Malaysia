import 'package:flutter/material.dart';

class TicketPassClipper extends CustomClipper<Path> {
  final double notchRadius;
  final double cutoutYRatio;

  TicketPassClipper({this.notchRadius = 12.0, this.cutoutYRatio = 0.68});

  @override
  Path getClip(Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height),
        const Radius.circular(20),
      ));

    final cutoutY = size.height * cutoutYRatio;

    final leftNotch = Path()
      ..addOval(Rect.fromCircle(center: Offset(0, cutoutY), radius: notchRadius));

    final rightNotch = Path()
      ..addOval(Rect.fromCircle(center: Offset(size.width, cutoutY), radius: notchRadius));

    var finalPath = Path.combine(PathOperation.difference, path, leftNotch);
    finalPath = Path.combine(PathOperation.difference, finalPath, rightNotch);
    return finalPath;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => true;
}

class PerforatedPassPainter extends CustomPainter {
  final double cutoutYRatio;
  final double notchRadius;

  PerforatedPassPainter({this.cutoutYRatio = 0.68, this.notchRadius = 12.0});

  @override
  void paint(Canvas canvas, Size size) {
    final cutoutY = size.height * cutoutYRatio;

    // Perforated dashed line between notches
    final dashPaint = Paint()
      ..color = const Color(0xFF334155)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    double startX = notchRadius + 8;
    final endX = size.width - notchRadius - 8;
    const dashWidth = 6.0;
    const dashSpace = 4.0;

    while (startX < endX) {
      canvas.drawLine(
        Offset(startX, cutoutY),
        Offset(startX + dashWidth < endX ? startX + dashWidth : endX, cutoutY),
        dashPaint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
