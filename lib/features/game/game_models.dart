enum NoteType { attack, guard }

enum InputType { attack, guard }

/// 換背景時隨機觸發的減益效果，由 [GameConfig.debuffDurationMs] 控制持續時間。
enum DebuffType {
  /// `muntjac.png` 每輪隨機左→右或右→左橫掃，垂直位置每輪隨機且僅在判定線上方（[GameConfig.threeShotMuntjacCrossDurationMs] 一輪）
  threeShot,
  /// 全舞台白色閃爍
  flashbang,
  /// 大江大海江大海：角色劇烈位移／傾斜干擾；枚舉名 [lifeWater]
  lifeWater,
}

enum MotionType { linear, wallBounce, snake, accel, pongBounce }

class NoteAssetVariant {
  const NoteAssetVariant({
    required this.id,
    required this.noteType,
    required this.imageAssetPath,
    required this.spawnSfxAssetPath,
    this.weight = 1,
    this.enabled = true,
    this.imageSizeScale = 1.0,
  });

  final String id;
  final NoteType noteType;
  final String imageAssetPath;
  final String spawnSfxAssetPath;
  final int weight;
  final bool enabled;
  /// 圖的顯示倍率，乘在攻／防的基礎邏輯尺寸上（1.0 ＝ 以素材預設比例呈現）
  final double imageSizeScale;
}

class SpawnedNoteEvent {
  const SpawnedNoteEvent({
    required this.noteId,
    required this.noteType,
    required this.assetVariantId,
    required this.spawnSfxAssetPath,
  });

  final String noteId;
  final NoteType noteType;
  final String assetVariantId;
  final String spawnSfxAssetPath;
}

class FallingNote {
  FallingNote({
    required this.id,
    required this.type,
    required this.lane,
    required this.spawnMs,
    required this.targetMs,
    required this.motionType,
    required this.assetVariantId,
    required this.imageAssetPath,
    required this.spawnSfxAssetPath,
    this.motionSeed,
    this.imageSizeScale = 1.0,
    this.isResolved = false,
    this.isMissed = false,
    this.resolvedAtMs,
    this.resolvedProgress,
  });

  final String id;
  final NoteType type;
  final int lane;
  final int spawnMs;
  final int targetMs;
  final MotionType motionType;
  final String assetVariantId;
  final String imageAssetPath;
  final String spawnSfxAssetPath;
  final int? motionSeed;
  final double imageSizeScale;
  bool isResolved;
  bool isMissed;
  int? resolvedAtMs;
  double? resolvedProgress;
}
