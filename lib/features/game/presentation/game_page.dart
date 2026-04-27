import 'dart:async';
import 'dart:math' as math;

import 'package:dog_doing/features/game/data/game_config.dart';
import 'package:dog_doing/features/game/data/game_models.dart';
import 'package:dog_doing/features/game/presentation/game_controller.dart';
import 'package:dog_doing/features/game/presentation/spawn_sfx_player.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
import 'package:dog_doing/features/leaderboard/presentation/leaderboard_page.dart';
import 'package:flutter/material.dart';

GameConfig _sessionGameConfig({int? randomSeed}) {
  return GameConfig(
    baseFallDurationMs: 2600,
    hitWindowMs: 170,
    randomSeed: randomSeed,
  );
}

class GamePage extends StatefulWidget {
  const GamePage({
    super.key,
    this.spawnSfxPlayer,
    this.leaderboard,
    this.sessionRandomSeed,
    this.spawnSfxVolume = 1.0,
  });

  final SpawnSfxPlayer? spawnSfxPlayer;
  final LeaderboardService? leaderboard;

  /// 與首頁設定同步；`null` 時音符與關卡亂數為真隨機（見 [GameConfig.randomSeed]）。
  final int? sessionRandomSeed;

  /// 未指定 [spawnSfxPlayer] 時的敵人／生成短音效音量（0.0～1.0）。
  final double spawnSfxVolume;

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  static const List<String> _gameBackgroundAssets = [
    'assets/images/game_bg_1.png',
    'assets/images/game_bg_2.jpg',
    'assets/images/game_bg_3.jpg',
    'assets/images/game_bg_4.jpg',
    'assets/images/game_bg_5.jpg',
    'assets/images/game_bg_6.jpg',
    'assets/images/game_bg_7.jpg',
    'assets/images/game_bg_8.jpg',
  ];

  static const int _resolveEffectDurationMs = 260;
  /// 背景圖輪換時的交叉淡化長度。
  static const Duration _backgroundCrossfadeDuration = Duration(milliseconds: 720);
  /// 操作提示（防禦／攻擊字樣）在開局後線性淡出，此毫秒後完全透明。
  static const int _controlHintFadeOutMs = 5000;
  static const int _attackShakeDurationMs = 200;
  static const int _guardShakeDurationMs = 220;
  static const int _cooldownWobbleDurationMs = 170;
  static const double _cooldownWobbleMaxRad = 0.052;
  /// 大江大海：自 debuff 起算的前幾毫秒內，位移與傾角由 0 漸入，避免從畫面幾何中心看似瞬移。
  static const int _lifeWaterRampInMs = 400;

  late final GameController controller;
  late final SpawnSfxPlayer _spawnSfxPlayer;
  late final int _startEpochMs;
  /// 可於 [_rollBackgroundAndDebuff] 中重設，故不可 `late final`。
  late String _gameBackgroundAsset;
  late final math.Random _debuffRng;
  int _nextBackgroundChangeAtMs = 0;
  DebuffType? _activeDebuff;
  int _debuffEndAtMs = 0;
  int _debuffStartAtMs = 0;
  Timer? _loopTimer;
  bool _showingGameOverDialog = false;
  int? _attackFeedbackAtMs;
  int? _guardFeedbackAtMs;
  int? _attackCooldownWobbleAtMs;
  int? _guardCooldownWobbleAtMs;

