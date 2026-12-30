import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/services/battle_resolver.dart';
import 'battle_sprite_registry.dart';
import 'pixel_sprite_widget.dart';

/// 전투 전술 선택 화면 상단 등에 표시하는 정적 `{직업별 도트} vs {몬스터 도트}` 프리뷰.
class BattlePreviewArena extends StatelessWidget {
  const BattlePreviewArena({
    super.key,
    required this.playerName,
    required this.classId,
    required this.monsterId,
    required this.monsterName,
  });

  final String playerName;
  final String classId;
  final String monsterId;
  final String monsterName;

  @override
  Widget build(BuildContext context) {
    final playerSprite = BattleSpriteRegistry.forClass(classId);
    final monsterSprite = BattleSpriteRegistry.forMonster(monsterId);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F2235), Color(0xFF11131F)],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF6B5D41)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          Column(
            children: [
              BattleSpriteWidget(spec: playerSprite, size: 68),
              const SizedBox(height: 6),
              Text(
                playerName,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE8DCC3),
                ),
              ),
              Text(
                playerSprite.label,
                style: const TextStyle(fontSize: 11, color: Color(0xFFB99B61)),
              ),
            ],
          ),
          const Text(
            'VS',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              color: Color(0xFFD97757),
            ),
          ),
          Column(
            children: [
              BattleSpriteWidget(
                spec: monsterSprite,
                size: 68,
                flipHorizontal: true,
              ),
              const SizedBox(height: 6),
              Text(
                monsterName,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFE8DCC3),
                ),
              ),
              const Text(
                '상대 마물',
                style: TextStyle(fontSize: 11, color: Colors.white54),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 턴별 공격·방어·회피 이펙트를 재생하는 전투 스테이지.
///
/// [onFinish]는 전투 연출 완료 또는 사용자가 `전투 스킵`을 눌렀을 때 호출된다.
class BattleStageView extends StatefulWidget {
  const BattleStageView({
    super.key,
    required this.playerName,
    required this.classId,
    required this.battleResult,
    required this.onFinish,
    this.turnDuration = const Duration(milliseconds: 800),
  });

  final String playerName;
  final String classId;
  final BattleResult battleResult;
  final VoidCallback onFinish;
  final Duration turnDuration;

  @override
  State<BattleStageView> createState() => _BattleStageViewState();
}

class _BattleStageViewState extends State<BattleStageView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _effectController;
  Timer? _turnTimer;
  int _visibleIndex = 0;
  bool _finishedPlayback = false;

  @override
  void initState() {
    super.initState();
    _effectController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    if (widget.battleResult.logs.isNotEmpty) {
      _effectController.forward(from: 0);
      _scheduleNextStep();
    } else {
      _finishedPlayback = true;
    }
  }

  void _scheduleNextStep() {
    _turnTimer?.cancel();
    if (_visibleIndex >= widget.battleResult.logs.length - 1) {
      setState(() {
        _finishedPlayback = true;
      });
      return;
    }
    _turnTimer = Timer(widget.turnDuration, () {
      if (!mounted) return;
      setState(() {
        _visibleIndex++;
      });
      _effectController.forward(from: 0);
      _scheduleNextStep();
    });
  }

  void _skipToResult() {
    _turnTimer?.cancel();
    widget.onFinish();
  }

  @override
  void dispose() {
    _turnTimer?.cancel();
    _effectController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.battleResult.logs;
    final currentEntry = logs.isEmpty
        ? null
        : logs[_visibleIndex.clamp(0, logs.length - 1)];
    final playerMaxHp = widget.battleResult.playerMaxHp;
    final monsterMaxHp = widget.battleResult.monster.hp.round();

    final playerHp = currentEntry?.playerHpAfter ?? playerMaxHp;
    final monsterHp = currentEntry?.monsterHpAfter ?? monsterMaxHp;

    final playerSprite = BattleSpriteRegistry.forClass(widget.classId);
    final monsterSprite = BattleSpriteRegistry.forMonster(
      widget.battleResult.monster.id,
    );

    final shownLogs = logs
        .take((_visibleIndex + 1).clamp(0, logs.length))
        .toList()
        .reversed
        .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFD97757).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _finishedPlayback ? '전투 종료' : '전투 진행 중',
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFFD97757),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Spacer(),
            if (currentEntry != null && currentEntry.turn > 0)
              Text(
                '${currentEntry.turn}턴',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFB99B61),
                  fontWeight: FontWeight.bold,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedBuilder(
          animation: _effectController,
          builder: (context, child) {
            final t = _effectController.value;
            final pulse = (1.0 - (t - 0.5).abs() * 2.0).clamp(0.0, 1.0);
            final action = currentEntry?.actionType ?? BattleActionType.intro;

            double playerOffsetX = 0;
            double monsterOffsetX = 0;
            double playerOpacity = 1.0;
            Color? playerFlash;
            Color? monsterFlash;
            bool showPlayerShield = false;
            bool showPlayerRevive = false;
            String? playerPopup;
            Color playerPopupColor = const Color(0xFFD97757);
            String? monsterPopup;
            Color monsterPopupColor = const Color(0xFFD97757);
            bool showPlayerSlash = false;
            bool showMonsterSlash = false;

            switch (action) {
              case BattleActionType.playerAttack:
                playerOffsetX = 28 * pulse;
                monsterOffsetX = 6 * pulse;
                monsterFlash = Colors.redAccent.withValues(alpha: 0.35 * pulse);
                showMonsterSlash = pulse > 0.1;
                monsterPopup = '-${currentEntry!.damage}';
              case BattleActionType.monsterAttack:
                monsterOffsetX = -28 * pulse;
                playerOffsetX = -6 * pulse;
                playerFlash = Colors.redAccent.withValues(alpha: 0.35 * pulse);
                showPlayerSlash = pulse > 0.1;
                playerPopup = '-${currentEntry!.damage}';
              case BattleActionType.playerDefend:
                monsterOffsetX = -18 * pulse;
                showPlayerShield = true;
                playerFlash = const Color(0xFF7FD9FF)
                    .withValues(alpha: 0.25 * pulse);
                playerPopup = '방어! -${currentEntry!.damage}';
                playerPopupColor = const Color(0xFF7FD9FF);
              case BattleActionType.playerDodge:
                monsterOffsetX = -22 * pulse;
                playerOffsetX = -22 * pulse;
                playerOpacity = 1.0 - (0.55 * pulse);
                playerPopup = '회피!';
                playerPopupColor = const Color(0xFF8CC59A);
              case BattleActionType.playerRevive:
                showPlayerRevive = true;
                playerFlash = const Color(0xFF8CE99A)
                    .withValues(alpha: 0.38 * pulse);
                playerPopup = '부활! HP ${currentEntry!.playerHpAfter ?? ''}';
                playerPopupColor = const Color(0xFFFFE066);
              case BattleActionType.retreatSuccess:
                playerOffsetX = -30 * pulse;
                playerOpacity = 1.0 - (0.45 * pulse);
                playerPopup = '후퇴 성공!';
                playerPopupColor = const Color(0xFF8AA4D6);
              case BattleActionType.retreatFail:
                playerOffsetX = -10 * pulse;
                playerPopup = '후퇴 실패!';
                playerPopupColor = const Color(0xFFD97757);
              case BattleActionType.intro:
              case BattleActionType.summary:
                break;
            }

            return Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF212438), Color(0xFF10121B)],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF6B5D41)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _CombatantColumn(
                      name: widget.playerName,
                      subtitle: playerSprite.label,
                      hp: playerHp,
                      maxHp: playerMaxHp,
                      barColor: const Color(0xFF6B9E78),
                      sprite: BattleSpriteWidget(spec: playerSprite, size: 74),
                      offsetX: playerOffsetX,
                      opacity: playerOpacity,
                      flashColor: playerFlash,
                      showShield: showPlayerShield,
                      showRevive: showPlayerRevive,
                      showSlash: showPlayerSlash,
                      popupText: playerPopup,
                      popupColor: playerPopupColor,
                      popupLift: 12 * t,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      'VS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFD97757),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _CombatantColumn(
                      name: widget.battleResult.monster.name,
                      subtitle: '상대 마물',
                      hp: monsterHp,
                      maxHp: monsterMaxHp,
                      barColor: const Color(0xFFD97757),
                      sprite: BattleSpriteWidget(
                        spec: monsterSprite,
                        size: 74,
                        flipHorizontal: true,
                      ),
                      offsetX: monsterOffsetX,
                      opacity: 1.0,
                      flashColor: monsterFlash,
                      showShield: false,
                      showRevive: false,
                      showSlash: showMonsterSlash,
                      popupText: monsterPopup,
                      popupColor: monsterPopupColor,
                      popupLift: 12 * t,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          height: 130,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF10121B),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: ListView.builder(
            itemCount: shownLogs.length,
            itemBuilder: (context, index) {
              final entry = shownLogs[index];
              final isLatest = index == 0;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  entry.turn == 0
                      ? entry.message
                      : '[${entry.turn}턴] ${entry.message}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isLatest
                        ? const Color(0xFFE8DCC3)
                        : Colors.white54,
                    fontWeight: isLatest ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            if (!_finishedPlayback)
              OutlinedButton.icon(
                onPressed: _skipToResult,
                icon: const Icon(Icons.skip_next_rounded, size: 18),
                label: const Text('전투 스킵'),
              ),
            const Spacer(),
            FilledButton(
              onPressed: _skipToResult,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB99B61),
                foregroundColor: const Color(0xFF10121B),
              ),
              child: Text(
                _finishedPlayback ? '결과 보고 보기' : '바로 결과 보기',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CombatantColumn extends StatelessWidget {
  const _CombatantColumn({
    required this.name,
    required this.subtitle,
    required this.hp,
    required this.maxHp,
    required this.barColor,
    required this.sprite,
    required this.offsetX,
    required this.opacity,
    required this.showShield,
    required this.showRevive,
    required this.showSlash,
    required this.popupColor,
    required this.popupLift,
    this.flashColor,
    this.popupText,
  });

  final String name;
  final String subtitle;
  final int hp;
  final int maxHp;
  final Color barColor;
  final Widget sprite;
  final double offsetX;
  final double opacity;
  final Color? flashColor;
  final bool showShield;
  final bool showRevive;
  final bool showSlash;
  final String? popupText;
  final Color popupColor;
  final double popupLift;

  @override
  Widget build(BuildContext context) {
    final hpRatio = maxHp <= 0 ? 0.0 : (hp / maxHp).clamp(0.0, 1.0);
    return Column(
      children: [
        SizedBox(
          height: 22,
          child: popupText == null
              ? const SizedBox.shrink()
              : Transform.translate(
                  offset: Offset(0, -popupLift * 0.5),
                  child: Text(
                    popupText!,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: popupColor,
                    ),
                  ),
                ),
        ),
        Transform.translate(
          offset: Offset(offsetX, 0),
          child: Opacity(
            opacity: opacity.clamp(0.2, 1.0),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (showShield)
                  Container(
                    width: 86,
                    height: 86,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFF7FD9FF),
                        width: 2.5,
                      ),
                      color: const Color(0xFF7FD9FF).withValues(alpha: 0.14),
                    ),
                  ),
                if (showRevive)
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0xFFFFE066),
                        width: 3,
                      ),
                      color: const Color(0xFF8CE99A).withValues(alpha: 0.22),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: flashColor ?? Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: sprite,
                ),
                if (showSlash)
                  const Icon(
                    Icons.flash_on_rounded,
                    color: Color(0xFFFFD166),
                    size: 40,
                  ),
                if (showRevive)
                  const Positioned(
                    left: 0,
                    top: 0,
                    child: Icon(
                      Icons.favorite_rounded,
                      color: Color(0xFF8CE99A),
                      size: 24,
                    ),
                  ),
                if (showShield)
                  const Positioned(
                    right: 0,
                    top: 0,
                    child: Icon(
                      Icons.shield_rounded,
                      color: Color(0xFF7FD9FF),
                      size: 22,
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFFE8DCC3),
          ),
        ),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 10, color: Colors.white54),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: hpRatio,
            minHeight: 7,
            backgroundColor: const Color(0xFF252638),
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '$hp / $maxHp',
          style: const TextStyle(fontSize: 11, color: Color(0xFFD4C9B5)),
        ),
      ],
    );
  }
}
