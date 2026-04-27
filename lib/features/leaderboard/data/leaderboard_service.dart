import 'dart:convert';

import 'package:dog_doing/features/leaderboard/data/leaderboard_entry.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _prefsKey = 'leaderboard_v1';

/// 本機榜單保留筆數（依存活時間取前 N 名，不分遊戲模式）。
const int kLeaderboardMaxEntries = 10;

class LeaderboardService {
  LeaderboardService(this._prefs);

  final SharedPreferences _prefs;
  static final ValueNotifier<int> _revision = ValueNotifier<int>(0);

  static ValueListenable<int> get revision => _revision;

  List<LeaderboardEntry> getEntriesSync() {
    final raw = _prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) {
      return const [];
    }
    try {
      final list = (jsonDecode(raw) as List<dynamic>)
          .map(
            (e) => e is Map
                ? LeaderboardEntry.fromJson(Map<String, Object?>.from(e))
                : null,
          )
          .whereType<LeaderboardEntry>()
          .toList();
      list.sort((a, b) {
        if (a.survivalMs != b.survivalMs) {
          return b.survivalMs.compareTo(a.survivalMs);
        }
        return b.playedAt.compareTo(a.playedAt);
      });
      return list;
    } catch (_) {
      return const [];
    }
  }

  Future<void> addEntry({
    required int survivalMs,
    required int playMs,
    int killCount = 0,
    int guardHitCount = 0,
  }) async {
    final list = getEntriesSync().toList();
    list.add(
      LeaderboardEntry(
        id: '${DateTime.now().microsecondsSinceEpoch}',
        survivalMs: survivalMs,
        playMs: playMs,
        playedAt: DateTime.now().toUtc(),
        killCount: killCount,
        guardHitCount: guardHitCount,
      ),
    );
    list.sort((a, b) {
      if (a.survivalMs != b.survivalMs) {
        return b.survivalMs.compareTo(a.survivalMs);
      }
      return b.playedAt.compareTo(a.playedAt);
    });
    while (list.length > kLeaderboardMaxEntries) {
      list.removeLast();
    }
    final out = list.map((e) => e.toJson()).toList();
    await _prefs.setString(_prefsKey, jsonEncode(out));
    _revision.value++;
  }

  /// 刪除本機儲存的全部排行紀錄（設定「清空排行榜」與測試用）。
  Future<void> clearAll() async {
    await _prefs.remove(_prefsKey);
    _revision.value++;
  }
}

Future<LeaderboardService> openLeaderboardService() async {
  final prefs = await SharedPreferences.getInstance();
  return LeaderboardService(prefs);
}
