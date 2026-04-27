import 'dart:math';

import 'package:dog_doing/features/game/data/game_config.dart';
import 'package:dog_doing/features/game/data/game_models.dart';
import 'package:dog_doing/features/game/data/note_asset_library.dart';
import 'package:dog_doing/features/game/presentation/motion_profiles.dart';
import 'package:dog_doing/features/game/presentation/spawn_director.dart';

class GameController {
  GameController({
    required this.config,
    Random? random,
    NoteAssetLibrary? assetLibrary,
    SpawnDirector? spawnDirector,
    MotionProfiles? motionProfiles,
  }) : _random = random ?? (config.randomSeed == null ? Random() : Random(config.randomSeed)),
       _assetLibrary =
           assetLibrary ??
           NoteAssetLibrary(
             attackVariants: config.attackVariants,
             guardVariants: config.guardVariants,
           ),
       _spawnDirector = spawnDirector ?? SpawnDirector(config: config),
       _motionProfiles = motionProfiles ?? const MotionProfiles(),
       lives = config.initialLives;

  final GameConfig config;
  final Random _random;
  final NoteAssetLibrary _assetLibrary;
  final SpawnDirector _spawnDirector;
  final MotionProfiles _motionProfiles;

  final List<FallingNote> notes = [];
  final List<SpawnedNoteEvent> spawnedEvents = [];
  int lives;
  /// 成功擊中攻擊音符次數（殺敵）。
  int killCount = 0;
  /// 成功擊中防禦音符次數（畫面顯示為「防疫」）。
  int guardHitCount = 0;
  int attackCooldownUntilMs = 0;
  int guardCooldownUntilMs = 0;
  int elapsedMs = 0;
  bool isGameOver = false;
  bool isRunning = false;
  int _nextSpawnMs = 0;
  int _idSeed = 0;

  double judgeLineY = 0.0;
  static const double startY = 48.0;
  static const double hitDistanceTolerance = 60.0;
  static const double missThreshold = 80.0;

  static const int _minLaneValue = 120;
  static const int _maxLaneValue = 880;

  void start({int nowMs = 0}) {
    isRunning = true;
    elapsedMs = nowMs;
    _nextSpawnMs = nowMs;
  }

  void updateJudgeLineY(double y) {
    judgeLineY = y;
  }

  void replaceNotes(List<FallingNote> newNotes) {
    notes
      ..clear()
      ..addAll(newNotes);
  }

  void handleInput(InputType input, {required int nowMs}) {
    if (_isInCooldown(input, nowMs)) return;

    final noteType = input == InputType.attack ? NoteType.attack : NoteType.guard;
    final target = _closestPending(noteType);
    if (target == null) return;

    final currentY = _calculateNoteY(target, nowMs);
    final distance = (currentY - judgeLineY).abs();

    if (distance <= hitDistanceTolerance) {
      target.isResolved = true;
      target.resolvedAtMs = nowMs;
      target.resolvedProgress = motionSnapshotFor(target, nowMs).normalizedY;
      if (input == InputType.attack) {
        killCount++;
      } else {
        guardHitCount++;
      }
      return;
    }

    if (currentY < judgeLineY - hitDistanceTolerance) {
      _setCooldown(input, nowMs + config.earlyTapCooldownMs);
    }
  }

  void tick({required int nowMs}) {
    if (isGameOver) return;
    elapsedMs = nowMs;

    // 產生音符邏輯
    if (isRunning && nowMs >= _nextSpawnMs) {
      spawnNotes(nowMs: nowMs);
      _nextSpawnMs = nowMs + _currentSpawnGapMs(nowMs: nowMs);
    }

    for (final note in notes.where((note) => !note.isResolved && !note.isMissed)) {
      final currentY = _calculateNoteY(note, nowMs);
      if (currentY > judgeLineY + missThreshold) {
        note.isMissed = true;
        lives = max(0, lives - 1);
      }
    }

    if (lives <= 0) {
      isGameOver = true;
      isRunning = false;
    }
  }

  double noteProgress(FallingNote note, int nowMs) {
    final total = note.targetMs - note.spawnMs;
    final elapsed = nowMs - note.spawnMs;
    if (total <= 0) return 1.0;
    return (elapsed / total);
  }

  MotionSnapshot motionSnapshotFor(FallingNote note, int nowMs) {
    return _motionProfiles.compute(
      motionType: note.motionType,
      progress: noteProgress(note, nowMs),
      seed: note.motionSeed ?? 0,
    );
  }

  void spawnNotes({required int nowMs}) {
    final pending = notes.where((note) => !note.isResolved && !note.isMissed).toList();
    final m = config.maxActivePendingNotes;
    final int? maxAdd = m == null ? null : (m - pending.length);
    if (maxAdd != null && maxAdd < 1) {
      return;
    }
    final plan = _spawnDirector.buildPlan(
      nowMs: nowMs,
      activeNotes: pending,
      maxAdd: maxAdd,
    );

    for (final spec in plan.spawns) {
      final jitterSalt = _idSeed;
      final variant = _assetLibrary.pickVariant(spec.noteType, _random);
      final d = _jitteredFallDurationMs(
        nowMs: nowMs,
        motionType: spec.motionType,
        jitterSalt: jitterSalt,
      );
      final targetMs = nowMs + d;
      final note = FallingNote(
        id: '${spec.noteType.name}-$nowMs-${_idSeed++}',
        type: spec.noteType,
        lane: _randomLaneValue(),
        spawnMs: nowMs,
        targetMs: targetMs,
        motionType: spec.motionType,
        assetVariantId: variant.id,
        imageAssetPath: variant.imageAssetPath,
        spawnSfxAssetPath: variant.spawnSfxAssetPath,
        motionSeed: _random.nextInt(1 << 30),
        imageSizeScale: variant.imageSizeScale,
      );
      notes.add(note);
      spawnedEvents.add(
        SpawnedNoteEvent(
          noteId: note.id,
          noteType: note.type,
          assetVariantId: note.assetVariantId,
          spawnSfxAssetPath: note.spawnSfxAssetPath,
        ),
      );
    }
  }

