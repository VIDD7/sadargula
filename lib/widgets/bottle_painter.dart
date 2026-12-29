import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../models/bottle_layer.dart';

class _CalloutEntry {
  final double anchorY;
  double resolvedY;
  final String text;

  _CalloutEntry({required this.anchorY, required this.text})
    : resolvedY = anchorY;
}

/// Visualisasi botol PET transparan bertepi tegas (#18181B) sesuai desain referensi,
/// dengan lapisan bahan terukur berbatas jelas dari bawah ke atas:
/// Natrium (~NaCl) -> Gula -> Bahan Padat -> Air (est.) -> Lemak Jenuh.
class BottlePainter extends CustomPainter {
  final List<BottleLayer> layers;
  final double servingSizeMl;
  final double scaleMaxMl;
  final int drinkSeed;
  final bool showCallouts;
  final bool showScaleLabel;

  const BottlePainter({
    required this.layers,
    required this.servingSizeMl,
    required this.scaleMaxMl,
    this.drinkSeed = 1,
    this.showCallouts = true,
    this.showScaleLabel = true,
  });

  static Color solidColorForLabel(String label) {
    final lower = label.toLowerCase();
    if (lower.contains('kopi') || lower.contains('coffee')) {
      return const Color(0xFF4A3327);
    }
    if (lower.contains('teh') ||
        lower.contains('tea') ||
        lower.contains('matcha')) {
      return const Color(0xFF6B8053);
    }
    if (lower.contains('susu') || lower.contains('milk')) {
      return const Color(0xFFECE6D8);
    }
    return const Color(0xFF755240);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final safeScale = scaleMaxMl > 0 ? scaleMaxMl : servingSizeMl;
    final leftPad = showScaleLabel ? 44.0 : 6.0;
    final rightPad = showCallouts ? math.max(106.0, size.width * 0.40) : 6.0;
    final availW = math.max(48.0, size.width - leftPad - rightPad);

    // Proporsi botol PET ramping & lurus (mengacu viewBox 160x228, body 76px)
    final targetW = size.height * 0.34;
    final bottleW = math.min(availW, targetW.clamp(56.0, 82.0));
    final bottleLeft = showCallouts
        ? leftPad + math.max(0.0, (availW - bottleW) * 0.42)
        : leftPad + (availW - bottleW) / 2.0;
    final bottleRight = bottleLeft + bottleW;
    final centerX = bottleLeft + bottleW / 2.0;

    final capW = bottleW * 0.41;
    final capH = math.max(11.0, bottleW * 0.23);
    const topPad = 4.0;
    const bottomPad = 12.0;
    final ringH = math.max(3.5, bottleW * 0.06);
    final neckBottomY = topPad + capH + ringH;
    final shoulderH = math.max(22.0, bottleW * 0.46);
    final bodyTopY = neckBottomY + shoulderH;
    final bodyBottomY = size.height - bottomPad;
    final bodyH = math.max(48.0, bodyBottomY - bodyTopY);
    final cornerR = math.min(12.0, bottleW * 0.16);

    // Bayangan elips lembut di bawah alas botol
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, bodyBottomY + 5),
        width: bottleW * 0.92,
        height: 7.0,
      ),
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.08),
    );

    final bodyPath = _buildBottlePath(
      centerX: centerX,
      left: bottleLeft,
      right: bottleRight,
      neckHalfW: capW * 0.43,
      neckBottomY: neckBottomY,
      shoulderY: bodyTopY,
      bottomY: bodyBottomY,
      cornerR: cornerR,
    );

    // Interior botol PET bening
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFDCE4EE).withValues(alpha: 0.45),
            const Color(0xFFF8FAFC).withValues(alpha: 0.18),
            const Color(0xFFF8FAFC).withValues(alpha: 0.18),
            const Color(0xFFCBD5E1).withValues(alpha: 0.45),
          ],
          stops: const [0.0, 0.18, 0.82, 1.0],
        ).createShader(
          Rect.fromLTRB(bottleLeft, neckBottomY, bottleRight, bodyBottomY),
        ),
    );

    canvas.save();
    canvas.clipPath(bodyPath);

    double cursorY = bodyBottomY;
    final callouts = <_CalloutEntry>[];

    final dividerPaint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = showCallouts ? 1.3 : 1.1
      ..style = PaintingStyle.stroke;

    for (final layer in layers) {
      if (cursorY <= bodyTopY) break;

      final rawPx = (layer.volumeMl / safeScale) * bodyH;
      final drawPx = layer.isMicro ? 4.2 : rawPx.clamp(0.0, cursorY - bodyTopY);
      if (drawPx <= 0.1) continue;

      final topY = math.max(bodyTopY, cursorY - drawPx);
      final rect = Rect.fromLTRB(bottleLeft, topY, bottleRight, cursorY);

      _drawMaterialLayer(canvas, rect, layer);

      // Garis pembatas horizontal tegas antar lapisan sesuai desain referensi
      canvas.drawLine(
        Offset(bottleLeft - 1, topY),
        Offset(bottleRight + 1, topY),
        dividerPaint,
      );

      if (layer.isMicro && showCallouts) {
        callouts.add(
          _CalloutEntry(
            anchorY: (topY + cursorY) / 2.0,
            text: layer.rawValueText,
          ),
        );
      }

      cursorY = topY;
    }

    // Garis skala volume tipis (25%, 50%, 75%) di bagian kaca kosong
    final tickPaint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: 0.42)
      ..strokeWidth = 1.0;
    for (final frac in const [0.25, 0.50, 0.75]) {
      final y = bodyBottomY - bodyH * frac;
      if (y < cursorY - 3) {
        final tickW = frac == 0.50 ? 8.0 : 5.0;
        canvas.drawLine(
          Offset(bottleRight - tickW, y),
          Offset(bottleRight - 1, y),
          tickPaint,
        );
      }
    }

    // Kilau pantulan vertikal kaca PET halus di sisi dalam kiri
    final glarePath = Path()
      ..moveTo(centerX - capW * 0.36, neckBottomY + 8)
      ..cubicTo(
        bottleLeft + bottleW * 0.12,
        neckBottomY + shoulderH * 0.45,
        bottleLeft + bottleW * 0.08,
        bodyTopY - shoulderH * 0.15,
        bottleLeft + bottleW * 0.08,
        bodyTopY + 4,
      )
      ..lineTo(bottleLeft + bottleW * 0.08, bodyBottomY - cornerR - 6);
    canvas.drawPath(
      glarePath,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    canvas.restore();

    // Garis putus-putus kapasitas takaran saji (mL)
    final servingRatio = (servingSizeMl / safeScale).clamp(0.0, 1.0);
    final servingY = bodyBottomY - (servingRatio * bodyH);
    _drawDashedLine(
      canvas,
      Offset(bottleLeft, servingY),
      Offset(bottleRight, servingY),
      Paint()
        ..color = const Color(0xFF94A3B8)
        ..strokeWidth = 1.0,
    );

    if (showScaleLabel) {
      final labelText = '${servingSizeMl.toStringAsFixed(0)} ml';
      final tp = TextPainter(
        text: TextSpan(
          text: labelText,
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: leftPad - 4);
      tp.paint(
        canvas,
        Offset(bottleLeft - tp.width - 7, servingY - tp.height / 2),
      );
    }

    // Garis luar botol tegas bersih (#18181B)
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = showCallouts ? 2.2 : 2.0
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Tutup botol ulir hitam solid + cincin leher
    final capRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH / 2),
        width: capW,
        height: capH,
      ),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(capRect, Paint()..color = AppColors.ink);

    final ribPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;
    for (int i = 1; i <= 4; i++) {
      final rx = capRect.left + (capW / 5) * i;
      canvas.drawLine(
        Offset(rx, capRect.top + 3),
        Offset(rx, capRect.bottom - 3),
        ribPaint,
      );
    }

    final ringRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH + ringH / 2),
        width: capW * 1.13,
        height: ringH,
      ),
      const Radius.circular(2.2),
    );
    canvas.drawRRect(ringRect, Paint()..color = AppColors.ink);

    if (showCallouts && callouts.isNotEmpty) {
      _paintMicroCallouts(
        canvas: canvas,
        callouts: callouts,
        bottleRight: bottleRight,
        maxRightX: size.width - 2,
        minY: bodyTopY + 8,
        maxY: bodyBottomY - 8,
      );
    }
  }

  Path _buildBottlePath({
    required double centerX,
    required double left,
    required double right,
    required double neckHalfW,
    required double neckBottomY,
    required double shoulderY,
    required double bottomY,
    required double cornerR,
  }) {
    final neckLeft = centerX - neckHalfW;
    final neckRight = centerX + neckHalfW;

    return Path()
      ..moveTo(neckLeft, neckBottomY)
      ..lineTo(neckLeft, neckBottomY + 4)
      ..cubicTo(
        neckLeft,
        neckBottomY + (shoulderY - neckBottomY) * 0.42,
        left,
        shoulderY - (shoulderY - neckBottomY) * 0.48,
        left,
        shoulderY,
      )
      ..lineTo(left, bottomY - cornerR)
      ..quadraticBezierTo(left, bottomY, left + cornerR, bottomY)
      ..lineTo(right - cornerR, bottomY)
      ..quadraticBezierTo(right, bottomY, right, bottomY - cornerR)
      ..lineTo(right, shoulderY)
      ..cubicTo(
        right,
        shoulderY - (shoulderY - neckBottomY) * 0.48,
        neckRight,
        neckBottomY + (shoulderY - neckBottomY) * 0.42,
        neckRight,
        neckBottomY + 4,
      )
      ..lineTo(neckRight, neckBottomY)
      ..close();
  }

  void _drawCylinderEdgeShade(Canvas canvas, Rect rect) {
    final shadeW = math.min(9.0, rect.width * 0.12);
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top, shadeW, rect.height),
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.06),
    );
    canvas.drawRect(
      Rect.fromLTWH(rect.right - shadeW, rect.top, shadeW, rect.height),
      Paint()..color = const Color(0xFF0F172A).withValues(alpha: 0.08),
    );
  }

  void _drawMaterialLayer(Canvas canvas, Rect rect, BottleLayer layer) {
    final rand = math.Random(drinkSeed * 997 + layer.key.index * 37);

    switch (layer.key) {
      case BottleLayerKey.sodiumNacl:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDCE8F5), Color(0xFFB1C7DF)],
            ).createShader(rect),
        );
        _drawCylinderEdgeShade(canvas, rect);
        if (rect.height >= 3) {
          final count = math.min(30, math.max(8, (rect.width * rect.height / 24).round()));
          for (int i = 0; i < count; i++) {
            final cx = rect.left + 3 + rand.nextDouble() * math.max(2, rect.width - 6);
            final cy = rect.top + 0.8 + rand.nextDouble() * math.max(1.2, rect.height - 2);
            final sz = 1.5 + rand.nextDouble() * 1.1;
            canvas.save();
            canvas.translate(cx, cy);
            canvas.rotate((rand.nextDouble() - 0.5) * 0.5);
            final r = Rect.fromCenter(center: Offset.zero, width: sz, height: sz);
            canvas.drawRect(
              r,
              Paint()..color = rand.nextDouble() > 0.38 ? Colors.white : const Color(0xFFE3ECF6),
            );
            canvas.drawRect(
              r,
              Paint()
                ..color = const Color(0xFF546E8C).withValues(alpha: 0.55)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.4,
            );
            canvas.restore();
          }
        }
        break;

      case BottleLayerKey.sugar:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFF0E9DC), Color(0xFFE3D9C5), Color(0xFFCFC1A8)],
              stops: [0.0, 0.54, 1.0],
            ).createShader(rect),
        );
        _drawCylinderEdgeShade(canvas, rect);
        const shades = [
          Color(0xFFFFFFFF),
          Color(0xFFFBF7F0),
          Color(0xFFE8DFCF),
          Color(0xFFCFC2AB),
        ];
        final count = math.min(110, math.max(24, (rect.width * rect.height / 14).round()));
        for (int i = 0; i < count; i++) {
          final cx = rect.left + 2.5 + rand.nextDouble() * math.max(2, rect.width - 5);
          final cy = rect.top + 1.4 + rand.nextDouble() * math.max(1.5, rect.height - 2.8);
          final s = 1.4 + rand.nextDouble() * 1.4;
          final h = s * (0.72 + rand.nextDouble() * 0.36);
          canvas.save();
          canvas.translate(cx, cy);
          canvas.rotate(rand.nextDouble() * math.pi);
          final r = Rect.fromCenter(center: Offset.zero, width: s, height: h);
          canvas.drawRect(r, Paint()..color = shades[rand.nextInt(shades.length)]);
          canvas.drawRect(
            r,
            Paint()
              ..color = const Color(0xFF8D7E68).withValues(alpha: 0.34)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.38,
          );
          canvas.restore();
        }
        break;

      case BottleLayerKey.explicitSolid:
        final baseColor = solidColorForLabel(layer.labelId);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [baseColor.withValues(alpha: 0.88), baseColor],
            ).createShader(rect),
        );
        _drawCylinderEdgeShade(canvas, rect);
        final dotPaint = Paint()..color = Colors.black.withValues(alpha: 0.22);
        final lightDot = Paint()..color = Colors.white.withValues(alpha: 0.22);
        final count = math.min(72, (rect.width * rect.height / 16).round());
        for (int i = 0; i < count; i++) {
          final cx = rect.left + rand.nextDouble() * rect.width;
          final cy = rect.top + rand.nextDouble() * rect.height;
          canvas.drawCircle(Offset(cx, cy), 0.9, i.isEven ? dotPaint : lightDot);
        }
        break;

      case BottleLayerKey.waterEst:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDDF2FF), Color(0xFFAEDBFA), Color(0xFF7EC2F0)],
              stops: [0.0, 0.48, 1.0],
            ).createShader(rect),
        );
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.top + 1, rect.width, 2.2),
          Paint()..color = Colors.white.withValues(alpha: 0.42),
        );
        _drawCylinderEdgeShade(canvas, rect);
        if (rect.height > 22) {
          final y1 = rect.top + rect.height * 0.36;
          final wave = Path()
            ..moveTo(rect.left + 4, y1)
            ..quadraticBezierTo(
              rect.left + rect.width * 0.32,
              y1 - 2.4,
              rect.left + rect.width * 0.54,
              y1,
            )
            ..quadraticBezierTo(
              rect.left + rect.width * 0.78,
              y1 + 2.4,
              rect.right - 4,
              y1,
            );
          canvas.drawPath(
            wave,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.44)
              ..strokeWidth = 1.0
              ..style = PaintingStyle.stroke,
          );
        }
        final bubbleCount = rect.height < 18 ? 3 : 9;
        for (int i = 0; i < bubbleCount; i++) {
          final cx = rect.left + 7 + rand.nextDouble() * math.max(8, rect.width - 14);
          final cy = rect.top + 4 + rand.nextDouble() * math.max(3, rect.height - 8);
          final r = 1.1 + rand.nextDouble() * 1.4;
          canvas.drawCircle(
            Offset(cx, cy),
            r,
            Paint()..color = Colors.white.withValues(alpha: 0.35),
          );
          canvas.drawCircle(
            Offset(cx, cy),
            r,
            Paint()
              ..color = Colors.white.withValues(alpha: 0.72)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.45,
          );
        }
        break;

      case BottleLayerKey.satFat:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF2B2), Color(0xFFEFC558), Color(0xFFCE9624)],
              stops: [0.0, 0.52, 1.0],
            ).createShader(rect),
        );
        canvas.drawRect(
          Rect.fromLTWH(rect.left, rect.top + 1, rect.width, 1.8),
          Paint()..color = Colors.white.withValues(alpha: 0.38),
        );
        _drawCylinderEdgeShade(canvas, rect);
        if (rect.height >= 3) {
          final count = math.min(16, math.max(6, (rect.width / 5).round()));
          for (int i = 0; i < count; i++) {
            final cx = rect.left + 5 + rand.nextDouble() * math.max(4, rect.width - 10);
            final cy = rect.top + 1.5 + rand.nextDouble() * math.max(1.5, rect.height - 3);
            final r = 1.1 + rand.nextDouble() * 1.1;
            canvas.drawCircle(
              Offset(cx, cy),
              r,
              Paint()..color = const Color(0xFFFFF0A8).withValues(alpha: 0.88),
            );
            canvas.drawCircle(
              Offset(cx, cy),
              r,
              Paint()
                ..color = const Color(0xFFA67617).withValues(alpha: 0.45)
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.4,
            );
            canvas.drawCircle(
              Offset(cx - r * 0.3, cy - r * 0.3),
              r * 0.34,
              Paint()..color = Colors.white.withValues(alpha: 0.9),
            );
          }
        }
        break;
    }
  }

  void _paintMicroCallouts({
    required Canvas canvas,
    required List<_CalloutEntry> callouts,
    required double bottleRight,
    required double maxRightX,
    required double minY,
    required double maxY,
  }) {
    const double minGap = 24.0;
    callouts.sort((a, b) => a.anchorY.compareTo(b.anchorY));

    for (int i = 1; i < callouts.length; i++) {
      if (callouts[i].resolvedY - callouts[i - 1].resolvedY < minGap) {
        callouts[i].resolvedY = callouts[i - 1].resolvedY + minGap;
      }
    }
    if (callouts.last.resolvedY > maxY) {
      callouts.last.resolvedY = maxY;
      for (int i = callouts.length - 2; i >= 0; i--) {
        if (callouts[i + 1].resolvedY - callouts[i].resolvedY < minGap) {
          callouts[i].resolvedY = math.max(
            minY,
            callouts[i + 1].resolvedY - minGap,
          );
        }
      }
    }
    if (callouts.first.resolvedY < minY) {
      callouts.first.resolvedY = minY;
    }

    final leaderPaint = Paint()
      ..color = AppColors.ink.withValues(alpha: 0.65)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final badgeLeft = bottleRight + 14.0;
    final maxBadgeTextW = math.max(48.0, maxRightX - badgeLeft - 10.0);

    for (final c in callouts) {
      final tp = TextPainter(
        text: TextSpan(
          text: c.text,
          style: const TextStyle(
            fontSize: 9.2,
            fontWeight: FontWeight.w500,
            color: AppColors.ink,
          ),
        ),
        maxLines: 2,
        ellipsis: '...',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxBadgeTextW);

      final path = Path()
        ..moveTo(bottleRight, c.anchorY)
        ..lineTo(bottleRight + 6, c.anchorY)
        ..lineTo(badgeLeft, c.resolvedY);
      canvas.drawPath(path, leaderPaint);
      canvas.drawCircle(
        Offset(bottleRight, c.anchorY),
        2.0,
        Paint()..color = AppColors.ink,
      );

      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          badgeLeft,
          c.resolvedY - (tp.height + 6) / 2,
          tp.width + 10,
          tp.height + 6,
        ),
        const Radius.circular(8),
      );
      canvas.drawRRect(badgeRect, Paint()..color = AppColors.surface);
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..color = AppColors.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      tp.paint(canvas, Offset(badgeLeft + 5, badgeRect.top + 3));
    }
  }

  void _drawDashedLine(
    Canvas canvas,
    Offset start,
    Offset end,
    Paint paint, {
    double dash = 3.5,
    double gap = 2.5,
  }) {
    final dx = end.dx - start.dx;
    final total = dx.abs();
    double drawn = 0;
    while (drawn < total) {
      final segEnd = math.min(drawn + dash, total);
      canvas.drawLine(
        Offset(start.dx + drawn, start.dy),
        Offset(start.dx + segEnd, start.dy),
        paint,
      );
      drawn += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant BottlePainter oldDelegate) {
    if (oldDelegate.drinkSeed != drinkSeed ||
        oldDelegate.servingSizeMl != servingSizeMl ||
        oldDelegate.scaleMaxMl != scaleMaxMl ||
        oldDelegate.showCallouts != showCallouts ||
        oldDelegate.showScaleLabel != showScaleLabel ||
        oldDelegate.layers.length != layers.length) {
      return true;
    }
    for (int i = 0; i < layers.length; i++) {
      final a = oldDelegate.layers[i];
      final b = layers[i];
      if (a.key != b.key ||
          a.volumeMl != b.volumeMl ||
          a.isMicro != b.isMicro ||
          a.labelId != b.labelId) {
        return true;
      }
    }
    return false;
  }
}
