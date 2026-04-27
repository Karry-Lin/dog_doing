import 'dart:async';
import 'dart:math' as math;

import 'package:dog_doing/core/data/game_settings_repository.dart';
import 'package:dog_doing/features/game/presentation/game_page.dart';
import 'package:dog_doing/features/home/presentation/home_assets.dart';
import 'package:dog_doing/features/home/presentation/home_settings_dialog.dart';
import 'package:dog_doing/features/how_to_play/presentation/how_to_play_page.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
import 'package:dog_doing/features/leaderboard/presentation/leaderboard_page.dart';
import 'package:flutter/material.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.leaderboard,
    required this.gameSettings,
    this.onGameSettingsSaved,
    this.onFirstUserPointerDown,
  });

  final LeaderboardService leaderboard;
  final GameSettingsRepository gameSettings;

  /// 設定寫入後通知（例如更新背景音樂音量）。
  final Future<void> Function(GameSettings settings)? onGameSettingsSaved;

  /// 使用者第一次在首頁按下指標時觸發（用於 Web 自動播放解鎖後重試 BGM）。
  final Future<void> Function()? onFirstUserPointerDown;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late GameSettings _settings;
  bool _didFireFirstPointerBgmHook = false;

  @override
  void initState() {
    super.initState();
    _settings = widget.gameSettings.load();
  }

  void _onFirstUserPointerDown() {
    if (_didFireFirstPointerBgmHook) {
      return;
    }
    _didFireFirstPointerBgmHook = true;
    final hook = widget.onFirstUserPointerDown;
    if (hook != null) {
      unawaited(hook());
    }
  }

  Future<void> _openSettings() async {
    final next = await showHomeGameSettingsDialog(context, _settings, widget.leaderboard);
    if (next == null || !mounted) {
      return;
    }
    await widget.gameSettings.save(next);
    final hook = widget.onGameSettingsSaved;
    if (hook != null) {
      await hook(next);
    }
    setState(() => _settings = next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _onFirstUserPointerDown(),
        child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                kHomeBackgroundAsset,
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, __, ___) => Container(
                  color: const Color(0xFF0D1F3D),
                  child: const Center(
                    child: Text('主頁背景圖片載入失敗', style: TextStyle(color: Colors.white60)),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4, top: 4),
                    child: Semantics(
                      label: '設定',
                      button: true,
                      child: IconButton(
                        key: const Key('home_settings'),
                        onPressed: _openSettings,
                        icon: const Icon(Icons.settings_outlined),
                        color: const Color(0xFFE8D5A3),
                        tooltip: '設定',
                      ),
                    ),
                  ),
                ),
              ),
              // Center 會垂直＋水平置中；用 Positioned + bottomCenter 讓欄位貼底、橫向置中。
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: LayoutBuilder(
                          builder: (context, inner) {
                            final w = inner.maxWidth;
                            final startW = math.min(360.0, w * 0.96);
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _HomeImageButton(
                                  key: const Key('home_start'),
                                  asset: kHomeStartButtonAsset,
                                  label: '開始遊戲',
                                  variant: _HomeButtonSize.primary,
                                  maxWidth: startW,
                                  maxHeight: 104,
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => GamePage(
                                          leaderboard: widget.leaderboard,
                                          sessionRandomSeed: _settings.randomSeed,
                                          spawnSfxVolume: _settings.enemySfxVolume,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: _HomeImageButton(
                                        key: const Key('home_leaderboard'),
                                        asset: kHomeLeaderboardButtonAsset,
                                        label: '排行榜',
                                        variant: _HomeButtonSize.compact,
                                        maxHeight: 80,
                                        onTap: () {
                                          unawaited(
                                            showLeaderboardDialog(context, widget.leaderboard),
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: _HomeImageButton(
                                        key: const Key('home_how_to'),
                                        asset: kHomeHowToPlayButtonAsset,
                                        label: '遊戲說明',
                                        variant: _HomeButtonSize.compact,
                                        maxHeight: 80,
                                        onTap: () {
                                          unawaited(showHowToPlayDialog(context));
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      ),
    );
  }
}

enum _HomeButtonSize { primary, compact }

class _HomeImageButton extends StatelessWidget {
  const _HomeImageButton({
    super.key,
    required this.asset,
    required this.onTap,
    required this.label,
    required this.variant,
    this.maxWidth,
    this.maxHeight = 80,
  });

  final String asset;
  final VoidCallback onTap;
  final String label;
  final _HomeButtonSize variant;
  final double? maxWidth;
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final isPrimary = variant == _HomeButtonSize.primary;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: isPrimary
              ? Center(
                  child: SizedBox(
                    width: maxWidth,
                    height: maxHeight,
                    child: FittedBox(
                      fit: BoxFit.contain,
                      child: _buildButtonImage(),
                    ),
                  ),
                )
              : LayoutBuilder(
                  builder: (context, c) {
                    return SizedBox(
                      width: c.maxWidth,
                      height: maxHeight,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: _buildButtonImage(),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildButtonImage() {
    return Image.asset(
      asset,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) {
        return FilledButton(
          onPressed: onTap,
          child: Text(label),
        );
      },
    );
  }
}
