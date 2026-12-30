import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/monster.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:ethernia/domain/models/trait.dart';
import 'package:ethernia/domain/services/battle_resolver.dart';
import 'package:ethernia/domain/services/character_generator.dart';
import 'package:ethernia/domain/services/codex_service.dart';
import 'package:ethernia/domain/services/random_provider.dart';
import 'package:ethernia/domain/services/reincarnation_service.dart';
import 'package:ethernia/domain/services/reincarnation_shop_service.dart';
import 'package:flutter_test/flutter_test.dart';

Character _makeFreshHero({
  Stats stats = const Stats(
    strength: 10,
    vitality: 10,
    dexterity: 10,
    intelligence: 10,
    wisdom: 10,
  ),
  List<String> traitIds = const ['hard_worker'],
  List<String> inventory = const [],
}) {
  return Character(
    id: 'hardcore_1',
    name: '시련자',
    raceId: 'human',
    classId: 'warrior',
    age: 20,
    academyPhase: AcademyPhase.graduated,
    stats: stats,
    mainStats: const [StatType.strength, StatType.vitality],
    traitIds: traitIds,
    inventory: inventory,
    createdAt: DateTime.utc(2026, 12, 30),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Codex completion rewards & stingy run economy', () {
    test('awards stingy currency only once when reaching maxLevel', () async {
      final defs = await ContentRepository().loadCodexDefinitions();
      final defLevel2 = defs.firstWhere((d) => d.maxLevel == 2);
      const service = CodexService();
      final hero = _makeFreshHero();

      var account = AccountProgress.initial();

      // 1단계(발견)만 해금 시 보상 0
      final first = service.unlockOrAdvanceWithReward(
        account: account,
        entryId: defLevel2.entryId,
        category: defLevel2.category,
        discoverer: hero,
        historyNote: '발견',
        definition: defLevel2,
      );
      expect(first.currencyEarned, 0);
      expect(first.completedNow, isFalse);
      expect(first.account.reincarnationCurrency, 0);

      // 2단계(완성) 도달 시 소량(3) 1회 지급
      final completed = service.unlockOrAdvanceWithReward(
        account: first.account,
        entryId: defLevel2.entryId,
        category: defLevel2.category,
        discoverer: hero,
        historyNote: '완성',
        advanceIfUnlocked: true,
        definition: defLevel2,
      );
      expect(completed.completedNow, isTrue);
      expect(
        completed.currencyEarned,
        GameConfig.codexCompletionReward(defLevel2.maxLevel),
      );
      expect(completed.account.reincarnationCurrency, 3);
      expect(completed.account.rewardedCodexIds, contains(defLevel2.entryId));

      // 재방문 시 중복 지급 없음
      final repeat = service.unlockOrAdvanceWithReward(
        account: completed.account,
        entryId: defLevel2.entryId,
        category: defLevel2.category,
        discoverer: hero,
        historyNote: '재방문',
        advanceIfUnlocked: true,
        definition: defLevel2,
      );
      expect(repeat.currencyEarned, 0);
      expect(repeat.completedNow, isFalse);
      expect(repeat.account.reincarnationCurrency, 3);

      // JSON 직렬화 왕복 보존
      final restored = AccountProgress.fromJson(repeat.account.toJson());
      expect(restored.rewardedCodexIds, contains(defLevel2.entryId));
    });

    test('uses stingy run completion rewards', () {
      const service = ReincarnationService();
      expect(service.currencyRewardForStatus(RunStatus.died), 5);
      expect(service.currencyRewardForStatus(RunStatus.retired), 8);
      expect(service.currencyRewardForStatus(RunStatus.ended), 30);
    });
  });

  group('Reincarnation shop & trait rarity gating', () {
    test('purchases stat, hp efficiency, start gold, and enforces rarity order', () {
      const shop = ReincarnationShopService();
      const reincarnation = ReincarnationService();
      var account = AccountProgress(reincarnationCurrency: 300);

      // 전설은 희귀 해금 전 구매 불가
      expect(
        () => shop.purchase(
          account: account,
          upgradeId: ReincarnationShopService.unlockEpicTraitsId,
        ),
        throwsStateError,
      );

      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.statStrId,
      );
      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.hpEfficiencyId,
      );
      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.startGoldId,
      );
      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.reviveEfficiencyId,
      );
      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.unlockRareTraitsId,
      );
      account = shop.purchase(
        account: account,
        upgradeId: ReincarnationShopService.unlockEpicTraitsId,
      );

      expect(
        account.unlockedTraitRarities,
        containsAll([TraitRarity.common, TraitRarity.rare, TraitRarity.epic]),
      );

      final mods = shop.combatModifiersFor(account);
      expect(mods.vitHpMultiplierBonus, closeTo(0.4, 1e-9));
      expect(mods.reviveHealRatioBonus, closeTo(0.05, 1e-9));

      final applied = reincarnation.applyAndConsumeStartPerks(
        character: _makeFreshHero(),
        account: account,
      );
      expect(applied.character.stats.getValue(StatType.strength), closeTo(10.5, 1e-9));
      expect(applied.character.gold, 15);

      // 체력 효율 업그레이드가 전투 최대 HP에 반영됨 (VIT 10 * 0.4 = +4)
      final testMonster = _makeFreshMonster();
      final baseBattle = BattleResolver(randomProvider: RandomProvider(1))
          .resolveBattle(
            character: _makeFreshHero(),
            monster: testMonster,
          );
      final upgradedBattle = BattleResolver(randomProvider: RandomProvider(1))
          .resolveBattle(
            character: _makeFreshHero(),
            monster: testMonster,
            vitHpMultiplierBonus: mods.vitHpMultiplierBonus,
          );
      expect(upgradedBattle.playerMaxHp, baseBattle.playerMaxHp + 4);
    });

    test('rolls only common traits by default and expands after shop unlock', () async {
      final traits = await ContentRepository().loadTraits();

      final commonOnly = <TraitRarity>{};
      final withRare = <TraitRarity>{};
      final withEpic = <TraitRarity>{};
      for (var seed = 1; seed <= 80; seed++) {
        final generator = CharacterGenerator(randomProvider: RandomProvider(seed));
        commonOnly.add(generator.rollRandomTrait(traits).rarity);
        withRare.add(
          generator
              .rollRandomTrait(
                traits,
                unlockedRarities: const {TraitRarity.common, TraitRarity.rare},
              )
              .rarity,
        );
        withEpic.add(
          generator
              .rollRandomTrait(
                traits,
                unlockedRarities: const {
                  TraitRarity.common,
                  TraitRarity.rare,
                  TraitRarity.epic,
                },
              )
              .rarity,
        );
      }

      expect(commonOnly, equals({TraitRarity.common}));
      expect(withRare, contains(TraitRarity.rare));
      expect(withRare, isNot(contains(TraitRarity.epic)));
      expect(withEpic, contains(TraitRarity.epic));
    });
  });

  group('Extreme boss difficulty (Seoul 2033 feel)', () {
    test('fresh starter stats cannot defeat story or final bosses', () async {
      final monsters = await ContentRepository().loadMonsters();
      final byId = {for (final m in monsters) m.id: m};
      final fresh = _makeFreshHero();

      for (final bossId in [
        'ruin_golem',
        'frost_troll',
        'black_knight',
        'ancient_sentinel',
        'demon_commander',
        'demon_lord',
      ]) {
        for (final stance in [
          BattleStance.aggressive,
          BattleStance.defensive,
          BattleStance.evasive,
        ]) {
          final result = BattleResolver(randomProvider: RandomProvider(42))
              .resolveBattle(
                character: fresh,
                monster: byId[bossId]!,
                stance: stance,
              );
          expect(
            result.isVictory,
            isFalse,
            reason: 'Fresh hero unexpectedly beat $bossId with $stance',
          );
        }
      }
    });

    test('heavily upgraded roguelike hero can defeat demon lord', () async {
      final monsters = await ContentRepository().loadMonsters();
      final demonLord = monsters.firstWhere((m) => m.id == 'demon_lord');

      final veteran = _makeFreshHero(
        stats: const Stats(
          strength: 45,
          vitality: 40,
          dexterity: 28,
          intelligence: 20,
          wisdom: 22,
        ),
        traitIds: const ['sword_talent', 'indomitable_vitality', 'genius'],
        inventory: const ['healing_potion', 'immortal_herb', 'sacred_chalice'],
      );
      final result = BattleResolver(randomProvider: RandomProvider(7))
          .resolveBattle(
            character: veteran,
            monster: demonLord,
            stance: BattleStance.aggressive,
            bonusMaxHp: 120,
            vitHpMultiplierBonus: 3.6,
            atkMultiplierBonus: 0.8,
            defVitMultiplierBonus: 0.7,
            reviveHealRatioBonus: 0.25,
          );
      expect(result.isVictory, isTrue);
    });
  });
}

MonsterDefinition _makeFreshMonster() {
  return const MonsterDefinition(
    id: 'forest_slime',
    name: '숲 슬라임',
    description: '테스트용 슬라임',
    tier: 1,
    hp: 44,
    attack: 11,
    defense: 6,
    speed: 7,
    goldReward: 18,
    codexEntryId: 'monster_forest_slime',
  );
}
