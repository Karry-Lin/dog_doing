import 'dart:math';

import 'package:dog_doing/features/game/data/game_config.dart';
import 'package:dog_doing/features/game/data/game_models.dart';

class NoteSpawnSpec {
  const NoteSpawnSpec({
    required this.noteType,
    required this.motionType,
  });

  final NoteType noteType;
  final MotionType motionType;
}

class SpawnPlan {
  const SpawnPlan(this.spawns);

  final List<NoteSpawnSpec> spawns;
}

class SpawnDirector {
  SpawnDirector({required this.config, Random? random})
      : _random = random ?? (config.randomSeed == null ? Random() : Random(config.randomSeed));

  final GameConfig config;
  final Random _random;
  int _spawnCount = 0;
  int _recentComplexStreak = 0;

  SpawnPlan buildPlan({
    required int nowMs,
    required List<FallingNote> activeNotes,
    int? maxAdd,
  }) {
    final nowSec = nowMs ~/ 1000;
    final dualChance = (config.dualSpawnBaseChance + nowSec * config.dualSpawnRampPerSec)
        .clamp(config.dualSpawnBaseChance, config.dualSpawnMaxChance);
    final dual = _random.nextDouble() < dualChance;
    var count = dual ? 2 : 1;
    if (maxAdd != null) {
      if (maxAdd < 1) {
        return const SpawnPlan([]);
      }
      if (count > maxAdd) {
        count = maxAdd;
      }
    }
    final spawns = <NoteSpawnSpec>[];

    var complexUsedInThisPlan = 0;
    final existingComplex = activeNotes.where((note) => _isComplex(note.motionType)).length;

    for (var i = 0; i < count; i++) {
      final noteType = i == 0 ? NoteType.attack : NoteType.guard;
      final forcedEasyByCap = (existingComplex + complexUsedInThisPlan) >= config.maxComplexNotesOnScreen;
      final forcedEasyByStreak = _recentComplexStreak >= 2;
      final forcedEasyByCadence =
          config.minEasySpawnEveryNSpawns > 0 && (_spawnCount + 1) % config.minEasySpawnEveryNSpawns == 0;
      final forceEasy = forcedEasyByCap || forcedEasyByStreak || forcedEasyByCadence;

      var motion = _pickMotion(nowSec);
      if (forceEasy && _isComplex(motion)) {
        motion = _pickEasyMotion();
      }

      if (_isComplex(motion)) {
        if (complexUsedInThisPlan > 0) {
          motion = _pickEasyMotion();
        } else {
          complexUsedInThisPlan++;
        }
      }

      if (_isComplex(motion)) {
        _recentComplexStreak++;
      } else {
        _recentComplexStreak = 0;
      }

      spawns.add(NoteSpawnSpec(noteType: noteType, motionType: motion));
      _spawnCount++;
    }

    return SpawnPlan(spawns);
  }

  MotionType _pickMotion(int nowSec) {
    final stage = _pickStage(nowSec);
    final entries = stage.weights.entries.toList();
    final totalWeight = entries.fold<int>(0, (sum, entry) => sum + entry.value);
    var roll = _random.nextInt(totalWeight);
    for (final entry in entries) {
      final weight = entry.value;
      roll -= weight;
      if (roll < 0) {
        return entry.key;
      }
    }
    return entries.last.key;
  }

  MotionType _pickEasyMotion() {
    return MotionType.linear;
  }

  MotionStageWeights _pickStage(int nowSec) {
    MotionStageWeights current = config.motionStageWeights.first;
    for (final stage in config.motionStageWeights) {
      if (nowSec >= stage.startSecond) {
        current = stage;
      }
    }
    return current;
  }

  bool _isComplex(MotionType type) {
    return type == MotionType.wallBounce ||
        type == MotionType.pongBounce ||
        type == MotionType.snake ||
        type == MotionType.accel;
  }
}
