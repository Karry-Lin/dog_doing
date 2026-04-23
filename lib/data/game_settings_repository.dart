import 'package:shared_preferences/shared_preferences.dart';

/// 遊戲相關的使用者可調設定（持久化於 [SharedPreferences]）。
class GameSettings {
  const GameSettings({
    this.enemySfxVolume = 1.0,
    this.bgmVolume = 1.0,
    this.randomSeed,
  });

  /// 0.0～1.0；影響敵人／音符生成短音效。
  final double enemySfxVolume;

  /// 0.0～1.0；影響開啟 App 後循環播放的背景音樂。
  final double bgmVolume;

  final int? randomSeed;
}

class GameSettingsRepository {
  GameSettingsRepository(this._prefs);

  final SharedPreferences _prefs;

  static const _legacySoundKey = 'game_sound_enabled';
  static const _enemyVolKey = 'game_enemy_sfx_volume';
  static const _bgmVolKey = 'game_bgm_volume';
  static const _seedKey = 'game_random_seed';

  static double _clampVol(double v) => v.clamp(0.0, 1.0);

  GameSettings load() {
    final seedStr = _prefs.getString(_seedKey);
    int? seed;
    if (seedStr != null && seedStr.trim().isNotEmpty) {
      seed = int.tryParse(seedStr.trim());
    }

    double enemyVol;
    if (_prefs.containsKey(_enemyVolKey)) {
      enemyVol = _clampVol(_prefs.getDouble(_enemyVolKey) ?? 1.0);
    } else if (_prefs.containsKey(_legacySoundKey)) {
      enemyVol = (_prefs.getBool(_legacySoundKey) ?? true) ? 1.0 : 0.0;
    } else {
      enemyVol = 1.0;
    }

    final bgmVol = _prefs.containsKey(_bgmVolKey)
        ? _clampVol(_prefs.getDouble(_bgmVolKey) ?? 1.0)
        : 1.0;

    return GameSettings(
      enemySfxVolume: enemyVol,
      bgmVolume: bgmVol,
      randomSeed: seed,
    );
  }

  Future<void> save(GameSettings settings) async {
    await _prefs.setDouble(_enemyVolKey, _clampVol(settings.enemySfxVolume));
    await _prefs.setDouble(_bgmVolKey, _clampVol(settings.bgmVolume));
    if (settings.randomSeed == null) {
      await _prefs.remove(_seedKey);
    } else {
      await _prefs.setString(_seedKey, '${settings.randomSeed}');
    }
  }
}
