import 'package:flutter/foundation.dart';

/// 單次遊戲的排行榜條目。
@immutable
class LeaderboardEntry {
  const LeaderboardEntry({
    required this.id,
    required this.survivalMs,
    required this.playMs,
    required this.playedAt,
    this.killCount = 0,
    this.guardHitCount = 0,
  });

  final String id;
  /// 遊戲內存活時間（與局內計時一致）。
  final int survivalMs;
  /// 從本局開場到遊戲結束的實際遊玩時間（牆上時鐘，毫秒）。
  final int playMs;
  final DateTime playedAt;
  /// 本局成功擊中攻擊音符次數。
  final int killCount;
  /// 本局成功擊中防禦音符次數。
  final int guardHitCount;

  Map<String, Object> toJson() {
    return {
      'id': id,
      'survivalMs': survivalMs,
      'playMs': playMs,
      'playedAt': playedAt.toIso8601String(),
      'killCount': killCount,
      'guardHitCount': guardHitCount,
    };
  }

  static LeaderboardEntry? fromJson(Map<String, Object?>? map) {
    if (map == null) {
      return null;
    }
    final id = map['id'] as String?;
    final survivalRaw = map['survivalMs'];
    final playRaw = map['playMs'];
    int? survival;
    int? play;
    if (survivalRaw is int) {
      survival = survivalRaw;
    } else if (survivalRaw is num) {
      survival = survivalRaw.toInt();
    }
    if (playRaw is int) {
      play = playRaw;
    } else if (playRaw is num) {
      play = playRaw.toInt();
    }
    final at = map['playedAt'] as String?;
    if (id == null || survival == null || play == null || at == null) {
      return null;
    }
    final killRaw = map['killCount'];
    final guardRaw = map['guardHitCount'];
    var kills = 0;
    var guards = 0;
    if (killRaw is int) {
      kills = killRaw;
    } else if (killRaw is num) {
      kills = killRaw.toInt();
    }
    if (guardRaw is int) {
      guards = guardRaw;
    } else if (guardRaw is num) {
      guards = guardRaw.toInt();
    }
    return LeaderboardEntry(
      id: id,
      survivalMs: survival,
      playMs: play,
      playedAt: DateTime.tryParse(at) ?? DateTime.fromMillisecondsSinceEpoch(0),
      killCount: kills,
      guardHitCount: guards,
    );
  }
}

String formatDurationMs(int ms) {
  if (ms < 0) {
    ms = 0;
  }
  final s = (ms / 1000.0);
  if (s < 60) {
    return '${s.toStringAsFixed(1)} 秒';
  }
  final totalSec = (ms / 1000).floor();
  final m = totalSec ~/ 60;
  final r = totalSec % 60;
  return '$m 分 ${r.toString().padLeft(2, '0')} 秒';
}
