import 'dart:math';

import '../config/game_config.dart';
import '../models/character.dart';
import '../models/monster.dart';
import 'random_provider.dart';

/// 전투 전 선택 가능한 전술 태세 (구상안 9.2).
enum BattleStance {
  aggressive('aggressive', '공격 (정면 돌파)', '공격력 +20%, 방어력 -15%'),
  defensive('defensive', '방어 (신중한 방어)', '방어력 +25%, 공격력 -10%'),
  evasive('evasive', '회피 (회피 · 기습)', '행동 순서 우위, 회피 확률 상승'),
  retreat('retreat', '후퇴 시도', '전투를 피하고 이탈을 시도합니다.');

  const BattleStance(this.id, this.label, this.description);

  final String id;
  final String label;
  final String description;
}

enum BattleOutcomeType {
  victory('승리'),
  defeat('패배'),
  escaped('도주');

  const BattleOutcomeType(this.label);

  final String label;
}

enum BattleActor { player, monster, system }

/// 턴별 연출과 이펙트를 결정하는 구조화 액션 타입.
enum BattleActionType {
  intro,
  playerAttack,
  monsterAttack,
  playerDefend,
  playerDodge,
  playerRevive,
  retreatSuccess,
  retreatFail,
  summary,
}

class BattleLogEntry {
  const BattleLogEntry({
    required this.turn,
    required this.message,
    this.actionType = BattleActionType.summary,
    this.actor = BattleActor.system,
    this.damage = 0,
    this.playerHpAfter,
    this.monsterHpAfter,
  });

  final int turn;
  final String message;
  final BattleActionType actionType;
  final BattleActor actor;
  final int damage;
  final int? playerHpAfter;
  final int? monsterHpAfter;
}

class BattleResult {
  BattleResult({
    required this.monster,
    required this.stance,
    required this.outcome,
    required this.playerRemainingHp,
    required this.playerMaxHp,
    required this.monsterRemainingHp,
    required this.goldReward,
    required List<BattleLogEntry> logs,
    List<String> consumedReviveItems = const [],
  }) : logs = List.unmodifiable(logs),
       consumedReviveItems = List.unmodifiable(consumedReviveItems);

  final MonsterDefinition monster;
  final BattleStance stance;
  final BattleOutcomeType outcome;
  final int playerRemainingHp;
  final int playerMaxHp;
  final int monsterRemainingHp;
  final int goldReward;
  final List<BattleLogEntry> logs;
  final List<String> consumedReviveItems;

  bool get isVictory => outcome == BattleOutcomeType.victory;
}

/// 능력치·직업·전술 태세 기반 자동 전투 시뮬레이터 (구상안 9장).
class BattleResolver {
  BattleResolver({RandomProvider? randomProvider})
    : _random = randomProvider ?? RandomProvider();

  final RandomProvider _random;

