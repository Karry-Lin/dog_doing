import 'dart:async';

import 'package:audioplayers/audioplayers.dart';

abstract class SpawnSfxPlayer {
  Future<void> play(String assetPath);

  /// 停止所有進行中的生成音效（例如遊戲結束離開頁面時）。
  Future<void> stopAll();
}

/// 關閉生成音效時使用，不建立 [AudioPlayer]。
class NoOpSpawnSfxPlayer implements SpawnSfxPlayer {
  @override
  Future<void> play(String assetPath) async {}

  @override
  Future<void> stopAll() async {}
}

class AudioPlayerSpawnSfxPlayer implements SpawnSfxPlayer {
  AudioPlayerSpawnSfxPlayer({this.volume = 1.0});

  /// 0.0～1.0，與首頁「敵人音效」音量一致。
  final double volume;

  final List<AudioPlayer> _active = [];

  @override
  Future<void> play(String assetPath) async {
    final assetSource = assetPath.replaceFirst('assets/', '');
    final player = AudioPlayer();
    _active.add(player);
    try {
      // 原生 MediaPlayer 預設 release 會在 stop 時釋放資源；stop 模式較適合短音效重複觸發。
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.play(AssetSource(assetSource));
      player.onPlayerComplete.listen((_) async {
        _active.remove(player);
        try {
          await player.dispose();
        } catch (_) {}
      });
    } catch (_) {
      _active.remove(player);
      try {
        await player.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<void> stopAll() async {
    final snapshot = List<AudioPlayer>.from(_active);
    _active.clear();
    for (final player in snapshot) {
      unawaited(_stopAndDispose(player));
    }
  }
}

Future<void> _stopAndDispose(AudioPlayer player) async {
  try {
    await player.stop();
  } catch (_) {}
  try {
    await player.dispose();
  } catch (_) {}
}
