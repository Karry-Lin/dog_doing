import 'package:dog_doing/features/game/data/game_models.dart';

class MotionStageWeights {
  const MotionStageWeights({required this.startSecond, required this.weights});

  final int startSecond;
  final Map<MotionType, int> weights;
}

class GameConfig {
  const GameConfig({
    this.initialLives = 5, // 初始命數（HP）
    this.earlyTapCooldownMs = 500, // 早按：判定線上方誤觸時，該側冷卻（毫秒）
    this.hitWindowMs = 220, // 設計上命中窗寬度（ms），供關卡／測試；實戰以 GameController 像素容差為主
    this.baseFallDurationMs = 2200, // 難度係數 1.0 時的基準墜落時間，實際會隨難度與抖動再算
    this.minSpawnGapMs = 1200, // 兩次生成之間下界（毫秒），會隨難度縮短
    this.maxSpawnGapMs = 1800, // 兩次生成之間上界（毫秒）
    this.minSpawnGapFloorMs = 320, // 難度讓間隔變極小時的毫秒下限，應小於等於 [minSpawnGapMs]
    this.maxActivePendingNotes = 8, // 場上未解決、未失敗的音符同時存在上限；null ＝ 不限制
    this.dualSpawnChance = 0.35, // 保留欄位；實際雙生機率由 dualSpawnBaseChance 等控制
    this.difficultyRampPerSecond = 0.01, // 每秒難度增量，影響墜速、生成間隔等
    this.fallDurationJitterBase = 0.1, // 掉落秒數隨機：半寬起點（相對值，0.1 約 ±10%）
    this.fallDurationJitterRampPerSec = 0.01, // 每多活 1 秒，半寬再加上此值（遞增隨機性）
    this.fallDurationJitterMax = 0.8, // 半寬上限，避免越後期抖動無限變大
    this.minNoteFallDurationMs = 1200, // 單顆實際墜落時間下限（毫秒，含乘上抖動後）
    this.maxNoteFallDurationMs = 3500, // 單顆實際墜落時間上限
    this.randomSeed, // 不為 null 時，Random 可重現；null 則真隨機
    this.maxComplexNotesOnScreen = 2, // 同時允許的「高複雜」軌跡音符數量上限
    this.minEasySpawnEveryNSpawns = 5, // 每 N 次生成至少保一次較單純的軌跡（保底節奏）
    this.dualSpawnBaseChance = 0.25, // 同時生兩顆（雙生）的基礎機率
    this.dualSpawnRampPerSec = 0.012, // 每多活 1 秒，雙生機率再加此值
    this.dualSpawnMaxChance = 0.6, // 雙生機率封頂
    this.motionStageWeights = const [
      MotionStageWeights(
        startSecond: 0,
        weights: {MotionType.linear: 100},
      ),
      MotionStageWeights(
        startSecond: 5,
        weights: {MotionType.linear: 65, MotionType.wallBounce: 35},
      ),
      MotionStageWeights(
        startSecond: 15,
        weights: {
          MotionType.linear: 20,
          MotionType.wallBounce: 40,
          MotionType.pongBounce: 40,
        },
      ),
      MotionStageWeights(
        startSecond: 25,
        weights: {
          MotionType.wallBounce: 25,
          MotionType.pongBounce: 40,
          MotionType.snake: 35,
        },
      ),
      MotionStageWeights(
        startSecond: 30,
        weights: {
          MotionType.wallBounce: 15,
          MotionType.pongBounce: 25,
          MotionType.snake: 30,
          MotionType.accel: 30,
        },
      ),
    ],
    this.attackVariants = const [
      NoteAssetVariant(
        id: 'attack_v1',
        noteType: NoteType.attack,
        imageAssetPath: 'assets/images/attack_note_1.gif',
        spawnSfxAssetPath: 'assets/audio/attack_note_1.mp3',
        weight: 3,
        imageSizeScale: 1,
      ),
      NoteAssetVariant(
        id: 'attack_v2',
        noteType: NoteType.attack,
        imageAssetPath: 'assets/images/attack_note_2.gif',
        spawnSfxAssetPath: 'assets/audio/attack_note_2.mp3',
        weight: 3,
        imageSizeScale: 1,
      ),
      NoteAssetVariant(
        id: 'attack_v3',
        noteType: NoteType.attack,
        imageAssetPath: 'assets/images/attack_note_3.gif',
        spawnSfxAssetPath: 'assets/audio/attack_note_3.mp3',
        weight: 3,
        imageSizeScale: 1,
      ),
      NoteAssetVariant(
        id: 'attack_v4',
        noteType: NoteType.attack,
        imageAssetPath: 'assets/images/attack_note_4.gif',
        spawnSfxAssetPath: 'assets/audio/attack_note_4.mp3',
        weight: 3,
        imageSizeScale: 2,
      ),
      NoteAssetVariant(
        id: 'attack_v5',
        noteType: NoteType.attack,
        imageAssetPath: 'assets/images/attack_note_5.gif',
        spawnSfxAssetPath: 'assets/audio/attack_note_5.mp3',
        weight: 1,
        imageSizeScale: 1.5,
      ),
    ],
    this.guardVariants = const [
      NoteAssetVariant(
        id: 'guard_v1',
        noteType: NoteType.guard,
        imageAssetPath: 'assets/images/guard_note_1.png',
        spawnSfxAssetPath: '',
        weight: 1,
      ),
    ],
    this.motionFallJitterScales = const {
      MotionType.linear: 1.0,
      MotionType.wallBounce: 0.95,
      MotionType.snake: 1.1,
      MotionType.accel: 0.9,
      MotionType.pongBounce: 1.05,
    },
    this.firstBackgroundChangeIntervalMs = 30000, // 開局後首次換隨機背景並觸發 debuff 的時刻（毫秒）
    this.backgroundChangeIntervalMs = 20000, // 首次之後每次換背景的間隔（毫秒）
    this.debuffDurationMs = 10000, // 每次換背景所附帶的 debuff 持續時間
    this.debuffUpcomingWarningLeadMs = 5000, // 換景／觸發減益前多少毫秒開始顯示預示標題
    this.threeShotMuntjacCrossDurationMs = 1500, // 三槍：山羌圖每輪隨機左→右或右→左＋隨機垂直（僅判定線上方）；**一輪**歷時（ms）；值愈小移速愈快（每輪結束立刻下一輪）
    this.flashbangFlashPeriodMs = 100, // 閃光彈：白色遮罩變化週期，數值越小越急促
    this.flashbangMaxWhiteOpacity = 0.75, // 閃光彈：全幅白色遮罩最高不透明度
    this.lifeWaterSwayPeriodMs = 1000, // 大江大海江大海（lifeWater）：微動／拉向中央主要週期
    this.lifeWaterNudgeMaxPx = 16.0, // 大江大海江大海：基礎平移幹擾（px）
    this.lifeWaterTiltMaxRad = 0.11, // 大江大海江大海：額外傾角振幅（弧度）
    this.lifeWaterCenterPullMaxYFraction = 0.45, // 大江大海江大海：最高往上帶到接近畫面中央（佔舞台高度比）
    this.lifeWaterCenterJitterXFraction = 0.1, // 大江大海江大海：水平在螢寬的擺幅比（以中央為 0，左右晃）
  });

