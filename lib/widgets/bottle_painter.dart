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

  static const Color _solidBrown = Color(0xFF7A5A48);

  @override
  void paint(Canvas canvas, Size size) {
    final safeScale = scaleMaxMl > 0 ? scaleMaxMl : servingSizeMl;
    final leftPad = showScaleLabel ? 42.0 : 8.0;
    final rightPad = showCallouts ? math.max(118.0, size.width * 0.44) : 8.0;
    final availW = math.max(54.0, size.width - leftPad - rightPad);
    final bottleW = showCallouts ? math.min(availW, 118.0) : availW;
    final bottleLeft = showCallouts
        ? leftPad + math.max(0.0, (availW - bottleW) * 0.35)
        : leftPad + (availW - bottleW) / 2.0;
    final bottleRight = bottleLeft + bottleW;
    final centerX = bottleLeft + bottleW / 2.0;

    final capW = bottleW * 0.34;
    final capH = math.max(12.0, bottleW * 0.14);
    const topPad = 6.0;
    const bottomPad = 8.0;
    const ringH = 4.0;
    final neckBottomY = topPad + capH + ringH;
    final shoulderH = math.max(18.0, bottleW * 0.24);
    final bodyTopY = neckBottomY + shoulderH;
    final bodyBottomY = size.height - bottomPad;
    final bodyH = math.max(40.0, bodyBottomY - bodyTopY);
    const cornerR = 10.0;

    // Path siluet botol lurus tanpa lekukan (gaya Teh Pucuk Harum)
    final bodyPath = _buildBottlePath(
      centerX: centerX,
      left: bottleLeft,
      right: bottleRight,
      neckHalfW: capW * 0.47,
      neckBottomY: neckBottomY,
      shoulderY: bodyTopY,
      bottomY: bodyBottomY,
      cornerR: cornerR,
    );

    // Latar bening di dalam botol
    canvas.drawPath(
      bodyPath,
      Paint()..color = AppColors.surface.withValues(alpha: 0.45),
    );

    // Klip isi ke dalam botol
    canvas.save();
    canvas.clipPath(bodyPath);

    double cursorY = bodyBottomY;
    final callouts = <_CalloutEntry>[];

    final dividerPaint = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    for (final layer in layers) {
      if (cursorY <= bodyTopY) break;

      final rawPx = (layer.volumeMl / safeScale) * bodyH;
      final drawPx = layer.isMicro ? 2.5 : rawPx.clamp(0.0, cursorY - bodyTopY);

      if (drawPx <= 0.1) continue;

      final topY = math.max(bodyTopY, cursorY - drawPx);
      final rect = Rect.fromLTRB(bottleLeft, topY, bottleRight, cursorY);

      _drawMaterialLayer(canvas, rect, layer);

      // Garis batas horizontal hitam tegas antar lapisan
      canvas.drawLine(
        Offset(bottleLeft, topY),
        Offset(bottleRight, topY),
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

    // Pantulan kaca plastik PET tipis paling atas (menyatukan seluruh lapisan)
    final leftGlare = Rect.fromLTWH(
      bottleLeft + bottleW * 0.10,
      neckBottomY + 8,
      math.max(3.5, bottleW * 0.065),
      bodyH + shoulderH,
    );
    canvas.drawRect(
      leftGlare,
      Paint()..color = Colors.white.withValues(alpha: 0.30),
    );

    final rightGlare = Rect.fromLTWH(
      bottleRight - bottleW * 0.13,
      neckBottomY + 14,
      math.max(2.0, bottleW * 0.03),
      bodyH + shoulderH,
    );
    canvas.drawRect(
      rightGlare,
      Paint()..color = Colors.white.withValues(alpha: 0.22),
    );

    canvas.restore();

    // Garis putus-putus kapasitas takaran saji (mL)
    final servingRatio = (servingSizeMl / safeScale).clamp(0.0, 1.0);
    final servingY = bodyBottomY - (servingRatio * bodyH);
    _drawDashedLine(
      canvas,
      Offset(bottleLeft - (showScaleLabel ? 4 : 0), servingY),
      Offset(bottleRight + 2, servingY),
      Paint()
        ..color = AppColors.ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.0,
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
        Offset(bottleLeft - tp.width - 6, servingY - tp.height / 2),
      );
    }

    // Border luar botol hitam tegas
    canvas.drawPath(
      bodyPath,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = showCallouts ? 2.4 : 2.0
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );

    // Tutup botol & cincin leher hitam solid
    final capRect = RRect.fromRectAndCorners(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH / 2),
        width: capW,
        height: capH,
      ),
      topLeft: const Radius.circular(3.5),
      topRight: const Radius.circular(3.5),
      bottomLeft: const Radius.circular(1.5),
      bottomRight: const Radius.circular(1.5),
    );
    canvas.drawRRect(capRect, Paint()..color = AppColors.ink);

    final ringRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(centerX, topPad + capH + ringH / 2),
        width: capW * 1.12,
        height: ringH,
      ),
      const Radius.circular(2),
    );
    canvas.drawRRect(ringRect, Paint()..color = AppColors.ink);

    // Render callout leader line anti-tumpuk untuk lapisan mikro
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
        neckBottomY + (shoulderY - neckBottomY) * 0.45,
        left,
        shoulderY - (shoulderY - neckBottomY) * 0.45,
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
        shoulderY - (shoulderY - neckBottomY) * 0.45,
        neckRight,
        neckBottomY + (shoulderY - neckBottomY) * 0.45,
        neckRight,
        neckBottomY,
      )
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
              colors: [Color(0xFFDCE5EE), Color(0xFFB8C7D6)],
            ).createShader(rect),
        );
        if (rect.height >= 4) {
          final crystalPaint = Paint()
            ..color = Colors.white.withValues(alpha: 0.72);
          final count = math.min(28, (rect.width * rect.height / 36).round());
          for (int i = 0; i < count; i++) {
            final cx = rect.left + rand.nextDouble() * rect.width;
            final cy = rect.top + rand.nextDouble() * rect.height;
            canvas.save();
            canvas.translate(cx, cy);
            canvas.rotate((rand.nextDouble() - 0.5) * 0.8);
            canvas.drawRect(
              const Rect.fromLTWH(-1.2, -1.2, 2.4, 2.4),
              crystalPaint,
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
              colors: [Color(0xFFF5EEDB), Color(0xFFE4D5B7)],
            ).createShader(rect),
        );
        // Tekstur butiran kristal pasir berfaset
        final count = math.min(180, (rect.width * rect.height / 16).round());
        for (int i = 0; i < count; i++) {
          final cx = rect.left + 1 + rand.nextDouble() * (rect.width - 2);
          final cy = rect.top + 1 + rand.nextDouble() * (rect.height - 2);
          final r = 0.8 + rand.nextDouble() * 1.15;
          final bright = i % 3 == 0;
          final grainPaint = Paint()
            ..color = bright
                ? Colors.white.withValues(alpha: 0.85)
                : const Color(0xFFBBA37E).withValues(alpha: 0.45);
          final diamond = Path()
            ..moveTo(cx, cy - r)
            ..lineTo(cx + r * 0.9, cy)
            ..lineTo(cx, cy + r)
            ..lineTo(cx - r * 0.9, cy)
            ..close();
          canvas.drawPath(diamond, grainPaint);
        }
        // Bayangan silinder tipis sisi kiri-kanan
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              colors: [
                AppColors.ink.withValues(alpha: 0.08),
                Colors.transparent,
                AppColors.ink.withValues(alpha: 0.10),
              ],
              stops: const [0.0, 0.5, 1.0],
            ).createShader(rect),
        );
        break;

      case BottleLayerKey.explicitSolid:
        canvas.drawRect(
          rect,
          Paint()..color = _solidBrown.withValues(alpha: 0.88),
        );
        final dotPaint = Paint()
          ..color = const Color(0xFF4A352A).withValues(alpha: 0.45);
        final count = math.min(70, (rect.width * rect.height / 20).round());
        for (int i = 0; i < count; i++) {
          final cx = rect.left + rand.nextDouble() * rect.width;
          final cy = rect.top + rand.nextDouble() * rect.height;
          canvas.drawCircle(Offset(cx, cy), 0.9, dotPaint);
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
                const Color(0xFFE3F2FD).withValues(alpha: 0.72),
                const Color(0xFFB9DDFB).withValues(alpha: 0.78),
              ],
            ).createShader(rect),
        );
        // Meniscus halus di permukaan atas air
        canvas.drawLine(
          Offset(rect.left, rect.top + 2.5),
          Offset(rect.right, rect.top + 2.5),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..strokeWidth = 1.5,
        );
        // Gelembung mikro halus
        final bubblePaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        final count = math.min(18, (rect.height / 9).round());
        for (int i = 0; i < count; i++) {
          final cx =
              rect.left + 8 + rand.nextDouble() * math.max(10, rect.width - 16);
          final cy =
              rect.top + 6 + rand.nextDouble() * math.max(4, rect.height - 10);
          canvas.drawCircle(
            Offset(cx, cy),
            1.2 + rand.nextDouble() * 1.4,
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
              colors: [Color(0xFFF8DC88), Color(0xFFE3B847)],
            ).createShader(rect),
        );
        if (rect.height >= 4) {
          final dropPaint = Paint()
            ..color = const Color(0xFFFFF5CC).withValues(alpha: 0.65);
          final count = math.min(14, (rect.width / 8).round());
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

    // Dorong ke bawah bila berhimpitan
    for (int i = 1; i < callouts.length; i++) {
      if (callouts[i].resolvedY - callouts[i - 1].resolvedY < minGap) {
        callouts[i].resolvedY = callouts[i - 1].resolvedY + minGap;
      }
    }
    // Jaga batas bawah & dorong balik ke atas bila melewati alas botol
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
      ..color = AppColors.ink.withValues(alpha: 0.72)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final badgeLeft = bottleRight + 16.0;
    final maxBadgeTextW = math.max(48.0, maxRightX - badgeLeft - 12.0);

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
        ..lineTo(bottleRight + 7, c.anchorY)
        ..lineTo(badgeLeft, c.resolvedY);
      canvas.drawPath(path, leaderPaint);
      canvas.drawCircle(
        Offset(bottleRight, c.anchorY),
        2.1,
        Paint()..color = AppColors.ink,
      );

      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          badgeLeft,
          c.resolvedY - (tp.height + 6) / 2,
          tp.width + 10,
          tp.height + 6,
        ),
        const Radius.circular(6),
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
          a.isMicro != b.isMicro) {
        return true;
      }
    }
    return false;
  }
}
