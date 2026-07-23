import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// App-wide background: a soft diagonal wash of the logo's colours
/// (coral → pink → purple) over a neutral base. The wash is stronger in light
/// mode and subtle over the dark base in dark mode, so frosted-glass cards and
/// text stay legible. Every screen wraps its content in this.
class GradientBackground extends StatelessWidget {
  const GradientBackground({
    super.key,
    required this.child,
    this.glowHeight = 150, // kept for API compatibility (unused)
  });

  final Widget child;
  final double glowHeight;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? AppColors.darkBg : AppColors.lightBg;

    // Overall wash strength: bolder in light, gentle over the dark base.
    final a = isDark ? 0.30 : 0.58;

    return DecoratedBox(
      decoration: BoxDecoration(color: base),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.logoCoral.withValues(alpha: a),
              AppColors.logoPink.withValues(alpha: a * 0.9),
              AppColors.logoPurple.withValues(alpha: a),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
        child: child,
      ),
    );
  }
}
