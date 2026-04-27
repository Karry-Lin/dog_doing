import 'dart:math';

import 'package:dog_doing/features/game/data/game_models.dart';

class MotionSnapshot {
  const MotionSnapshot({
    required this.normalizedX,
    required this.normalizedY,
  });

  final double normalizedX;
  final double normalizedY;
}

class MotionProfiles {
  const MotionProfiles();

  MotionSnapshot compute({
    required MotionType motionType,
    required double progress,
    required int seed,
  }) {
    final p = progress.clamp(0.0, 1.4);
    switch (motionType) {
      case MotionType.linear:
        return MotionSnapshot(normalizedX: 0.5, normalizedY: p);

      case MotionType.wallBounce:
        // 左右大範圍、較少週期的正弦擺盪，與「折線＋牆上反彈」的 pongBounce 在視覺上區隔。
        final h = 0x7fffffff & seed;
        final phase = (h % 19) * 0.5;
        final w = 0.38;
        // 全段約 1.2～1.4 次橫掃，避免高頻造成「在直線上抖」的錯覺
        final cycles = 1.2 + (h % 3) * 0.1;
        final x = 0.5 + sin(p * cycles * 2 * pi + phase) * w;
        return MotionSnapshot(
          normalizedX: x.clamp(0.1, 0.9),
          normalizedY: p,
        );

      case MotionType.pongBounce:
        // 2D 等速直線的牆內彈道：Y 以 p 等速向下；X 的 |dx|/|dy| = slopeH 即「第一段的斜度」
        // slopeH 太小時，在牆邊附近「橫向離開牆面」的 pixel 變化慢，體感像反彈延遲。
        final h = 0x7fffffff & seed;
        final x0 = 0.05 + (h % 900) * 0.001;
        final direction = (h & 0x200) == 0 ? 1.0 : -1.0;
        // 抬高底與變體，再以 reactionBoost 讓牆內每段佔較少墜程時間＝牆上反彈更俐落
        final baseSlope = 0.52 + (h & 0xff) * 0.0025; // 約 0.52~1.16
        final longLeg = 1.0 + (h >> 8 & 0xf) * 0.09; // 約 1.0~2.35
        const reactionBoost = 1.42;
        final slopeH = baseSlope * longLeg * reactionBoost;
        final unfolded = x0 + direction * p * slopeH;
        final x = _reflect01(unfolded);
        return MotionSnapshot(
          normalizedX: x.clamp(0.02, 0.98),
          normalizedY: p,
        );

      case MotionType.snake:
        final phase = (seed % 5) * 0.7;
        final x = sin((p * 8 * pi) + phase);
        return MotionSnapshot(
          normalizedX: (0.5 + x * 0.28).clamp(0.1, 0.9),
          normalizedY: p,
        );
      case MotionType.accel:
        final y = p * p;
        return MotionSnapshot(normalizedX: 0.5, normalizedY: y);
    }
  }

  double _reflect01(double value) {
    var t = value % 2.0;
    if (t < 0) {
      t += 2.0;
    }
    if (t <= 1.0) {
      return t;
    }
    return 2.0 - t;
  }
}
