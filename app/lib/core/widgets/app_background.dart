import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Widget pembungkus semua layar.
/// Scaffold di atasnya harus [scaffoldBackgroundColor: Colors.transparent].
///
/// Latar gelap pekat ([AppColors.bg]) dengan pendaran ambient lembut di area atas
/// bergaya YouTube Music (biru-teal & ocean indigo) yang meluruh mulus ke gelap
/// solid di bagian tengah-bawah layar.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.glowOpacity = 1.0,
  });

  final Widget child;
  final double glowOpacity;

  @override
  Widget build(BuildContext context) {
    final clampedOpacity = glowOpacity.clamp(0.0, 1.0);
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.42, 1.0],
          colors: [
            AppColors.bg,
            AppColors.glowMid,
            AppColors.glowEnd,
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (clampedOpacity > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _AmbientTopGlowPainter(opacity: clampedOpacity),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Painter pendaran ambient multi-radial lembut di bagian atas layar
/// yang serasi dengan palet Biru-Teal Droptix dan luruh ke gelap pekat di bawah.
class _AmbientTopGlowPainter extends CustomPainter {
  const _AmbientTopGlowPainter({this.opacity = 1.0});

  final double opacity;

  Color _scaled(int alpha, int rgb) {
    final a = (alpha * opacity).round().clamp(0, 255);
    return Color((a << 24) | (rgb & 0x00FFFFFF));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || opacity <= 0) return;

    final w = size.width;
    final h = size.height;

    // 1. Pendaran utama Biru-Teal di area kiri-atas / tengah-atas
    final tealCenter = Offset(w * 0.24, h * 0.11);
    final tealRadius = math.min(w * 0.82, h * 0.44);
    final tealPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _scaled(0x54, 0x189A94),
          _scaled(0x28, 0x106366),
          const Color(0x00080B0D),
        ],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: tealCenter, radius: tealRadius));
    canvas.drawCircle(tealCenter, tealRadius, tealPaint);

    // 2. Pendaran sekunder Deep Ocean-Indigo di kanan-atas untuk kedalaman dual-tone
    final indigoCenter = Offset(w * 0.86, h * 0.04);
    final indigoRadius = math.min(w * 0.74, h * 0.40);
    final indigoPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _scaled(0x4C, 0x1D4E89),
          _scaled(0x22, 0x133058),
          const Color(0x00080B0D),
        ],
        stops: const [0.0, 0.50, 1.0],
      ).createShader(
          Rect.fromCircle(center: indigoCenter, radius: indigoRadius));
    canvas.drawCircle(indigoCenter, indigoRadius, indigoPaint);

    // 3. Sorotan lembut Aqua-Mint tipis di tepi paling atas kiri
    final aquaCenter = Offset(w * 0.12, -h * 0.02);
    final aquaRadius = math.min(w * 0.56, h * 0.30);
    final aquaPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          _scaled(0x36, 0x6CE6DB),
          _scaled(0x14, 0x2A8E89),
          const Color(0x00080B0D),
        ],
        stops: const [0.0, 0.46, 1.0],
      ).createShader(Rect.fromCircle(center: aquaCenter, radius: aquaRadius));
    canvas.drawCircle(aquaCenter, aquaRadius, aquaPaint);
  }

  @override
  bool shouldRepaint(covariant _AmbientTopGlowPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

