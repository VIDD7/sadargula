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

  static const Color _glassOutline = Color(0xFF2E3846);

  /// Menentukan warna serbuk padat eksplisit secara adaptif sesuai nama bahannya.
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
    return const Color(0xFF755240); // Kakao / cokelat / default
  }

  @override
  void paint(Canvas canvas, Size size) {
    final safeScale = scaleMaxMl > 0 ? scaleMaxMl : servingSizeMl;
    final leftPad = showScaleLabel ? 46.0 : 8.0;
    final rightPad = showCallouts ? math.max(114.0, size.width * 0.42) : 8.0;
    final availW = math.max(52.0, size.width - leftPad - rightPad);

    // Proporsi botol PET ramping & elegan (tidak melebar seperti toples)
    final bottleW = showCallouts
        ? math.min(availW, 78.0)
        : math.min(availW, 74.0);
    final bottleLeft = showCallouts
        ? leftPad + math.max(0.0, (availW - bottleW) * 0.42)
        : leftPad + (availW - bottleW) / 2.0;
    final bottleRight = bottleLeft + bottleW;
    final centerX = bottleLeft + bottleW / 2.0;

    final capW = bottleW * 0.36;
    final capH = math.max(11.0, bottleW * 0.16);
    const topPad = 4.0;
    const bottomPad = 14.0;
    const ringH = 3.5;
    final neckBottomY = topPad + capH + ringH;
    final shoulderH = math.max(20.0, bottleW * 0.30);
    final bodyTopY = neckBottomY + shoulderH;
    final bodyBottomY = size.height - bottomPad;
    final bodyH = math.max(48.0, bodyBottomY - bodyTopY);
    const cornerR = 11.0;

    // Bayangan elips lembut di bawah alas botol agar terasa tiga dimensi
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(centerX, bodyBottomY + 4.5),
        width: bottleW * 0.86,
        height: 7.5,
      ),
      Paint()..color = _glassOutline.withValues(alpha: 0.10),
    );

    final bodyPath = _buildBottlePath(
      centerX: centerX,
      left: bottleLeft,
      right: bottleRight,
      neckHalfW: capW * 0.46,
      neckBottomY: neckBottomY,
      shoulderY: bodyTopY,
      bottomY: bodyBottomY,
      cornerR: cornerR,
    );

    // Efek kaca plastik PET bening dengan gradasi silinder lembut
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFEFF4F8).withValues(alpha: 0.72),
            Colors.white.withValues(alpha: 0.88),
            const Color(0xFFE7EEF4).withValues(alpha: 0.65),
          ],
          stops: const [0.0, 0.48, 1.0],
        ).createShader(
          Rect.fromLTRB(bottleLeft, neckBottomY, bottleRight, bodyBottomY),
        ),
    );

    canvas.save();
    canvas.clipPath(bodyPath);

    double cursorY = bodyBottomY;
    final callouts = <_CalloutEntry>[];

    final dividerPaint = Paint()
      ..color = _glassOutline.withValues(alpha: 0.22)
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    for (final layer in layers) {
      if (cursorY <= bodyTopY) break;

      final rawPx = (layer.volumeMl / safeScale) * bodyH;
      final drawPx = layer.isMicro ? 3.0 : rawPx.clamp(0.0, cursorY - bodyTopY);
      if (drawPx <= 0.1) continue;

      final topY = math.max(bodyTopY, cursorY - drawPx);
      final rect = Rect.fromLTRB(bottleLeft, topY, bottleRight, cursorY);

      _drawMaterialLayer(canvas, rect, layer);

      if (layer.key != BottleLayerKey.sugar) {
        canvas.drawLine(
          Offset(bottleLeft, topY),
          Offset(bottleRight, topY),
          dividerPaint,
        );
      }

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

    // Kilau pantulan vertikal kaca plastik PET (kiri & kanan)
    final leftGlare = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        bottleLeft + bottleW * 0.10,
        neckBottomY + 12,
        math.max(3.0, bottleW * 0.08),
        bodyH + shoulderH - 18,
      ),
      const Radius.circular(4),
    );
    canvas.drawRRect(
      leftGlare,
      Paint()..color = Colors.white.withValues(alpha: 0.44),
    );

    final rightGlare = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        bottleRight - bottleW * 0.14,
        neckBottomY + 18,
        math.max(1.8, bottleW * 0.035),
        bodyH + shoulderH - 28,
      ),
      const Radius.circular(3),
    );
    canvas.drawRRect(
      rightGlare,
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );

    canvas.restore();

    // Garis takaran saji (mL) tipis & rapi
    final servingRatio = (servingSizeMl / safeScale).clamp(0.0, 1.0);
    final servingY = bodyBottomY - (servingRatio * bodyH);
    _drawDashedLine(
      canvas,
      Offset(bottleLeft - (showScaleLabel ? 4 : 0), servingY),
      Offset(bottleRight + 2, servingY),
      Paint()
        ..color = _glassOutline.withValues(alpha: 0.35)
        ..strokeWidth = 0.9,
    );

    if (showScaleLabel) {
      final labelText = '${servingSizeMl.toStringAsFixed(0)} mL';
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

    // Garis tepi botol PET ramping dan bersih
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = _glassOutline.withValues(alpha: 0.82)
        ..strokeWidth = showCallouts ? 1.6 : 1.4
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    // Tutup botol dengan garis ulir halus
    final capRect = RRect.fromRectAndCorners(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH / 2),
        width: capW,
        height: capH,
      ),
      topLeft: const Radius.circular(4),
      topRight: const Radius.circular(4),
      bottomLeft: const Radius.circular(1.5),
      bottomRight: const Radius.circular(1.5),
    );
    canvas.drawRRect(capRect, Paint()..color = const Color(0xFF232B36));

    // Ulir tipis pada tutup botol
    final ribPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..strokeWidth = 0.9;
    for (int i = 1; i <= 3; i++) {
      final rx = capRect.left + (capW / 4) * i;
      canvas.drawLine(
        Offset(rx, capRect.top + 2.5),
        Offset(rx, capRect.bottom - 2.0),
        ribPaint,
      );
    }

    final ringRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH + ringH / 2),
        width: capW * 1.12,
        height: ringH,
      ),
      const Radius.circular(2),
    );
    canvas.drawRRect(ringRect, Paint()..color = const Color(0xFF333D4B));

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
      ..cubicTo(
        neckLeft,
        neckBottomY + (shoulderY - neckBottomY) * 0.52,
        left,
        shoulderY - (shoulderY - neckBottomY) * 0.42,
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
        shoulderY - (shoulderY - neckBottomY) * 0.42,
        neckRight,
        neckBottomY + (shoulderY - neckBottomY) * 0.52,
        neckRight,
        neckBottomY,
      )
      ..close();
  }

  /// Membuat permukaan atas sedikit bergunduk alami untuk bahan butiran (gula pasir).
  Path _buildMoundedPath(Rect rect, double moundHeight) {
    final wave = math.min(moundHeight, math.max(1.5, rect.height * 0.22));
    return Path()
      ..moveTo(rect.left, rect.bottom)
      ..lineTo(rect.left, rect.top + wave * 0.5)
      ..quadraticBezierTo(
        rect.left + rect.width * 0.28,
        rect.top - wave * 0.65,
        rect.left + rect.width * 0.52,
        rect.top + wave * 0.15,
      )
      ..quadraticBezierTo(
        rect.left + rect.width * 0.78,
        rect.top + wave * 0.85,
        rect.right,
        rect.top + wave * 0.25,
      )
      ..lineTo(rect.right, rect.bottom)
      ..close();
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
              colors: [Color(0xFFE2EBF4), Color(0xFFBDCAD8)],
            ).createShader(rect),
        );
        if (rect.height >= 3) {
          final crystalPaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.82);
          final count = math.min(26, (rect.width * rect.height / 28).round());
          for (int i = 0; i < count; i++) {
            final cx = rect.left + rand.nextDouble() * rect.width;
            final cy = rect.top + rand.nextDouble() * rect.height;
            canvas.save();
            canvas.translate(cx, cy);
            canvas.rotate((rand.nextDouble() - 0.5) * 0.7);
            canvas.drawRect(
              const Rect.fromLTWH(-1.1, -1.1, 2.2, 2.2),
              crystalPaint,
            );
            canvas.restore();
          }
        }
        break;

      case BottleLayerKey.sugar:
        final sugarPath = _buildMoundedPath(rect, 4.0);
        canvas.drawPath(
          sugarPath,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFAF6EC), Color(0xFFEADCC2)],
            ).createShader(rect),
        );

        // Tekstur butiran kristal gula pasir putih & keemasan halus
        canvas.save();
        canvas.clipPath(sugarPath);
        final count = math.min(220, (rect.width * rect.height / 11).round());
        for (int i = 0; i < count; i++) {
          final cx = rect.left + 1 + rand.nextDouble() * (rect.width - 2);
          final cy = rect.top - 2 + rand.nextDouble() * (rect.height + 2);
          final r = 0.75 + rand.nextDouble() * 1.1;
          final tone = i % 4;
          final Color grainColor;
          if (tone == 0 || tone == 1) {
            grainColor = Colors.white.withValues(alpha: 0.90);
          } else if (tone == 2) {
            grainColor = const Color(0xFFCBB48C).withValues(alpha: 0.50);
          } else {
            grainColor = const Color(0xFFA9916B).withValues(alpha: 0.34);
          }
          final crystal = Path()
            ..moveTo(cx, cy - r)
            ..lineTo(cx + r * 0.85, cy)
            ..lineTo(cx, cy + r)
            ..lineTo(cx - r * 0.85, cy)
            ..close();
          canvas.drawPath(crystal, Paint()..color = grainColor);
        }

        // Kedalaman silinder di sisi kiri-kanan tumpukan gula
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                const Color(0xFF6B5A3E).withValues(alpha: 0.14),
                Colors.transparent,
                const Color(0xFF6B5A3E).withValues(alpha: 0.16),
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(rect),
        );
        canvas.restore();

        // Garis tipis lembut mengikuti kontur gundukan atas gula
        canvas.drawPath(
          sugarPath,
          Paint()
            ..color = const Color(0xFFA89474).withValues(alpha: 0.45)
            ..strokeWidth = 0.85
            ..style = PaintingStyle.stroke,
        );
        break;

      case BottleLayerKey.explicitSolid:
        final baseColor = solidColorForLabel(layer.labelId);
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                baseColor.withValues(alpha: 0.86),
                baseColor.withValues(alpha: 0.98),
              ],
            ).createShader(rect),
        );
        final dotPaint = Paint()..color = Colors.black.withValues(alpha: 0.22);
        final lightDot = Paint()..color = Colors.white.withValues(alpha: 0.20);
        final count = math.min(80, (rect.width * rect.height / 16).round());
        for (int i = 0; i < count; i++) {
          final cx = rect.left + rand.nextDouble() * rect.width;
          final cy = rect.top + rand.nextDouble() * rect.height;
          canvas.drawCircle(
            Offset(cx, cy),
            0.85,
            i.isEven ? dotPaint : lightDot,
          );
        }
        break;

      case BottleLayerKey.waterEst:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFE0F2FE).withValues(alpha: 0.65),
                const Color(0xFFBAE0FD).withValues(alpha: 0.78),
              ],
            ).createShader(rect),
        );
        // Lengkungan meniscus cekung halus di permukaan air
        final meniscus = Path()
          ..moveTo(rect.left, rect.top + 0.5)
          ..quadraticBezierTo(
            rect.center.dx,
            rect.top + 4.5,
            rect.right,
            rect.top + 0.5,
          );
        canvas.drawPath(
          meniscus,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.72)
            ..strokeWidth = 1.4
            ..style = PaintingStyle.stroke,
        );
        // Gelembung mikro halus
        final bubblePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.58)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        final count = math.min(18, (rect.height / 9).round());
        for (int i = 0; i < count; i++) {
          final cx =
              rect.left + 7 + rand.nextDouble() * math.max(8, rect.width - 14);
          final cy =
              rect.top + 6 + rand.nextDouble() * math.max(4, rect.height - 10);
          canvas.drawCircle(
            Offset(cx, cy),
            1.1 + rand.nextDouble() * 1.3,
            bubblePaint,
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
              colors: [Color(0xFFFDE68A), Color(0xFFEAB308)],
            ).createShader(rect),
        );
        if (rect.height >= 3) {
          final dropPaint = Paint()
            ..color = const Color(0xFFFFFBEB).withValues(alpha: 0.72);
          final count = math.min(14, (rect.width / 7).round());
          for (int i = 0; i < count; i++) {
            final cx =
                rect.left +
                5 +
                rand.nextDouble() * math.max(4, rect.width - 10);
            final cy =
                rect.bottom -
                1.5 -
                rand.nextDouble() * math.min(3.5, rect.height - 2);
            canvas.drawCircle(Offset(cx, cy), 1.1, dropPaint);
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
      ..color = _glassOutline.withValues(alpha: 0.55)
      ..strokeWidth = 0.9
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
        Paint()..color = _glassOutline,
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
          ..color = const Color(0xFFE2E6EE)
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
    double dash = 4,
    double gap = 3,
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
