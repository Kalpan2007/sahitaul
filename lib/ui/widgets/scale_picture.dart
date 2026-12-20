// Simple drawings for the three scale-check steps: phone alone, goods alone,
// both together. Drawn in code, so no image assets are needed.

import 'package:flutter/material.dart';

import '../theme.dart';

enum ScalePictureKind { phone, goods, both }

class ScalePicture extends StatelessWidget {
  const ScalePicture({super.key, required this.kind, this.height = 150});
  final ScalePictureKind kind;
  final double height;

  @override
  Widget build(BuildContext context) {
    final label = switch (kind) {
      ScalePictureKind.phone => 'Only the phone on the scale',
      ScalePictureKind.goods => 'Only the goods on the scale',
      ScalePictureKind.both => 'Goods and phone on the scale together',
    };
    return Semantics(
      image: true,
      label: label,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: _ScalePainter(kind)),
      ),
    );
  }
}

class _ScalePainter extends CustomPainter {
  _ScalePainter(this.kind);
  final ScalePictureKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final scaleW = (w * 0.62).clamp(160.0, 300.0);
    final baseTop = h * 0.62;

    final body = Paint()..color = AppColors.deepGreen;
    final pan = Paint()..color = const Color(0xFFD9D4C7);
    final display = Paint()..color = const Color(0xFF0B1F18);

    // Scale body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(cx - scaleW / 2, baseTop, scaleW, h * 0.32),
      const Radius.circular(14),
    );
    canvas.drawRRect(bodyRect, body);
    // Pan
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - scaleW * 0.46, baseTop - 10, scaleW * 0.92, 12),
        const Radius.circular(6),
      ),
      pan,
    );
    // Display
    final dispRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        cx - scaleW * 0.22,
        baseTop + h * 0.08,
        scaleW * 0.44,
        h * 0.15,
      ),
      const Radius.circular(6),
    );
    canvas.drawRRect(dispRect, display);
    final tp = TextPainter(
      text: TextSpan(
        text: switch (kind) {
          ScalePictureKind.phone => 'A',
          ScalePictureKind.goods => 'G',
          ScalePictureKind.both => 'T',
        },
        style: const TextStyle(
          color: AppColors.marketYellow,
          fontWeight: FontWeight.w800,
          fontSize: 18,
          fontFamily: appFont,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
      canvas,
      Offset(cx - tp.width / 2, dispRect.center.dy - tp.height / 2),
    );

    final panTop = baseTop - 10;
    if (kind != ScalePictureKind.phone) {
      _bag(
        canvas,
        Offset(cx - (kind == ScalePictureKind.both ? 30 : 0), panTop),
        h,
      );
    }
    if (kind != ScalePictureKind.goods) {
      _phone(
        canvas,
        Offset(cx + (kind == ScalePictureKind.both ? 46 : 0), panTop),
        h,
      );
    }
  }

  void _bag(Canvas canvas, Offset bottomCenter, double h) {
    final bagH = h * 0.42;
    final bagW = bagH * 0.95;
    final rect = Rect.fromCenter(
      center: bottomCenter.translate(0, -bagH / 2),
      width: bagW,
      height: bagH,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(14)),
      Paint()..color = AppColors.marketYellow,
    );
    // Tomatoes peeking out
    final red = Paint()..color = AppColors.tomato;
    for (final dx in [-0.25, 0.05, 0.3]) {
      canvas.drawCircle(
        Offset(rect.center.dx + bagW * dx, rect.top + 4),
        bagW * 0.16,
        red,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(rect.left, rect.top + 6, bagW, bagH - 6),
        const Radius.circular(14),
      ),
      Paint()..color = AppColors.marketYellow,
    );
  }

  void _phone(Canvas canvas, Offset bottomCenter, double h) {
    final ph = h * 0.16;
    final pw = ph * 2.6;
    final rect = Rect.fromCenter(
      center: bottomCenter.translate(0, -ph / 2),
      width: pw,
      height: ph,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(6)),
      Paint()..color = const Color(0xFF2B2F36),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(3), const Radius.circular(4)),
      Paint()..color = const Color(0xFF5E7FA8),
    );
  }

  @override
  bool shouldRepaint(_ScalePainter old) => old.kind != kind;
}