  int _jitteredFallDurationMs({
    required int nowMs,
    required MotionType motionType,
    required int jitterSalt,
  }) {
    final base = currentFallDurationMs(nowMs: nowMs);
    final nowSec = nowMs / 1000.0;
    var half = config.fallDurationJitterBase + nowSec * config.fallDurationJitterRampPerSec;
    if (half > config.fallDurationJitterMax) {
      half = config.fallDurationJitterMax;
    }
    final scale = config.motionFallJitterScales[motionType] ?? 1.0;
    half *= scale;
    final u = _fallJitter01(nowMs, motionType, jitterSalt);
    final m = 1.0 + (2.0 * u - 1.0) * half;
    return (base * m).round().clamp(
      config.minNoteFallDurationMs,
      config.maxNoteFallDurationMs,
    );
  }

  /// 穩定可重現的 0.0～1.0（不額外消耗 [Random] 序，避免攪動可重現 spawn 行為）
  double _fallJitter01(int nowMs, MotionType t, int jitterSalt) {
    final mix = config.randomSeed != null ? (config.randomSeed! & 0x7fffffff) : 0x2f6a9847;
    var h = 0x7fffffff & (nowMs ^ (nowMs << 10));
    h = 0x7fffffff & (h ^ (t.index * 0x47c1a9a7));
    h = 0x7fffffff & (h ^ (jitterSalt * 0x5bd1e995));
    h = 0x7fffffff & (h ^ mix);
    h = h * 1103515245 + 12345;
    h = 0x7fffffff & h;
    h = h * 1103515245 + 12345;
    h = 0x7fffffff & h;
    return h / 2147483647.0;
  }

  double currentDifficulty({required int nowMs}) => 1 + (nowMs / 1000) * config.difficultyRampPerSecond;

  int currentFallDurationMs({required int nowMs}) {
    final factor = currentDifficulty(nowMs: nowMs);
    final duration = (config.baseFallDurationMs / factor).round();
    return duration.clamp(900, config.baseFallDurationMs);
  }

  double currentDualSpawnChance({required int nowMs}) {
    final boosted = config.dualSpawnBaseChance + (nowMs / 1000) * config.dualSpawnRampPerSec;
    return boosted.clamp(config.dualSpawnBaseChance, config.dualSpawnMaxChance);
  }

  int get activeComplexCount =>
      notes.where((note) => !note.isResolved && !note.isMissed && _isComplex(note.motionType)).length;

  List<SpawnedNoteEvent> consumeSpawnEvents() {
    final events = List<SpawnedNoteEvent>.from(spawnedEvents);
    spawnedEvents.clear();
    return events;
  }

  void debugGameOverForTest() {
    lives = 0;
    isGameOver = true;
    isRunning = false;
  }

  double noteDrawXNormalized(FallingNote note, int nowMs) {
    final snapshot = motionSnapshotFor(note, nowMs);
    final laneBase = (note.lane / 1000).clamp(0.1, 0.9);
    if (note.motionType == MotionType.wallBounce ||
        note.motionType == MotionType.pongBounce ||
        note.motionType == MotionType.snake) {
      return snapshot.normalizedX;
    }
    return laneBase;
  }

  double noteDrawYNormalized(FallingNote note, int nowMs) {
    return motionSnapshotFor(note, nowMs).normalizedY;
  }

  double _calculateNoteY(FallingNote note, int nowMs) {
    final normalizedY = noteDrawYNormalized(note, nowMs);
    return startY + (judgeLineY - startY) * normalizedY;
  }

  FallingNote? _closestPending(NoteType type) {
    FallingNote? candidate;
    for (final note in notes.where((note) => note.type == type && !note.isResolved && !note.isMissed)) {
      if (candidate == null) {
        candidate = note;
        continue;
      }
      if (note.targetMs < candidate.targetMs) {
        candidate = note;
      }
    }
    return candidate;
  }

  void _setCooldown(InputType input, int value) {
    if (input == InputType.attack) {
      attackCooldownUntilMs = value;
    } else {
      guardCooldownUntilMs = value;
    }
  }

  bool _isInCooldown(InputType input, int nowMs) {
    return input == InputType.attack ? nowMs < attackCooldownUntilMs : nowMs < guardCooldownUntilMs;
  }

  int _currentSpawnGapMs({required int nowMs}) {
    final factor = currentDifficulty(nowMs: nowMs);
    final floor = min(config.minSpawnGapFloorMs, config.minSpawnGapMs);
    final minGap = (config.minSpawnGapMs / factor).round().clamp(floor, config.minSpawnGapMs);
    final maxGap = (config.maxSpawnGapMs / factor).round().clamp(minGap, config.maxSpawnGapMs);
    final range = maxGap - minGap;
    return range <= 0 ? minGap : minGap + _random.nextInt(range + 1);
  }

  int _randomLaneValue() => _minLaneValue + _random.nextInt(_maxLaneValue - _minLaneValue + 1);

  bool _isComplex(MotionType type) {
    return type == MotionType.wallBounce ||
        type == MotionType.pongBounce ||
        type == MotionType.snake ||
        type == MotionType.accel;
  }
}