  final int initialLives;
  final int earlyTapCooldownMs;
  final int hitWindowMs;
  final int baseFallDurationMs;
  final double fallDurationJitterBase;
  final double fallDurationJitterRampPerSec;
  final double fallDurationJitterMax;
  final int minNoteFallDurationMs;
  final int maxNoteFallDurationMs;
  final int minSpawnGapMs;
  final int maxSpawnGapMs;
  final int minSpawnGapFloorMs;
  final int? maxActivePendingNotes;
  final double dualSpawnChance;
  final double difficultyRampPerSecond;
  final int? randomSeed;
  final Map<MotionType, double> motionFallJitterScales;
  final int maxComplexNotesOnScreen;
  final int minEasySpawnEveryNSpawns;
  final double dualSpawnBaseChance;
  final double dualSpawnRampPerSec;
  final double dualSpawnMaxChance;
  final List<MotionStageWeights> motionStageWeights;
  final List<NoteAssetVariant> attackVariants;
  final List<NoteAssetVariant> guardVariants;
  final int firstBackgroundChangeIntervalMs;
  final int backgroundChangeIntervalMs;
  final int debuffDurationMs;
  final int debuffUpcomingWarningLeadMs;
  final int threeShotMuntjacCrossDurationMs;
  final int flashbangFlashPeriodMs;
  final double flashbangMaxWhiteOpacity;
  final int lifeWaterSwayPeriodMs;
  final double lifeWaterNudgeMaxPx;
  final double lifeWaterTiltMaxRad;
  final double lifeWaterCenterPullMaxYFraction;
  final double lifeWaterCenterJitterXFraction;
}