  BattleResult resolveBattle({
    required Character character,
    required MonsterDefinition monster,
    BattleStance stance = BattleStance.aggressive,
    int bonusMaxHp = 0,
    double vitHpMultiplierBonus = 0.0,
    double atkMultiplierBonus = 0.0,
    double defVitMultiplierBonus = 0.0,
    double reviveHealRatioBonus = 0.0,
  }) {
    final scaledMonster = monster.scaledForAge(character.age);
    final logs = <BattleLogEntry>[];
    final maxPlayerHp =
        (GameConfig.basePlayerHp +
                character.stats.vitality *
                    (GameConfig.baseVitHpMultiplier + vitHpMultiplierBonus) +
                character.stats.wisdom * GameConfig.baseWisHpMultiplier +
                bonusMaxHp)
            .round();
    final maxMonsterHp = scaledMonster.hp.round();

    // 인벤토리 내 체력 자동 부활 아이템 준비 (저렴한 순으로 먼저 사용).
    final availableRevives = <String>[];
    for (final itemId in GameConfig.reviveItemHealRatios.keys) {
      final count = character.inventory.where((i) => i == itemId).length;
      for (var c = 0; c < count; c++) {
        availableRevives.add(itemId);
      }
    }
    final consumedRevives = <String>[];

    if (stance == BattleStance.retreat) {
      final escapeChance = (0.45 +
              (character.stats.dexterity - scaledMonster.speed) * 0.05)
          .clamp(0.2, 0.9);
      if (_random.nextDouble() < escapeChance) {
        logs.add(
          BattleLogEntry(
            turn: 1,
            actionType: BattleActionType.retreatSuccess,
            actor: BattleActor.player,
            playerHpAfter: maxPlayerHp,
            monsterHpAfter: maxMonsterHp,
            message: '${scaledMonster.name}의 시선을 따돌리고 무사히 후퇴했습니다.',
          ),
        );
        return BattleResult(
          monster: scaledMonster,
          stance: stance,
          outcome: BattleOutcomeType.escaped,
          playerRemainingHp: maxPlayerHp,
          playerMaxHp: maxPlayerHp,
          monsterRemainingHp: maxMonsterHp,
          goldReward: 0,
          logs: logs,
        );
      }
      logs.add(
        BattleLogEntry(
          turn: 1,
          actionType: BattleActionType.retreatFail,
          actor: BattleActor.player,
          playerHpAfter: maxPlayerHp,
          monsterHpAfter: maxMonsterHp,
          message: '후퇴에 실패해 ${scaledMonster.name}와(과) 교전에 휘말렸습니다!',
        ),
      );
    }

    var playerHp = maxPlayerHp.toDouble();
    var monsterHp = scaledMonster.hp;

    final isMagicClass =
        character.classId == 'mage' || character.classId == 'cleric';
    final offensiveStat = isMagicClass
        ? max(character.stats.intelligence, character.stats.wisdom)
        : max(character.stats.strength, character.stats.dexterity * 0.9);

    var promoAtkBonus = 0.0;
    var promoDefBonus = 0.0;
    if (character.promotedClassId != null) {
      promoAtkBonus = switch (character.promotedClassId) {
        'kingdom_knight' => 0.25,
        'arch_scholar' => 0.28,
        'master_artificer' => 0.24,
        'high_priest' => 0.22,
        _ => 0.2,
      };
      promoDefBonus = switch (character.promotedClassId) {
        'kingdom_knight' => 0.2,
        'arch_scholar' => 0.15,
        'master_artificer' => 0.22,
        'high_priest' => 0.25,
        _ => 0.15,
      };
    }

    if (character.academyTitles.contains('title_promising_warrior') ||
        character.academyTitles.contains('title_promising_mage') ||
        character.academyTitles.contains('title_promising_engineer') ||
        character.academyTitles.contains('title_promising_cleric')) {
      promoAtkBonus += 0.08;
      promoDefBonus += 0.06;
    }
    if (character.academyTitles.contains('title_promising_explorer')) {
      promoDefBonus += 0.05;
    }

    var playerAtk =
        offensiveStat *
            (GameConfig.baseAtkMultiplier +
                atkMultiplierBonus +
                promoAtkBonus) +
        character.inventory.length * 0.8;
    var playerDef =
        character.stats.vitality *
            (GameConfig.baseDefVitMultiplier +
                defVitMultiplierBonus +
                promoDefBonus) +
        character.stats.wisdom * 0.15;
    var playerSpeed = character.stats.dexterity;
    var dodgeChance = (0.06 + character.stats.dexterity * 0.008).clamp(0.05, 0.35);

    if (character.traitIds.contains('sword_talent') && !isMagicClass) {
      playerAtk *= 1.1;
    }
    if (character.traitIds.contains('mana_affinity') && isMagicClass) {
      playerAtk *= 1.1;
    }
    if (character.traitIds.contains('indomitable_vitality')) {
      playerDef *= 1.12;
    }

    switch (stance) {
      case BattleStance.aggressive:
        playerAtk *= 1.2;
        playerDef *= 0.85;
      case BattleStance.defensive:
        playerAtk *= 0.9;
        playerDef *= 1.25;
      case BattleStance.evasive:
        playerSpeed += 4;
        dodgeChance = (dodgeChance + 0.12).clamp(0.05, 0.5);
      case BattleStance.retreat:
        playerDef *= 0.9;
    }

    final playerFirst = playerSpeed >= scaledMonster.speed;
    logs.add(
      BattleLogEntry(
        turn: 0,
        actionType: BattleActionType.intro,
        actor: BattleActor.system,
        playerHpAfter: maxPlayerHp,
        monsterHpAfter: maxMonsterHp,
        message:
            '${character.name} vs ${scaledMonster.name} 조우! '
            '(${playerFirst ? '선제 공격' : '적 선제 공격'} · 위협 ×${MonsterDefinition.ageScaleFactor(character.age).toStringAsFixed(2)})',
      ),
    );

    for (var turn = 1; turn <= GameConfig.maxBattleTurns; turn++) {
      if (playerFirst) {
        monsterHp = _performPlayerAttack(
          logs: logs,
          turn: turn,
          playerName: character.name,
          monsterName: scaledMonster.name,
          atk: playerAtk,
          monsterDef: scaledMonster.defense,
          monsterHp: monsterHp,
          playerHp: playerHp,
        );
        if (monsterHp <= 0) break;

        playerHp = _performMonsterAttack(
          logs: logs,
          turn: turn,
          playerName: character.name,
          monsterName: scaledMonster.name,
          monsterAtk: scaledMonster.attack,
          playerDef: playerDef,
          dodgeChance: dodgeChance,
          isDefensiveStance: stance == BattleStance.defensive,
          playerHp: playerHp,
          monsterHp: monsterHp,
        );
        if (playerHp <= 0) {
          playerHp = _tryAutoRevive(
            logs: logs,
            turn: turn,
            playerName: character.name,
            maxPlayerHp: maxPlayerHp,
            monsterHp: monsterHp,
            availableRevives: availableRevives,
            consumedRevives: consumedRevives,
            reviveHealRatioBonus: reviveHealRatioBonus,
          );
          if (playerHp <= 0) break;
        }
      } else {
        playerHp = _performMonsterAttack(
          logs: logs,
          turn: turn,
          playerName: character.name,
          monsterName: scaledMonster.name,
          monsterAtk: scaledMonster.attack,
          playerDef: playerDef,
          dodgeChance: dodgeChance,
          isDefensiveStance: stance == BattleStance.defensive,
          playerHp: playerHp,
          monsterHp: monsterHp,
        );
        if (playerHp <= 0) {
          playerHp = _tryAutoRevive(
            logs: logs,
            turn: turn,
            playerName: character.name,
            maxPlayerHp: maxPlayerHp,
            monsterHp: monsterHp,
            availableRevives: availableRevives,
            consumedRevives: consumedRevives,
            reviveHealRatioBonus: reviveHealRatioBonus,
          );
          if (playerHp <= 0) break;
        }

        monsterHp = _performPlayerAttack(
          logs: logs,
          turn: turn,
          playerName: character.name,
          monsterName: scaledMonster.name,
          atk: playerAtk,
          monsterDef: scaledMonster.defense,
          monsterHp: monsterHp,
          playerHp: playerHp,
        );
        if (monsterHp <= 0) break;
      }
    }

    final outcome = monsterHp <= 0
        ? BattleOutcomeType.victory
        : BattleOutcomeType.defeat;
    final goldReward = outcome == BattleOutcomeType.victory
        ? scaledMonster.goldReward
        : 0;
    final finalPlayerHp = max(0, playerHp.round());
    final finalMonsterHp = max(0, monsterHp.round());

    if (outcome == BattleOutcomeType.victory) {
      logs.add(
        BattleLogEntry(
          turn: GameConfig.maxBattleTurns,
          actionType: BattleActionType.summary,
          actor: BattleActor.system,
          playerHpAfter: finalPlayerHp,
          monsterHpAfter: finalMonsterHp,
          message: '${scaledMonster.name} 처치 완료! 보상 골드 +$goldReward',
        ),
      );
    } else if (playerHp <= 0) {
      logs.add(
        BattleLogEntry(
          turn: GameConfig.maxBattleTurns,
          actionType: BattleActionType.summary,
          actor: BattleActor.system,
          playerHpAfter: finalPlayerHp,
          monsterHpAfter: finalMonsterHp,
          message: '${character.name}이(가) 쓰러졌습니다...',
        ),
      );
    } else {
      logs.add(
        BattleLogEntry(
          turn: GameConfig.maxBattleTurns,
          actionType: BattleActionType.summary,
          actor: BattleActor.system,
          playerHpAfter: finalPlayerHp,
          monsterHpAfter: finalMonsterHp,
          message: '장기전 끝에 승부를 내지 못하고 밀려났습니다.',
        ),
      );
    }

    return BattleResult(
      monster: scaledMonster,
      stance: stance,
      outcome: outcome,
      playerRemainingHp: finalPlayerHp,
      playerMaxHp: maxPlayerHp,
      monsterRemainingHp: finalMonsterHp,
      goldReward: goldReward,
      logs: logs,
      consumedReviveItems: consumedRevives,
    );
  }

