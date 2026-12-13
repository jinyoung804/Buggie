enum FruitStage {
  healthy,
  eating,
  damaged,
}

class Fruit {
  final String id;
  final String name;
  final String imagePath;
  final int limitMinutes;
  final int damageDurationMinutes;

  const Fruit({
    required this.id,
    required this.name,
    required this.imagePath,
    required this.limitMinutes,
    required this.damageDurationMinutes,
  });
}

class FruitStateResult {
  final FruitStage stage;
  final double damageProgress;
  final int overMinutes;

  const FruitStateResult({
    required this.stage,
    required this.damageProgress,
    required this.overMinutes,
  });
}