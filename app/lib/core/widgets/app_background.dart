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
  const AppBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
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
          const Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _AmbientTopGlowPainter(),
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
  const _AmbientTopGlowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    // 1. Pendaran utama Biru-Teal di area kiri-atas / tengah-atas
    final tealCenter = Offset(w * 0.24, h * 0.11);
    final tealRadius = math.min(w * 0.82, h * 0.44);
    final tealPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x54189A94),
          Color(0x28106366),
          Color(0x00080B0D),
        ],
        stops: [0.0, 0.48, 1.0],
      ).createShader(Rect.fromCircle(center: tealCenter, radius: tealRadius));
    canvas.drawCircle(tealCenter, tealRadius, tealPaint);

    // 2. Pendaran sekunder Deep Ocean-Indigo di kanan-atas untuk kedalaman dual-tone
    final indigoCenter = Offset(w * 0.86, h * 0.04);
    final indigoRadius = math.min(w * 0.74, h * 0.40);
    final indigoPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x4C1D4E89),
          Color(0x22133058),
          Color(0x00080B0D),
        ],
        stops: [0.0, 0.50, 1.0],
      ).createShader(
          Rect.fromCircle(center: indigoCenter, radius: indigoRadius));
    canvas.drawCircle(indigoCenter, indigoRadius, indigoPaint);

    // 3. Sorotan lembut Aqua-Mint tipis di tepi paling atas kiri
    final aquaCenter = Offset(w * 0.12, -h * 0.02);
    final aquaRadius = math.min(w * 0.56, h * 0.30);
    final aquaPaint = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x366CE6DB),
          Color(0x142A8E89),
          Color(0x00080B0D),
        ],
        stops: [0.0, 0.46, 1.0],
      ).createShader(Rect.fromCircle(center: aquaCenter, radius: aquaRadius));
    canvas.drawCircle(aquaCenter, aquaRadius, aquaPaint);
  }

  @override
  bool shouldRepaint(covariant _AmbientTopGlowPainter oldDelegate) => false;
}

