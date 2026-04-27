import 'dart:math';

import 'package:dog_doing/features/game/data/game_models.dart';

class NoteAssetLibrary {
  const NoteAssetLibrary({
    required this.attackVariants,
    required this.guardVariants,
  });

  final List<NoteAssetVariant> attackVariants;
  final List<NoteAssetVariant> guardVariants;

  NoteAssetVariant pickVariant(NoteType type, Random random) {
    final variants = (type == NoteType.attack ? attackVariants : guardVariants)
        .where((variant) => variant.enabled)
        .toList();

    if (variants.isEmpty) {
      throw StateError('No enabled variants for $type');
    }

    final totalWeight = variants.fold<int>(0, (sum, variant) => sum + variant.weight);
    var pick = random.nextInt(totalWeight);
    for (final variant in variants) {
      pick -= variant.weight;
      if (pick < 0) {
        return variant;
      }
    }
    return variants.last;
  }

  NoteAssetVariant fallbackVariant(NoteType type) {
    final variants = type == NoteType.attack ? attackVariants : guardVariants;
    if (variants.isEmpty) {
      throw StateError('No variants configured for $type');
    }
    return variants.first;
  }
}