  @override
  void initState() {
    super.initState();
    controller = GameController(
      config: _sessionGameConfig(randomSeed: widget.sessionRandomSeed),
    );
    _spawnSfxPlayer = widget.spawnSfxPlayer ??
        (widget.spawnSfxVolume > 0
            ? AudioPlayerSpawnSfxPlayer(volume: widget.spawnSfxVolume)
            : NoOpSpawnSfxPlayer());
    _startEpochMs = DateTime.now().millisecondsSinceEpoch;
    final startRng = math.Random();
    _gameBackgroundAsset = _gameBackgroundAssets[startRng.nextInt(_gameBackgroundAssets.length)];
    {
      final seed = controller.config.randomSeed;
      final mix = seed == null ? startRng.nextInt(0x7fffffff) : (seed ^ 0x1b873593);
      _debuffRng = math.Random(mix);
    }
    _nextBackgroundChangeAtMs = controller.config.firstBackgroundChangeIntervalMs;

    controller.start(nowMs: 0);
    _loopTimer = Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!mounted || controller.isGameOver) {
        return;
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch - _startEpochMs;
      controller.tick(nowMs: nowMs);
      if (_activeDebuff != null && nowMs >= _debuffEndAtMs) {
        _activeDebuff = null;
      }
      while (nowMs >= _nextBackgroundChangeAtMs) {
        _rollBackgroundAndDebuff(nowMs);
        _nextBackgroundChangeAtMs += controller.config.backgroundChangeIntervalMs;
        if (controller.isGameOver) {
          break;
        }
      }
      _drainSpawnEvents();
      setState(() {});

      if (controller.isGameOver && !_showingGameOverDialog) {
        _showGameOver();
      }
    });
  }

  @override
  void dispose() {
    _loopTimer?.cancel();
    unawaited(_spawnSfxPlayer.stopAll());
    super.dispose();
  }

  Future<void> _showGameOver() async {
    _showingGameOverDialog = true;
    await _spawnSfxPlayer.stopAll();
    controller.consumeSpawnEvents();
    final playMs = DateTime.now().millisecondsSinceEpoch - _startEpochMs;
    final survival = controller.elapsedMs;
    final lb = widget.leaderboard;
    if (lb != null) {
      try {
        await lb.addEntry(
          survivalMs: survival,
          playMs: playMs,
          killCount: controller.killCount,
          guardHitCount: controller.guardHitCount,
        );
      } catch (_) {
        // 不阻斷返回首頁；寫入失敗可忽略
      }
    }
    if (!mounted) {
      _showingGameOverDialog = false;
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xB3000000),
      builder: (dialogContext) => _GameOverDialog(
        survivalSeconds: controller.elapsedMs / 1000,
        killCount: controller.killCount,
        guardHitCount: controller.guardHitCount,
        onPlayAgain: () {
          Navigator.of(dialogContext).pop();
          Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => GamePage(
                spawnSfxPlayer: widget.spawnSfxPlayer,
                leaderboard: widget.leaderboard,
                sessionRandomSeed: widget.sessionRandomSeed,
                spawnSfxVolume: widget.spawnSfxVolume,
              ),
            ),
          );
        },
        onShowLeaderboard: widget.leaderboard == null
            ? null
            : () {
                final lb = widget.leaderboard!;
                // 不關閉遊戲結束彈窗，於其上再開排行榜；關榜後底層仍是結算框
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (!dialogContext.mounted) return;
                  unawaited(
                    showLeaderboardDialog(
                      dialogContext,
                      lb,
                    ),
                  );
                });
              },
        onReturnHome: () {
          Navigator.of(dialogContext)
            ..pop()
            ..pop();
        },
      ),
    );
    _showingGameOverDialog = false;
  }

  void _onInput(InputType type) {
    if (controller.isGameOver) {
      return;
    }
    final now = controller.elapsedMs;
    final inCooldown = type == InputType.attack
        ? now < controller.attackCooldownUntilMs
        : now < controller.guardCooldownUntilMs;

    if (inCooldown) {
      if (type == InputType.attack) {
        _attackCooldownWobbleAtMs = now;
      } else {
        _guardCooldownWobbleAtMs = now;
      }
    } else {
      if (type == InputType.attack) {
        _attackFeedbackAtMs = now;
      } else {
        _guardFeedbackAtMs = now;
      }
    }
    controller.handleInput(type, nowMs: now);
    setState(() {});
  }

  int get nowMs => controller.elapsedMs;

  void _rollBackgroundAndDebuff(int nowMs) {
    if (controller.isGameOver) {
      return;
    }
    final n = _gameBackgroundAssets.length;
    if (n == 0) {
      return;
    }
    var idx = _debuffRng.nextInt(n);
    if (n > 1) {
      final cur = _gameBackgroundAssets.indexOf(_gameBackgroundAsset);
      for (var i = 0; i < 8 && idx == cur; i++) {
        idx = _debuffRng.nextInt(n);
      }
    }
    _gameBackgroundAsset = _gameBackgroundAssets[idx];
    _activeDebuff = DebuffType.values[_debuffRng.nextInt(DebuffType.values.length)];
    _debuffStartAtMs = nowMs;
    _debuffEndAtMs = nowMs + controller.config.debuffDurationMs;
  }

  double _flashbangOverlayOpacity() {
    if (_activeDebuff != DebuffType.flashbang || nowMs >= _debuffEndAtMs) {
      return 0.0;
    }
    final cfg = controller.config;
    final t = (nowMs % cfg.flashbangFlashPeriodMs) / math.max(1, cfg.flashbangFlashPeriodMs);
    final w = 0.5 * (1.0 + math.cos(2 * math.pi * t));
    return w * cfg.flashbangMaxWhiteOpacity;
  }

  double _lifeWaterSwayTilt() {
    if (_activeDebuff != DebuffType.lifeWater || nowMs >= _debuffEndAtMs) {
      return 0.0;
    }
    final tRel = (nowMs - _debuffStartAtMs).clamp(0, 1 << 30);
    final c = controller.config;
    // 相對本輪減益起點的相位，第一幀才接近 0 偏移；再乘 [ramp] 從實機貼底原點漸入。
    final w = 2 * math.pi * tRel / math.max(1, c.lifeWaterSwayPeriodMs);
    final a = c.lifeWaterTiltMaxRad;
    final m = (tRel / _lifeWaterRampInMs).clamp(0.0, 1.0);
    return m * (a * math.sin(w) + 0.42 * a * math.sin(w * 1.73 + 0.3));
  }

  Offset _lifeWaterNudge({required double stageW, required double stageH}) {
    if (_activeDebuff != DebuffType.lifeWater || nowMs >= _debuffEndAtMs) {
      return Offset.zero;
    }
    final tRel = (nowMs - _debuffStartAtMs).clamp(0, 1 << 30);
    final c = controller.config;
    final w = 2 * math.pi * tRel / math.max(1, c.lifeWaterSwayPeriodMs);
    final a = c.lifeWaterNudgeMaxPx;
    var dx = a * math.sin(w) + a * 0.6 * math.sin(w * 0.37 + 1.1);
    var dy = a * 0.5 * math.sin(w * 0.71 + 0.6);
    final pullT = 0.5 * (1.0 + math.sin(w * 0.48 + 0.2));
    dy -= c.lifeWaterCenterPullMaxYFraction * stageH * pullT;
    dx += c.lifeWaterCenterJitterXFraction * stageW * 0.5 * math.sin(w * 0.64 + 0.35);
    final m = (tRel / _lifeWaterRampInMs).clamp(0.0, 1.0);
    return Offset(dx * m, dy * m);
  }

  String? _debuffStatusLabel() {
    if (_activeDebuff == null || nowMs >= _debuffEndAtMs) {
      return null;
    }
    return switch (_activeDebuff!) {
      DebuffType.threeShot => '我中了三槍!RRRRR',
      DebuffType.flashbang => 'Flashbang!!!',
      DebuffType.lifeWater => '大江大海江大海',
    };
  }

  String? _debuffStatusDescription() {
    if (_activeDebuff == null || nowMs >= _debuffEndAtMs) {
      return null;
    }
    return switch (_activeDebuff!) {
      DebuffType.threeShot => '小心山羌路過',
      DebuffType.flashbang => '眼睛還好嗎',
      DebuffType.lifeWater => '阿哥怎擺你怎擺',
    };
  }

  /// 下次換景／觸發減益前 [debuffUpcomingWarningLeadMs] 秒內為 true，供預先心理準備。
  bool _inDebuffUpcomingWindow() {
    if (controller.isGameOver) {
      return false;
    }
    final c = controller.config;
    final lead = c.debuffUpcomingWarningLeadMs;
    if (lead <= 0) {
      return false;
    }
    final t = nowMs;
    final int next = _nextBackgroundChangeAtMs;
    final int start = (next - lead).clamp(0, 1 << 30);
    return t >= start && t < next;
  }

  /// 三槍減益：[assets/images/muntjac.png] 每輪隨機自左而右或自右而左橫掃，垂直位置每輪隨機且**僅在判定線上方**（圖底不壓線）；[GameConfig.threeShotMuntjacCrossDurationMs] 跑完一輪（值愈小移速愈快）。不變形本體 [player]、不對調左右按鍵。
  /// 必須讓 [Positioned] 當作 [Stack] 的直接子節點（不可外包 [IgnorePointer]，否則定位失效會卡在角上）。
  Widget _buildThreeShotMuntjacOverlay({
    required double stageW,
    required double stageH,
    required double judgeLineY,
  }) {
    if (_activeDebuff != DebuffType.threeShot || nowMs >= _debuffEndAtMs) {
      return const SizedBox.shrink();
    }
    final period = controller.config.threeShotMuntjacCrossDurationMs.clamp(1, 1 << 20);
    final tRel = (nowMs - _debuffStartAtMs).clamp(0, 1 << 30);
    final t = tRel % period;
    final u = t / period;
    final roundIndex = tRel ~/ period;
    final roundRng = math.Random(_debuffStartAtMs ^ (roundIndex * 0x9e3779b9));
    final fromRight = roundRng.nextBool();
    const assetPath = 'assets/images/muntjac.png';
    final imgH = (stageH * 0.24).clamp(72.0, 220.0);
    // 橫向位移用近似寬度（圖寬變體不影響從可視右界到可視左界的掃過感）
    final travelW = imgH * 1.05;
    final span = stageW + travelW;
    const topMin = 32.0;
    const marginAboveLine = 8.0;
    final topCeiling = judgeLineY - imgH - marginAboveLine;
    final topMax = topCeiling < topMin ? topMin : topCeiling;
    final top = topMin + roundRng.nextDouble() * (topMax - topMin);
    final left = fromRight ? (stageW - u * span) : (-travelW + u * span);
    return Positioned(
      top: top,
      left: left,
      child: IgnorePointer(
        child: Transform.flip(
          flipX: !fromRight,
          child: Image.asset(
            assetPath,
            key: const Key('game-muntjac-overlay'),
            height: imgH,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => Icon(Icons.pets, color: Colors.white70, size: imgH * 0.5),
          ),
        ),
      ),
    );
  }

  /// 冷卻中誤觸：不套用位移抖動，僅以繞腳尖的微小旋轉表示無法動作。
  double _playerCooldownWobbleAngle() {
    final now = controller.elapsedMs;
    var angle = 0.0;

    void addAngle(int? startMs) {
      if (startMs == null) {
        return;
      }
      final t = now - startMs;
      if (t < 0 || t >= _cooldownWobbleDurationMs) {
        return;
      }
      final u = t / _cooldownWobbleDurationMs;
      angle += _cooldownWobbleMaxRad * math.sin(u * math.pi * 5) * (1 - u * 0.45);
    }

    addAngle(_attackCooldownWobbleAtMs);
    addAngle(_guardCooldownWobbleAtMs);
    return angle.clamp(-0.11, 0.11);
  }

  double _playerBottomPivotAngle() {
    return _playerCooldownWobbleAngle() + _lifeWaterSwayTilt();
  }

  /// 防禦成功回饋：僅「左移一次 → 右移一次 → 回正中」，不做高頻來回抖動。
  static double _guardDefenseNudgeDx(double u) {
    const amp = 8.0;
    if (u < 1 / 3) {
      final p = 3 * u;
      return -amp * p;
    }
    if (u < 2 / 3) {
      final p = 3 * (u - 1 / 3);
      return -amp + (2 * amp) * p;
    }
    final p = 3 * (u - 2 / 3);
    return amp * (1 - p);
  }

  /// 角色面向音符（朝上），攻擊時「往前」以短暫向上位移表現；防禦為單次左再單次右。
  Offset _playerNudgeOffset() {
    final now = controller.elapsedMs;
    var dx = 0.0;
    var dy = 0.0;
    final attackStart = _attackFeedbackAtMs;
    if (attackStart != null) {
      final t = now - attackStart;
      if (t >= 0 && t < _attackShakeDurationMs) {
        final u = t / _attackShakeDurationMs;
        dy += -16.0 * math.sin(u * math.pi);
      }
    }
    final guardStart = _guardFeedbackAtMs;
    if (guardStart != null) {
      final t = now - guardStart;
      if (t >= 0 && t < _guardShakeDurationMs) {
        final u = t / _guardShakeDurationMs;
        dx += _guardDefenseNudgeDx(u);
      }
    }
    return Offset(dx, dy);
  }

  double _controlHintOpacity() {
    return (1.0 - (controller.elapsedMs / _controlHintFadeOutMs)).clamp(0.0, 1.0);
  }

  void _drainSpawnEvents() {
    final events = controller.consumeSpawnEvents();
    for (final event in events) {
      if (event.spawnSfxAssetPath.isEmpty) {
        continue;
      }
      unawaited(_spawnSfxPlayer.play(event.spawnSfxAssetPath));
    }
  }

  void debugEmitSpawnSfxForTest(String assetPath) {
    unawaited(_spawnSfxPlayer.play(assetPath));
  }

  void debugGameOverForTest() {
    controller.debugGameOverForTest();
    if (!_showingGameOverDialog) {
      unawaited(_showGameOver());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF081222),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, outer) {
            const stageAspectW = 9.0;
            const stageAspectH = 16.0;
            final scale = math.max(
              outer.maxWidth / stageAspectW,
              outer.maxHeight / stageAspectH,
            );
            final stageW = stageAspectW * scale;
            final stageH = stageAspectH * scale;
            return ClipRect(
              child: Center(
                child: SizedBox(
                  width: stageW,
                  height: stageH,
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedSwitcher(
                        duration: _backgroundCrossfadeDuration,
                        switchInCurve: Curves.easeInOut,
                        switchOutCurve: Curves.easeInOut,
                        layoutBuilder: (currentChild, previousChildren) {
                          return Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
                              ...previousChildren,
                              if (currentChild != null) currentChild,
                            ],
                          );
                        },
                        transitionBuilder: (child, animation) {
                          return FadeTransition(opacity: animation, child: child);
                        },
                        child: Image.asset(
                          _gameBackgroundAsset,
                          key: ValueKey<String>(_gameBackgroundAsset),
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [Color(0xFF102544), Color(0xFF081222)],
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Color(0x66102244),
                              Color(0xCC081222),
                            ],
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                          ),
                        ),
                      ),
                      IgnorePointer(
                        child: Builder(
                          builder: (context) {
                            final a = _flashbangOverlayOpacity();
                            if (a <= 0) {
                              return const SizedBox.shrink();
                            }
                            return ColoredBox(color: Color.fromRGBO(255, 255, 255, a));
                          },
                        ),
                      ),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stageWidth = constraints.maxWidth;
                          final stageHeight = constraints.maxHeight;
                          final judgeLineY = stageHeight - (stageHeight * 0.30);
                          final baseNoteSize = stageWidth * 0.25;

                          if (controller.judgeLineY != judgeLineY) {
                            controller.updateJudgeLineY(judgeLineY);
                          }
                          final playerImageHeight = stageHeight * 0.5;

                          return Stack(
                            clipBehavior: Clip.none,
                            children: [
                              _buildJudgeZone(stageWidth, judgeLineY),
                              for (final note in controller.notes.where((n) => !n.isMissed && _shouldRender(n)))
                                Builder(
                                  builder: (_) {
                                    final displaySize = _displaySizeFor(note, baseNoteSize);
                                    final yProgress = _renderProgress(note);
                                    final y = _normalizedYToStage(yProgress, judgeLineY);
                                    final left = _noteLeft(note, stageWidth, displaySize);
                                    final velocityTilt = _pongBounceTiltRadians(
                                      note,
                                      stageWidth,
                                      judgeLineY,
                                    );
                                    return Positioned(
                                      top: y - (displaySize / 2),
                                      left: left,
                                      child: _buildNoteVisual(
                                        note,
                                        displaySize,
                                        velocityTilt: velocityTilt,
                                      ),
                                    );
                                  },
                                ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Transform.translate(
                                    offset: _playerNudgeOffset() +
                                        _lifeWaterNudge(
                                          stageW: stageWidth,
                                          stageH: stageHeight,
                                        ),
                                    child: Transform.rotate(
                                      alignment: Alignment.bottomCenter,
                                      angle: _playerBottomPivotAngle(),
                                      child: Image.asset(
                                        'assets/images/player.png',
                                        key: const Key('game-player-sprite'),
                                        height: playerImageHeight,
                                        fit: BoxFit.contain,
                                        alignment: Alignment.bottomCenter,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.person, color: Colors.white, size: 96),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _buildThreeShotMuntjacOverlay(
                                stageW: stageWidth,
                                stageH: stageHeight,
                                judgeLineY: judgeLineY,
                              ),
                              _buildDebuffUpcomingWarningBanner(stageH: stageHeight),
                              _buildDebuffWarningBanner(
                                _debuffStatusLabel(),
                                _debuffStatusDescription(),
                                stageH: stageHeight,
                                lowerToAvoidUpcoming: _inDebuffUpcomingWindow(),
                              ),
                              _buildQuadrantInputLayer(stageWidth, stageHeight),
                              _buildTopHudBar(),
                              _buildControls(stageWidth, stageHeight),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 減益正式生效**前**之預示（[GameConfig.debuffUpcomingWarningLeadMs]）。
  Widget _buildDebuffUpcomingWarningBanner({required double stageH}) {
    if (!_inDebuffUpcomingWindow()) {
      return const SizedBox.shrink();
    }
    final size = (stageH * 0.042).clamp(16.0, 22.0);
    final subSize = (size * 0.4).clamp(9.0, 12.0);
    final remainS = (_nextBackgroundChangeAtMs - nowMs).clamp(0, 1 << 30) / 1000.0;
    return Positioned(
      top: (stageH * 0.10).clamp(48.0, 96.0),
      left: 10,
      right: 10,
      child: IgnorePointer(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: ((stageH * 9.0 / 16.0) - 20).clamp(200.0, 420.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '特殊事件將被觸發',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFFFFB74D),
                    height: 1.1,
                    shadows: const [
                      Shadow(color: Color(0xFF0A0A0A), blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '約在 ${remainS.toStringAsFixed(1)} 秒內變化，先做好心理準備',
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  style: TextStyle(
                    fontSize: subSize,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFFF3E0),
                    height: 1.3,
                    shadows: const [
                      Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 中上、大字提醒目前減益；[description] 為標題下方之效果說明。
  Widget _buildDebuffWarningBanner(
    String? title,
    String? description, {
    required double stageH,
    bool lowerToAvoidUpcoming = false,
  }) {
    if (title == null) {
      return const SizedBox.shrink();
    }
    final size = (stageH * 0.05).clamp(20.0, 28.0);
    final subSize = (size * 0.4).clamp(10.0, 13.0);
    return Positioned(
      top: lowerToAvoidUpcoming
          ? (stageH * 0.24).clamp(100.0, 180.0)
          : (stageH * 0.14).clamp(56.0, 120.0),
      left: 10,
      right: 10,
      child: IgnorePointer(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: ((stageH * 9.0 / 16.0) - 20).clamp(200.0, 420.0),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFFFF3D2E),
                    height: 1.1,
                    shadows: const [
                      Shadow(color: Color(0xFF0A0A0A), blurRadius: 6, offset: Offset(0, 2)),
                      Shadow(color: Color(0xEEFFD76A), blurRadius: 0, offset: Offset(0, 0)),
                    ],
                  ),
                ),
                if (description != null) ...[
                  const SizedBox(height: 5),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    style: TextStyle(
                      fontSize: subSize,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFE8ECF0),
                      height: 1.3,
                      shadows: const [
                        Shadow(color: Color(0xCC000000), blurRadius: 3, offset: Offset(0, 1)),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const double _topHudBarHeight = 40;
  static const double _lifeHeartSize = 17;
  static const double _lifeHeartGap = 2;

  /// 頂部 HUD：「HP＋愛心」與「存活時間」併為一列置中；右自殺鍵；同高垂直置中。
  Widget _buildTopHudBar() {
    final lives = controller.lives < 0 ? 0 : controller.lives;
    final timeStr = '${(controller.elapsedMs / 1000).toStringAsFixed(1)}s';

    return Positioned(
      top: 8,
      left: 8,
      right: 8,
      height: _topHudBarHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.only(right: _topHudBarHeight),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Semantics(
                    container: true,
                    label: '生命值 $lives，存活時間 $timeStr',
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'HP',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Row(
                          key: const Key('game-lives-hearts'),
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            for (var i = 0; i < lives; i++) ...[
                              if (i > 0) SizedBox(width: _lifeHeartGap),
                              Icon(
                                Icons.favorite,
                                size: _lifeHeartSize,
                                color: const Color(0xFFFF4D6D),
                                shadows: const [
                                  Shadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 1)),
                                ],
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(width: 14),
                        _StatusInline(
                          label: '存活時間',
                          value: timeStr,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          /// 立即將生命扣至 0 並進入結算（與測試用 [debugGameOverForTest] 相同邏輯）。
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: IconButton(
                key: const Key('game-forfeit-button'),
                tooltip: '立即結束（生命歸零）',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: _topHudBarHeight,
                  minHeight: _topHudBarHeight,
                ),
                style: IconButton.styleFrom(
                  foregroundColor: const Color(0xFFFF6B6B),
                  shadowColor: Colors.black54,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: controller.isGameOver
                    ? null
                    : () {
                        debugGameOverForTest();
                        setState(() {});
                      },
                icon: const Icon(Icons.dangerous_outlined, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJudgeZone(double width, double y) {
    final lineH = (width * 0.3);
    const hInset = 2.0;
    return Stack(
      children: [
        Positioned(
          left: hInset,
          right: hInset,
          top: y - (lineH / 2),
          height: lineH,
          child: Image.asset(
            'assets/images/decision_boundary.png',
            key: const Key('judge-line'),
            width: double.infinity,
            height: lineH,
            fit: BoxFit.contain,
            alignment: Alignment.center,
            errorBuilder: (_, __, ___) => Center(
              child: Container(
                height: 4,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD76A),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: const [BoxShadow(color: Color(0x55FFD76A), blurRadius: 10)],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 螢幕下半：左半為防禦（第三象限）、右半為攻擊（第四象限），涵蓋整片觸控區。
  Widget _buildQuadrantInputLayer(double stageWidth, double stageHeight) {
    final halfH = stageHeight * 0.5;
    final halfW = stageWidth * 0.5;
    return Stack(
      children: [
        Positioned(
          left: 0,
          top: stageHeight - halfH,
          width: halfW,
          height: halfH,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _onInput(InputType.guard),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: halfW,
          top: stageHeight - halfH,
          width: halfW,
          height: halfH,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _onInput(InputType.attack),
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }

  /// 懸浮在角色上的提示按鈕；僅視覺提示，觸控由 [_buildQuadrantInputLayer] 處理。開局 5 秒內漸隱至全透明。
  Widget _buildControls(double stageWidth, double stageHeight) {
    final opacity = _controlHintOpacity();
    final bottomPad = (stageHeight * 0.1).clamp(72.0, 140.0);
    const leftLabel = '我的盾';
    const rightLabel = '我的刀';
    const guardColor = Color(0xFF3D86FF);
    const attackColor = Color(0xFFFF6B4A);
    const leftColor = guardColor;
    const rightColor = attackColor;
    final leftCooling = controller.elapsedMs < controller.guardCooldownUntilMs;
    final rightCooling = controller.elapsedMs < controller.attackCooldownUntilMs;
    return IgnorePointer(
      ignoring: true,
      child: Opacity(
        opacity: opacity,
        child: Stack(
          children: [
            Positioned(
              left: 16,
              bottom: bottomPad,
              child: _ControlPad(
                label: leftLabel,
                color: leftColor,
                isCooling: leftCooling,
              ),
            ),
            Positioned(
              right: 16,
              bottom: bottomPad,
              child: _ControlPad(
                label: rightLabel,
                color: rightColor,
                isCooling: rightCooling,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on _GamePageState {
  double _displaySizeFor(FallingNote note, double baseSize) {
    double s;
    if (note.type == NoteType.attack) {
      s = (baseSize * 1.7).clamp(120.0, 180.0);
    } else {
      s = (baseSize * 0.8).clamp(80.0, 140.0);
    }
    return s * note.imageSizeScale;
  }

  bool _shouldRender(FallingNote note) {
    if (!note.isResolved) {
      return true;
    }
    final resolvedAt = note.resolvedAtMs;
    if (resolvedAt == null) {
      return false;
    }
    return controller.elapsedMs - resolvedAt <= _GamePageState._resolveEffectDurationMs;
  }

  double _renderProgress(FallingNote note) {
    if (note.isResolved) {
      return note.resolvedProgress ?? 1.0;
    }
    return controller.noteDrawYNormalized(note, controller.elapsedMs);
  }

  double _normalizedYToStage(double normalizedY, double judgeLineY) {
    return GameController.startY + (judgeLineY - GameController.startY) * normalizedY;
  }

  /// 依 pixel 上短時間位移量估計墜向，讓 [MotionType.pongBounce] 的入射角較有手感。
  double? _pongBounceTiltRadians(FallingNote note, double stageWidth, double judgeLineY) {
    if (note.motionType != MotionType.pongBounce || note.isResolved) {
      return null;
    }
    const dt = 32;
    final t0 = controller.elapsedMs;
    final t1 = t0 + dt;
    if (t1 > note.targetMs) {
      return null;
    }
    final x0 = stageWidth * controller.noteDrawXNormalized(note, t0);
    final x1 = stageWidth * controller.noteDrawXNormalized(note, t1);
    final y0 = _normalizedYToStage(controller.noteDrawYNormalized(note, t0), judgeLineY);
    final y1 = _normalizedYToStage(controller.noteDrawYNormalized(note, t1), judgeLineY);
    final dx = x1 - x0;
    final dy = y1 - y0;
    if (dy < 0.2) {
      return null;
    }
    // 0 = 垂直下墜、偏右為正（順時針與多數素材較好對）
    return (math.atan2(dx, dy)).clamp(-0.7, 0.7);
  }

  Widget _buildNoteVisual(
    FallingNote note,
    double size, {
    double? velocityTilt,
  }) {
    final visual = Image.asset(
      note.imageAssetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => _buildFallbackNote(note, size),
    );

    if (note.isResolved && note.resolvedAtMs != null) {
      final t = ((controller.elapsedMs - note.resolvedAtMs!) / _GamePageState._resolveEffectDurationMs)
          .clamp(0.0, 1.0);
      return Opacity(
        opacity: 1 - t,
        child: Transform.rotate(
          angle: t * math.pi * 2,
          child: Transform.scale(
            scale: 1 - (t * 0.5),
            child: visual,
          ),
        ),
      );
    }

    if (velocityTilt != null) {
      return Transform.rotate(
        angle: velocityTilt,
        child: visual,
      );
    }
    return visual;
  }

  Widget _buildFallbackNote(FallingNote note, double size) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: note.type == NoteType.attack ? const Color(0xAAFF6B4A) : const Color(0xAA3D86FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        note.type == NoteType.attack ? '攻' : '防',
        style: const TextStyle(color: Colors.white),
      ),
    );
  }

  double _noteLeft(FallingNote note, double stageWidth, double noteSize) {
    final normalizedX = controller.noteDrawXNormalized(note, controller.elapsedMs);
    // pongBounce 需貼近左右緣才像撞牆反彈；其餘維持內收避免裁切
    final (xMin, xMax) = switch (note.motionType) {
      MotionType.pongBounce => (0.03, 0.97),
      _ => (0.1, 0.9),
    };
    final centerX = stageWidth * normalizedX.clamp(xMin, xMax);
    final rawLeft = centerX - (noteSize / 2);
    const margin = 4.0;
    final minLeft = margin;
    final maxLeft = stageWidth - noteSize - margin;
    // 圖寬＋邊界大於舞台時，[clamp] 的上下界會顛倒而丟出 Invalid argument（常見於 imageSizeScale 大）
    if (minLeft >= maxLeft) {
      return (stageWidth - noteSize) / 2;
    }
    return rawLeft.clamp(minLeft, maxLeft);
  }
}

/// 遊戲結束：與舞台同系的深藍面板、金色描邊，存活時間為視覺主欄位。
class _GameOverDialog extends StatelessWidget {
  const _GameOverDialog({
    required this.survivalSeconds,
    required this.killCount,
    required this.guardHitCount,
    required this.onPlayAgain,
    required this.onReturnHome,
    this.onShowLeaderboard,
  });

  final double survivalSeconds;
  final int killCount;
  final int guardHitCount;
  final VoidCallback onPlayAgain;
  final VoidCallback? onShowLeaderboard;
  final VoidCallback onReturnHome;

  @override
  Widget build(BuildContext context) {
    final timeStr = survivalSeconds.toStringAsFixed(1);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.55),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
            const BoxShadow(
              color: Color(0x44FFD76A),
              blurRadius: 18,
              spreadRadius: -4,
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 320),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1B3355), Color(0xFF0C1628)],
              ),
              border: Border.all(color: Color(0xA0FFD76A), width: 1.5),
            ),
            child: Material(
              color: Colors.transparent,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '遊戲結束',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 56,
                      height: 4,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFE08A), Color(0xFFFF9A3C)],
                        ),
                        boxShadow: const [
                          BoxShadow(color: Color(0x66FFD76A), blurRadius: 8),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0x33000000),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Color(0x55FFD76A)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            color: Color(0xFFFFD76A),
                            size: 34,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  '存活時間',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    height: 1.2,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text.rich(
                                  TextSpan(
                                    style: const TextStyle(
                                      color: Color(0xFFFFE8B8),
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                    ),
                                    children: [
                                      TextSpan(text: timeStr),
                                      const TextSpan(
                                        text: ' 秒',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white60,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: _GameOverMiniStat(
                            label: '殺敵',
                            value: '$killCount',
                            accent: const Color(0xFFFF6B4A),
                            icon: Icons.bolt_rounded,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _GameOverMiniStat(
                            label: '防疫',
                            value: '$guardHitCount',
                            accent: const Color(0xFF3D86FF),
                            icon: Icons.shield_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFD76A),
                          foregroundColor: const Color(0xFF1A1208),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: onPlayAgain,
                        child: const Text(
                          '刀盾再戰',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    if (onShowLeaderboard != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFFFE8B8),
                            side: const BorderSide(color: Color(0xA0FFD76A)),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: onShowLeaderboard,
                          child: const Text(
                            '排行榜',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: onReturnHome,
                        child: const Text(
                          '返回首頁',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GameOverMiniStat extends StatelessWidget {
  const _GameOverMiniStat({
    required this.label,
    required this.value,
    required this.accent,
    required this.icon,
  });

  final String label;
  final String value;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.42)),
      ),
      child: Row(
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusInline extends StatelessWidget {
  const _StatusInline({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.1),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

class _ControlPad extends StatelessWidget {
  const _ControlPad({
    required this.label,
    required this.color,
    required this.isCooling,
  });

  final String label;
  final Color color;
  final bool isCooling;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 120,
      height: 70,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: isCooling ? color.withValues(alpha: 0.2) : color.withValues(alpha: 0.4),
        border: Border.all(color: color, width: 2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }
}
