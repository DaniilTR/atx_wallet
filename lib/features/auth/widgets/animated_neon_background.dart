import 'package:flutter/material.dart';

class AnimatedNeonBackground extends StatelessWidget {
  const AnimatedNeonBackground({this.isDark = true, super.key});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    // Статичный фон без AnimationController: контроллер с repeat() (40s)
    // перерисовывал неизменный контент каждый кадр вхолостую.
    return SizedBox.expand(
      child: Stack(
        children: [
          // Градиентный фон как база
          _GradientBackdrop(isDark: isDark),
          // Лёгкий вуаль, чтобы контент читался
          Container(
            color: isDark
                ? Colors.black.withValues(alpha: 0.15)
                : Colors.white.withValues(alpha: 0.65),
          ),
        ],
      ),
    );
  }
}

class _GradientBackdrop extends StatelessWidget {
  const _GradientBackdrop({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF14191E), Color(0xFF14191E), Color(0xFF14191E)]
              : const [Color(0xFFF6F9FF), Color(0xFFE0E7F3), Color(0xFFDDE5FF)],
        ),
      ),
    );
  }
}
