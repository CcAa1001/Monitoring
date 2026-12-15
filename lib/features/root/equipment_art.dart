import 'package:flutter/material.dart';

/// A stack of labelled transit cases, drawn in an isometric coordinate system.
class EquipmentArt extends CustomPainter {
  const EquipmentArt();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 480, size.height / 400);
    // Fit the highest lid and the nearest bottom corner inside the viewport.
    canvas.translate(24, 56);
    canvas.scale(.88);
    final brush = Paint();
    const ink = Color(0xFF0B302E);
    const rim = Color(0xFFB8E2D4);
    const amber = Color(0xFFFFBF55);
    Offset project(double x, double y, double z) => Offset(210 + x - y, 212 + (x + y) * .43 - z);

    void line(Offset a, Offset b, Color color, [double width = 1]) {
      canvas.drawLine(
        a,
        b,
        brush
          ..color = color
          ..strokeWidth = width,
      );
    }

    void face(List<Offset> points, Color color) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(
        path,
        brush
          ..style = PaintingStyle.fill
          ..color = color,
      );
      canvas.drawPath(
        path,
        brush
          ..style = PaintingStyle.stroke
          ..color = ink
          ..strokeWidth = 1.5,
      );
    }

    void box(double x, double y, double z, double w, double d, double h, Color top, Color front, Color side) {
      final a = project(x, y, z + h);
      final b = project(x + w, y, z + h);
      final c = project(x + w, y + d, z + h);
      final e = project(x, y + d, z + h);
      final down = Offset(0, h);
      face([e, c, c + down, e + down], front);
      face([b, c, c + down, b + down], side);
      face([a, b, c, e], top);
    }

    for (double i = -160; i <= 360; i += 40) {
      line(project(i, -120, 0), project(i, 320, 0), const Color(0x265BBDA2));
      line(project(-120, i, 0), project(360, i, 0), const Color(0x265BBDA2));
    }

    void transitCase(double z, {bool highlighted = false}) {
      final top = highlighted ? const Color(0xFFFFD582) : rim;
      final front = highlighted ? amber : const Color(0xFF76BCA9);
      final side = highlighted ? const Color(0xFFC77924) : const Color(0xFF338678);
      box(4, 4, z, 212, 142, 62, top, front, side);
      box(0, 0, z + 62, 220, 150, 12, top, front, side);
      for (double x in [18.0, 186.0]) {
        box(x, 146, z + 42, 16, 6, 25, rim, ink, ink);
        line(project(x + 3, 152, z + 57), project(x + 13, 152, z + 57), rim, 3);
      }
      // Recessed handle, inventory label and strengthening ribs.
      box(78, 146, z + 23, 64, 4, 22, ink, ink, ink);
      line(project(86, 150, z + 34), project(134, 150, z + 34), front, 6);
      for (double y in [15.0, 26.0, 37.0, 116.0, 127.0]) {
        line(project(216, y, z + 9), project(216, y, z + 52), ink, 2);
      }
      box(216, 55, z + 14, 1, 44, 32, rim, Colors.white, Colors.white);
      for (double y in [60.0, 64.0, 70.0, 74.0, 77.0, 84.0, 90.0, 94.0]) {
        line(project(218, y, z + 20), project(218, y, z + 40), ink, y % 3 == 0 ? 3 : 1);
      }
      for (double y = 18; y < 150; y += 28) {
        box(15, y, z + 74, 190, 4, 3, top, side, side);
      }
    }

    transitCase(0);
    transitCase(80);
    transitCase(172, highlighted: true);
    canvas.restore();
  }

  @override
  bool shouldRepaint(EquipmentArt oldDelegate) => false;
}
