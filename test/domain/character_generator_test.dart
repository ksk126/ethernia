import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/character_class.dart';
import 'package:ethernia/domain/models/race.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/models/trait.dart';
import 'package:ethernia/domain/services/character_generator.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const human = Race(
    id: 'human',
    name: '인간',
    description: '테스트 인간',
    dialogueTag: 'race_human',
  );
  const warrior = CharacterClass(
    id: 'warrior',
    name: '전사',
    description: '테스트 전사',
    roleSummary: '물리',
  );
  final sampleTrait = CharacterTrait(
    id: 'genius',
    name: '천재',
    description: '모든 분야의 경험치 획득량 소폭 증가',
    rarity: TraitRarity.epic,
    effectTags: const ['exp_bonus_all'],
  );

  group('CharacterGenerator', () {
    test('produces reproducible candidates when given the same seed', () {
      final generatorA = CharacterGenerator(randomProvider: RandomProvider(42));
      final generatorB = CharacterGenerator(randomProvider: RandomProvider(42));

      expect(
        generatorA.generateStatCandidates(),
        equals(generatorB.generateStatCandidates()),
      );
    });

    test('always generates 3 distinct candidates summing to 50 within [6, 15]', () {
      for (var seed = 0; seed < 200; seed++) {
        final generator = CharacterGenerator(
          randomProvider: RandomProvider(seed),
        );
        final candidates = generator.generateStatCandidates();

        expect(candidates.length, GameConfig.statCandidateCount);

        final keys = candidates.map((stats) => stats.toDistributionKey()).toSet();
        expect(keys.length, GameConfig.statCandidateCount);

        for (final stats in candidates) {
          expect(stats.total, closeTo(GameConfig.initialStatTotal, 1e-9));
          expect(stats.displayTotal, GameConfig.initialStatTotal);
          for (final type in StatType.values) {
            final value = stats.getValue(type);
            expect(value, greaterThanOrEqualTo(GameConfig.initialStatMin));
            expect(value, lessThanOrEqualTo(GameConfig.initialStatMax));
          }
        }
      }
    });

    test('creates character at age 15 in academy with locked 2 main stats', () {
      final generator = CharacterGenerator(randomProvider: RandomProvider(7));
      final selectedStats = generator.generateStatCandidates().first;

      final character = generator.createCharacter(
        id: 'char_test',
        name: '  에드릭  ',
        race: human,
        characterClass: warrior,
        selectedStats: selectedStats,
        mainStats: const [StatType.strength, StatType.vitality],
        trait: sampleTrait,
        createdAt: DateTime.utc(2026, 12, 29),
      );

      expect(character.name, '에드릭');
      expect(character.age, GameConfig.startingAge);
      expect(character.academyPhase, AcademyPhase.enrolled);
      expect(character.stats, equals(selectedStats));
      expect(
        character.mainStats,
        equals(const [StatType.strength, StatType.vitality]),
      );
      expect(character.traitIds, equals(const ['genius']));
      expect(character.chronicle.length, 1);

      expect(
        () => character.mainStats.add(StatType.dexterity),
        throwsUnsupportedError,
      );
    });

    test('rejects invalid mainStats length or duplicates', () {
      final generator = CharacterGenerator(randomProvider: RandomProvider(1));
      const validStats = Stats(
        strength: 10,
        vitality: 10,
        dexterity: 10,
        intelligence: 10,
        wisdom: 10,
      );

      expect(
        () => generator.createCharacter(
          name: '테스트',
          race: human,
          characterClass: warrior,
          selectedStats: validStats,
          mainStats: const [StatType.strength],
          trait: sampleTrait,
        ),
        throwsArgumentError,
      );

      expect(
        () => generator.createCharacter(
          name: '테스트',
          race: human,
          characterClass: warrior,
          selectedStats: validStats,
          mainStats: const [StatType.strength, StatType.strength],
          trait: sampleTrait,
        ),
        throwsArgumentError,
      );
    });

    test('rejects stats outside min/max or not summing to 50', () {
      final generator = CharacterGenerator(randomProvider: RandomProvider(1));
      const outOfRange = Stats(
        strength: 5,
        vitality: 15,
        dexterity: 10,
        intelligence: 10,
        wisdom: 10,
      );
      const wrongTotal = Stats(
        strength: 10,
        vitality: 10,
        dexterity: 10,
        intelligence: 10,
        wisdom: 11,
      );

      expect(generator.isValidInitialStats(outOfRange), isFalse);
      expect(generator.isValidInitialStats(wrongTotal), isFalse);
      expect(
        () => generator.createCharacter(
          name: '테스트',
          race: human,
          characterClass: warrior,
          selectedStats: outOfRange,
          mainStats: const [StatType.strength, StatType.dexterity],
          trait: sampleTrait,
        ),
        throwsArgumentError,
      );
    });
  });
}