  double _tryAutoRevive({
    required List<BattleLogEntry> logs,
    required int turn,
    required String playerName,
    required int maxPlayerHp,
    required double monsterHp,
    required List<String> availableRevives,
    required List<String> consumedRevives,
    double reviveHealRatioBonus = 0.0,
  }) {
    if (availableRevives.isEmpty) return 0;
    final itemId = availableRevives.removeAt(0);
    consumedRevives.add(itemId);
    final baseRatio = GameConfig.reviveItemHealRatios[itemId] ?? 0.5;
    final ratio = (baseRatio + reviveHealRatioBonus).clamp(0.1, 1.0);
    final itemLabel = GameConfig.reviveItemLabels[itemId] ?? itemId;
    final restoredHp = max(1, (maxPlayerHp * ratio).round());
    logs.add(
      BattleLogEntry(
        turn: turn,
        actionType: BattleActionType.playerRevive,
        actor: BattleActor.player,
        damage: 0,
        playerHpAfter: restoredHp,
        monsterHpAfter: max(0, monsterHp.round()),
        message:
            '위기의 순간! [$itemLabel]이(가) 자동 사용되어 $playerName이(가) 다시 일어섰다! (HP $restoredHp 회복)',
      ),
    );
    return restoredHp.toDouble();
  }

