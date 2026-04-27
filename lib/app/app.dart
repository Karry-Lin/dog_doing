import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:dog_doing/core/data/game_settings_repository.dart';
import 'package:dog_doing/features/home/presentation/home_page.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
import 'package:flutter/material.dart';

/// 背景音樂資產（相對於 `pubspec.yaml` 的 `assets/` 目錄）。
const kBgmAssetSourcePath = 'audio/Button_Mash_Emergency.mp3';

class DaoDunApp extends StatefulWidget {
  const DaoDunApp({
    super.key,
    required this.leaderboard,
    required this.gameSettings,
    /// 測試時設為 `false` 可避免建立 [AudioPlayer]。
    this.playStartupBgm = true,
  });

  final LeaderboardService leaderboard;
  final GameSettingsRepository gameSettings;

  /// 是否在啟動時載入並依設定播放循環 BGM。
  final bool playStartupBgm;

  @override
  State<DaoDunApp> createState() => _DaoDunAppState();
}

class _DaoDunAppState extends State<DaoDunApp> with WidgetsBindingObserver {
  AudioPlayer? _bgm;
  bool _bgmPlaybackStarted = false;

  @override
  void initState() {
    super.initState();
    if (widget.playStartupBgm) {
      WidgetsBinding.instance.addObserver(this);
      _bgm = AudioPlayer();
      final initial = widget.gameSettings.load();
      unawaited(_syncBgm(initial));
      // 首幀後再試一次：部分平台在 `initState` 立即 `play` 會失敗，但設定值仍為預設 100%。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _bgm == null) {
          return;
        }
        unawaited(_syncBgm(widget.gameSettings.load()));
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final player = _bgm;
    if (player == null) {
      return;
    }
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(_syncBgm(widget.gameSettings.load()));
        break;
      case AppLifecycleState.inactive:
        break;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        unawaited(player.pause());
        break;
    }
  }

  Future<void> _syncBgm(GameSettings settings) async {
    final player = _bgm;
    if (player == null) {
      return;
    }
    final v = settings.bgmVolume.clamp(0.0, 1.0);
    try {
      await player.setReleaseMode(ReleaseMode.loop);
      if (v <= 0) {
        await player.setVolume(0);
        await player.pause();
        return;
      }
      if (!_bgmPlaybackStarted) {
        // 先 `play` 再 `setVolume`，避免部分實作在尚未有音訊來源時忽略音量。
        await player.play(AssetSource(kBgmAssetSourcePath));
        await player.setVolume(v);
        _bgmPlaybackStarted = true;
      } else {
        await player.setVolume(v);
        try {
          await player.resume();
        } catch (_) {
          // 已在播放時 `resume` 可能拋錯，忽略即可。
        }
      }
    } catch (_) {
      // Web 自動播放限制等：保留 `_bgmPlaybackStarted == false`，由首頁首次觸控再試。
    }
  }

  @override
  void dispose() {
    if (_bgm != null) {
      WidgetsBinding.instance.removeObserver(this);
    }
    final p = _bgm;
    if (p != null) {
      unawaited(p.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '刀盾',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A365D)),
        useMaterial3: true,
      ),
      home: HomePage(
        leaderboard: widget.leaderboard,
        gameSettings: widget.gameSettings,
        onGameSettingsSaved: _bgm == null ? null : _syncBgm,
        onFirstUserPointerDown: _bgm == null
            ? null
            : () => _syncBgm(widget.gameSettings.load()),
      ),
    );
  }
}
