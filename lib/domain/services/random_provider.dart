import 'dart:math';

/// 난수 생성을 한 곳에서 관리하기 위한 래퍼 (구상안 15.5).
///
/// 테스트 시 고정 시드를 주입해 동일한 결과를 재현할 수 있다.
class RandomProvider {
  RandomProvider([int? seed]) : _random = Random(seed);

  RandomProvider.fromRandom(this._random);

  final Random _random;

  int nextInt(int max) => _random.nextInt(max);

  double nextDouble() => _random.nextDouble();

  bool nextBool() => _random.nextBool();

  T pickOne<T>(List<T> items) {
    if (items.isEmpty) {
      throw ArgumentError('Cannot pick an element from an empty list.');
    }
    return items[_random.nextInt(items.length)];
  }
}
