import '../config/game_config.dart';
import '../models/character.dart';
import '../models/character_class.dart';
import '../models/chronicle_entry.dart';
import '../models/race.dart';
import '../models/stats.dart';
import '../models/trait.dart';
import 'random_provider.dart';

/// 캐릭터 생성 규칙을 담당하는 순수 도메인 서비스 (구상안 4장).
class CharacterGenerator {
  CharacterGenerator({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  /// 총합 [total], 각 능력치 범위 [min]~[max]를 만족하는 서로 다른 능력치 후보 [count]개를 생성한다.
  ///
  /// 확정 규칙:
  /// - 종족 보정치 없음
  /// - 기본 총합 50, 최소 6, 최대 15, 무작위 배분
  List<Stats> generateStatCandidates({
    int count = GameConfig.statCandidateCount,
    int total = GameConfig.initialStatTotal,
    int min = GameConfig.initialStatMin,
    int max = GameConfig.initialStatMax,
  }) {
    final statCount = StatType.values.length;
    if (count <= 0) {
      throw ArgumentError.value(count, 'count', 'Must be positive.');
    }
    if (min > max) {
      throw ArgumentError('min ($min) cannot be greater than max ($max).');
    }
    if (total < min * statCount || total > max * statCount) {
      throw ArgumentError(
        'Total ($total) is unreachable with $statCount stats in [$min, $max].',
      );
    }

    final candidates = <Stats>[];
    final seenKeys = <String>{};
    final maxAttempts = count * 100;
    var attempts = 0;

    while (candidates.length < count && attempts < maxAttempts) {
      attempts++;
      final candidate = _generateSingleCandidate(
        total: total,
        min: min,
        max: max,
      );
      final key = candidate.toDistributionKey();
      if (seenKeys.add(key)) {
        candidates.add(candidate);
      }
    }

    if (candidates.length < count) {
      throw StateError(
        'Could not generate $count distinct stat candidates within $maxAttempts attempts.',
      );
    }

    return candidates;
  }

  Stats _generateSingleCandidate({
    required int total,
    required int min,
    required int max,
  }) {
    final values = List<int>.filled(StatType.values.length, min);
    var remaining = total - (min * values.length);

    while (remaining > 0) {
      final eligibleIndices = <int>[];
      for (var i = 0; i < values.length; i++) {
        if (values[i] < max) {
          eligibleIndices.add(i);
        }
      }
      final pickedIndex = eligibleIndices[_random.nextInt(eligibleIndices.length)];
      values[pickedIndex]++;
      remaining--;
    }

    return Stats(
      strength: values[0].toDouble(),
      vitality: values[1].toDouble(),
      dexterity: values[2].toDouble(),
      intelligence: values[3].toDouble(),
      wisdom: values[4].toDouble(),
    );
  }

  /// 해금된 등급 풀에서 무작위 특성 1개를 추첨한다 (기본값: 일반 등급만).
  CharacterTrait rollRandomTrait(
    List<CharacterTrait> traitPool, {
    Set<TraitRarity> unlockedRarities = const {TraitRarity.common},
  }) {
    if (traitPool.isEmpty) {
      throw ArgumentError('Trait pool must not be empty.');
    }
    final allowed = unlockedRarities.isEmpty
        ? const {TraitRarity.common}
        : unlockedRarities;
    final eligible = traitPool
        .where((trait) => allowed.contains(trait.rarity))
        .toList();
    final pool = eligible.isNotEmpty ? eligible : traitPool;
    return _random.pickOne(pool);
  }

  /// 능력치가 초기 생성 규칙(총합 50, 각 6~15)을 만족하는지 검증한다.
  bool isValidInitialStats(
    Stats stats, {
    int total = GameConfig.initialStatTotal,
    int min = GameConfig.initialStatMin,
    int max = GameConfig.initialStatMax,
  }) {
    const epsilon = 1e-9;
    for (final type in StatType.values) {
      final value = stats.getValue(type);
      if (value < min - epsilon || value > max + epsilon) {
        return false;
      }
    }
    return (stats.total - total).abs() <= epsilon;
  }

  /// 검증을 통과한 새 캐릭터를 생성한다.
  ///
  /// 입학 나이는 [GameConfig.startingAge](15세)이며 아카데미 재학 상태로 시작한다.
  Character createCharacter({
    String? id,
    required String name,
    required Race race,
    required CharacterClass characterClass,
    required Stats selectedStats,
    required List<StatType> mainStats,
    required CharacterTrait trait,
    DateTime? createdAt,
  }) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Character name must not be empty.');
    }
    if (!isValidInitialStats(selectedStats)) {
      throw ArgumentError(
        'Selected stats must sum to ${GameConfig.initialStatTotal} with each stat in '
        '[${GameConfig.initialStatMin}, ${GameConfig.initialStatMax}]. Got: $selectedStats',
      );
    }

    final timestamp = createdAt ?? DateTime.now().toUtc();
    final characterId =
        id ?? 'char_${timestamp.microsecondsSinceEpoch}_${_random.nextInt(1 << 20).toRadixString(16)}';

    final admissionEntry = ChronicleEntry(
      age: GameConfig.startingAge,
      eventId: 'academy_admission',
      narrativeText:
          '${GameConfig.startingAge}세, ${race.name} ${characterClass.name} $trimmedName은(는) '
          '왕립 아카데미에 입학해 새로운 이야기를 시작했다.',
      timestamp: timestamp,
    );

    return Character(
      id: characterId,
      name: trimmedName,
      raceId: race.id,
      classId: characterClass.id,
      age: GameConfig.startingAge,
      academyPhase: AcademyPhase.enrolled,
      stats: selectedStats,
      mainStats: mainStats,
      traitIds: [trait.id],
      chronicle: [admissionEntry],
      createdAt: timestamp,
    );
  }
}