  double _performPlayerAttack({
    required List<BattleLogEntry> logs,
    required int turn,
    required String playerName,
    required String monsterName,
    required double atk,
    required double monsterDef,
    required double monsterHp,
    required double playerHp,
  }) {
    final variance = 0.85 + _random.nextDouble() * 0.3;
    final damage = max(2.0, (atk * variance) - (monsterDef * 0.45)).round();
    final remaining = monsterHp - damage;
    final displayRemaining = max(0, remaining.round());
    logs.add(
      BattleLogEntry(
        turn: turn,
        actionType: BattleActionType.playerAttack,
        actor: BattleActor.player,
        damage: damage,
        playerHpAfter: max(0, playerHp.round()),
        monsterHpAfter: displayRemaining,
        message: '$playerName의 공격! $monsterName에게 $damage 피해 (남은 HP $displayRemaining)',
      ),
    );
    return remaining;
  }

  double _performMonsterAttack({
    required List<BattleLogEntry> logs,
    required int turn,
    required String playerName,
    required String monsterName,
    required double monsterAtk,
    required double playerDef,
    required double dodgeChance,
    required bool isDefensiveStance,
    required double playerHp,
    required double monsterHp,
  }) {
    if (_random.nextDouble() < dodgeChance) {
      logs.add(
        BattleLogEntry(
          turn: turn,
          actionType: BattleActionType.playerDodge,
          actor: BattleActor.player,
          damage: 0,
          playerHpAfter: max(0, playerHp.round()),
          monsterHpAfter: max(0, monsterHp.round()),
          message: '$monsterName의 공격을 $playerName이(가) 회피했습니다!',
        ),
      );
      return playerHp;
    }

    final variance = 0.85 + _random.nextDouble() * 0.3;
    final damage = max(1.0, (monsterAtk * variance) - (playerDef * 0.55)).round();
    final remaining = playerHp - damage;
    final displayRemaining = max(0, remaining.round());
    final actionType = isDefensiveStance
        ? BattleActionType.playerDefend
        : BattleActionType.monsterAttack;
    final message = isDefensiveStance
        ? '$playerName이(가) 방어로 버텼다! $monsterName에게 $damage 피해 (남은 HP $displayRemaining)'
        : '$monsterName의 반격! $playerName이(가) $damage 피해 (남은 HP $displayRemaining)';

    logs.add(
      BattleLogEntry(
        turn: turn,
        actionType: actionType,
        actor: isDefensiveStance ? BattleActor.player : BattleActor.monster,
        damage: damage,
        playerHpAfter: displayRemaining,
        monsterHpAfter: max(0, monsterHp.round()),
        message: message,
      ),
    );
    return remaining;
  }
}
