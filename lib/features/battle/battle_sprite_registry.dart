import 'package:flutter/material.dart';

/// 직업·몬스터 도트 스프라이트 명세.
///
/// 추후 실제 PNG 도트 아트가 준비되면 [assetPath]에 파일을 넣고
/// [useAssetImage]만 `true`로 전환하면 기존 UI 코드 수정 없이 교체된다.
class BattleSpriteSpec {
  const BattleSpriteSpec({
    required this.id,
    required this.label,
    required this.assetPath,
    required this.palette,
    required this.pixelGrid,
    this.useAssetImage = false,
  });

  final String id;
  final String label;
  final String assetPath;

  /// 픽셀 문자('1', '2', '3', '4')를 색상으로 매핑하는 팔레트.
  final Map<String, Color> palette;

  /// '.'은 투명, 그 외 문자는 [palette] 색상으로 렌더링되는 임시 도트 비트맵.
  final List<String> pixelGrid;

  final bool useAssetImage;
}

/// 직업별·몬스터별 도트 스프라이트 레지스트리.
class BattleSpriteRegistry {
  const BattleSpriteRegistry._();

  static const Map<String, BattleSpriteSpec> classSprites = {
    'warrior': BattleSpriteSpec(
      id: 'warrior',
      label: '전사',
      assetPath: 'assets/sprites/classes/warrior.png',
      palette: {
        '1': Color(0xFFB8C4D4), // 투구/갑옷 강철
        '2': Color(0xFFD9B466), // 금빛 장식
        '3': Color(0xFFE6C39F), // 얼굴
        '4': Color(0xFF9E3F3F), // 망토/붉은 포인트
      },
      pixelGrid: [
        '..1111..',
        '.121121.',
        '..1331..',
        '.411112.',
        '.412212.',
        '..11112.',
        '..1..1..',
        '.44..44.',
      ],
    ),
    'mage': BattleSpriteSpec(
      id: 'mage',
      label: '마법사',
      assetPath: 'assets/sprites/classes/mage.png',
      palette: {
        '1': Color(0xFF4F69B8), // 로브/모자
        '2': Color(0xFF7FD9FF), // 마력 보주
        '3': Color(0xFFE6C39F), // 얼굴
        '4': Color(0xFFB99B61), // 지팡이
      },
      pixelGrid: [
        '...11...',
        '..1111..',
        '.1111112',
        '..1331.4',
        '.11111.4',
        '.11221.4',
        '..1111.4',
        '..1..1..',
      ],
    ),
    'engineer': BattleSpriteSpec(
      id: 'engineer',
      label: '공학자',
      assetPath: 'assets/sprites/classes/engineer.png',
      palette: {
        '1': Color(0xFF7D5D3B), // 가죽 코트
        '2': Color(0xFFE0B45A), // 황동 고글/기어
        '3': Color(0xFFE6C39F), // 얼굴
        '4': Color(0xFF9FAEB8), // 스패너
      },
      pixelGrid: [
        '..2222..',
        '.121121.',
        '..2332.4',
        '.1111144',
        '.12221.4',
        '.11111..',
        '..1..1..',
        '.11..11.',
      ],
    ),
    'cleric': BattleSpriteSpec(
      id: 'cleric',
      label: '성직자',
      assetPath: 'assets/sprites/classes/cleric.png',
      palette: {
        '1': Color(0xFFEAE4D6), // 사제복
        '2': Color(0xFFE5C46C), // 성표/금빛 후광
        '3': Color(0xFFE6C39F), // 얼굴
        '4': Color(0xFF6B8FD4), // 포인트 스톨
      },
      pixelGrid: [
        '..2222..',
        '.111111.',
        '..1331.2',
        '.1411412',
        '.1122112',
        '.1111112',
        '..1111..',
        '..4..4..',
      ],
    ),
  };

  static const Map<String, BattleSpriteSpec> monsterSprites = {
    'forest_slime': BattleSpriteSpec(
      id: 'forest_slime',
      label: '숲 슬라임',
      assetPath: 'assets/sprites/monsters/forest_slime.png',
      palette: {
        '1': Color(0xFF56B87A),
        '2': Color(0xFF9DE2B1),
        '3': Color(0xFF1D3326),
      },
      pixelGrid: [
        '........',
        '...11...',
        '..1221..',
        '.121111.',
        '.113131.',
        '11111111',
        '11122111',
        '.111111.',
      ],
    ),
    'rogue_bandit': BattleSpriteSpec(
      id: 'rogue_bandit',
      label: '골목 약탈자',
      assetPath: 'assets/sprites/monsters/rogue_bandit.png',
      palette: {
        '1': Color(0xFF4A4E5E),
        '2': Color(0xFFB54E4E),
        '3': Color(0xFFD8B794),
        '4': Color(0xFFC8D2DC),
      },
      pixelGrid: [
        '..1111..',
        '.111111.',
        '..2332..',
        '4.1111..',
        '4112211.',
        '..1111..',
        '..1..1..',
        '.11..11.',
      ],
    ),
    'shadow_wolf': BattleSpriteSpec(
      id: 'shadow_wolf',
      label: '그림자 늑대',
      assetPath: 'assets/sprites/monsters/shadow_wolf.png',
      palette: {
        '1': Color(0xFF3E4466),
        '2': Color(0xFF7B88B8),
        '3': Color(0xFFE06C65),
      },
      pixelGrid: [
        '.1...1..',
        '.11.11..',
        '131112..',
        '1111121.',
        '.1111111',
        '..11111.',
        '..1..1..',
        '.21..21.',
      ],
    ),
    'iron_boar': BattleSpriteSpec(
      id: 'iron_boar',
      label: '강철 멧돼지',
      assetPath: 'assets/sprites/monsters/iron_boar.png',
      palette: {
        '1': Color(0xFF6B6E75),
        '2': Color(0xFF9EA5B0),
        '3': Color(0xFFE6DCC8),
        '4': Color(0xFF3F3834),
      },
      pixelGrid: [
        '........',
        '..11111.',
        '.1222211',
        '31411111',
        '31122111',
        '.111111.',
        '.44..44.',
        '........',
      ],
    ),
    'ruin_golem': BattleSpriteSpec(
      id: 'ruin_golem',
      label: '유적 파수꾼 골렘',
      assetPath: 'assets/sprites/monsters/ruin_golem.png',
      palette: {
        '1': Color(0xFF7A7569),
        '2': Color(0xFFA89F8B),
        '3': Color(0xFFE86F51),
      },
      pixelGrid: [
        '..2222..',
        '.113311.',
        '11222211',
        '11111111',
        '11133111',
        '.122221.',
        '.11..11.',
        '.22..22.',
      ],
    ),
    'ancient_sentinel': BattleSpriteSpec(
      id: 'ancient_sentinel',
      label: '고대 봉인 수호자',
      assetPath: 'assets/sprites/monsters/ancient_sentinel.png',
      palette: {
        '1': Color(0xFF423F54),
        '2': Color(0xFFD4B263),
        '3': Color(0xFF6BE8FF),
        '4': Color(0xFF8C3B4E),
      },
      pixelGrid: [
        '.2.22.2.',
        '.121121.',
        '.113311.',
        '41222214',
        '41133114',
        '.112211.',
        '.12..21.',
        '.21..12.',
      ],
    ),
    'mountain_rabbit': BattleSpriteSpec(
      id: 'mountain_rabbit',
      label: '산토끼',
      assetPath: 'assets/sprites/monsters/mountain_rabbit.png',
      palette: {
        '1': Color(0xFFE8E0D5),
        '2': Color(0xFFD9A6A6),
        '3': Color(0xFF2B2830),
      },
      pixelGrid: [
        '..1..1..',
        '..12.12.',
        '..1111..',
        '.113131.',
        '.111111.',
        '..11111.',
        '..1..1..',
        '.11..11.',
      ],
    ),
    'corrupted_rabbit': BattleSpriteSpec(
      id: 'corrupted_rabbit',
      label: '오염된 산토끼',
      assetPath: 'assets/sprites/monsters/corrupted_rabbit.png',
      palette: {
        '1': Color(0xFF5A5266),
        '2': Color(0xFF292133),
        '3': Color(0xFFFF4D6D),
      },
      pixelGrid: [
        '..1..1..',
        '..12.12.',
        '..1121..',
        '.113131.',
        '.121121.',
        '..12112.',
        '..1..1..',
        '.21..12.',
      ],
    ),
    'frost_wolf': BattleSpriteSpec(
      id: 'frost_wolf',
      label: '설원 늑대',
      assetPath: 'assets/sprites/monsters/frost_wolf.png',
      palette: {
        '1': Color(0xFFC8E0F4),
        '2': Color(0xFF7CA7CC),
        '3': Color(0xFF3E6C99),
      },
      pixelGrid: [
        '.1...1..',
        '.11.11..',
        '131112..',
        '1111121.',
        '.1111111',
        '..11111.',
        '..1..1..',
        '.21..21.',
      ],
    ),
    'desert_scorpion': BattleSpriteSpec(
      id: 'desert_scorpion',
      label: '사막 전갈',
      assetPath: 'assets/sprites/monsters/desert_scorpion.png',
      palette: {
        '1': Color(0xFFC99B53),
        '2': Color(0xFF8C5A2B),
        '3': Color(0xFF6B2D38),
      },
      pixelGrid: [
        '.....23.',
        '......2.',
        '.21..12.',
        '2111111.',
        '.121121.',
        '..1111..',
        '.2..2..2',
        '........',
      ],
    ),
    'ancient_treant': BattleSpriteSpec(
      id: 'ancient_treant',
      label: '고대 트렌트',
      assetPath: 'assets/sprites/monsters/ancient_treant.png',
      palette: {
        '1': Color(0xFF5D4632),
        '2': Color(0xFF4F8A5B),
        '3': Color(0xFFE07A5F),
      },
      pixelGrid: [
        '.222222.',
        '22122122',
        '.113311.',
        '11111111',
        '1.1111.1',
        '..1111..',
        '.11..11.',
        '111..111',
      ],
    ),
    'black_knight': BattleSpriteSpec(
      id: 'black_knight',
      label: '검은 기사',
      assetPath: 'assets/sprites/monsters/black_knight.png',
      palette: {
        '1': Color(0xFF2E3142),
        '2': Color(0xFF6C5B7B),
        '3': Color(0xFFFF4D6D),
        '4': Color(0xFFB8C4D4),
      },
      pixelGrid: [
        '..1111..',
        '.121121.',
        '.113311.',
        '4111111.',
        '4122211.',
        '.111111.',
        '.11..11.',
        '.22..22.',
      ],
    ),
    'abyss_wyvern': BattleSpriteSpec(
      id: 'abyss_wyvern',
      label: '심연 와이번',
      assetPath: 'assets/sprites/monsters/abyss_wyvern.png',
      palette: {
        '1': Color(0xFF3A2D4F),
        '2': Color(0xFF7D4E9E),
        '3': Color(0xFF7FD9FF),
      },
      pixelGrid: [
        '2..11..2',
        '22133122',
        '.211112.',
        '.112211.',
        '..1111..',
        '..1..1..',
        '.2....2.',
        '........',
      ],
    ),
    'demon_lord': BattleSpriteSpec(
      id: 'demon_lord',
      label: '마왕',
      assetPath: 'assets/sprites/monsters/demon_lord.png',
      palette: {
        '1': Color(0xFF241B30),
        '2': Color(0xFF9E2A47),
        '3': Color(0xFFFFB703),
        '4': Color(0xFF6A4C93),
      },
      pixelGrid: [
        '3.1..1.3',
        '31144113',
        '.131131.',
        '21444412',
        '21133112',
        '41122114',
        '.11..11.',
        '21....12',
      ],
    ),
    'forest_spirit': BattleSpriteSpec(
      id: 'forest_spirit',
      label: '숲의 정령',
      assetPath: 'assets/sprites/monsters/forest_spirit.png',
      palette: {
        '1': Color(0xFF7FD9B0),
        '2': Color(0xFFD8F3DC),
        '3': Color(0xFF2D6A4F),
      },
      pixelGrid: [
        '...22...',
        '..2112..',
        '.113131.',
        '.211112.',
        '..1221..',
        '.1.11.1.',
        '...11...',
        '........',
      ],
    ),
    'goblin': BattleSpriteSpec(
      id: 'goblin',
      label: '고블린',
      assetPath: 'assets/sprites/monsters/goblin.png',
      palette: {
        '1': Color(0xFF6B9E56),
        '2': Color(0xFF4F463B),
        '3': Color(0xFFFFB703),
      },
      pixelGrid: [
        '1..11..1',
        '.111111.',
        '..1313..',
        '..2222..',
        '.122221.',
        '..2222..',
        '..1..1..',
        '.22..22.',
      ],
    ),
    'orc_warrior': BattleSpriteSpec(
      id: 'orc_warrior',
      label: '오크 전사',
      assetPath: 'assets/sprites/monsters/orc_warrior.png',
      palette: {
        '1': Color(0xFF5A7D4C),
        '2': Color(0xFF6E503B),
        '3': Color(0xFFE6DCC8),
        '4': Color(0xFFA8B2BD),
      },
      pixelGrid: [
        '..1111..',
        '.113311.',
        '4.1111..',
        '4122221.',
        '4122221.',
        '..2222..',
        '.11..11.',
        '.22..22.',
      ],
    ),
    'frost_troll': BattleSpriteSpec(
      id: 'frost_troll',
      label: '빙결 트롤',
      assetPath: 'assets/sprites/monsters/frost_troll.png',
      palette: {
        '1': Color(0xFF6C91BF),
        '2': Color(0xFFCDE6F5),
        '3': Color(0xFF1D3557),
      },
      pixelGrid: [
        '.222222.',
        '21133112',
        '11222211',
        '11111111',
        '11122111',
        '.111111.',
        '.11..11.',
        '222..222',
      ],
    ),
    'mana_slime': BattleSpriteSpec(
      id: 'mana_slime',
      label: '마력 슬라임',
      assetPath: 'assets/sprites/monsters/mana_slime.png',
      palette: {
        '1': Color(0xFF4D8DF5),
        '2': Color(0xFF9EE6FF),
        '3': Color(0xFF1B2B4B),
      },
      pixelGrid: [
        '........',
        '...22...',
        '..1221..',
        '.121111.',
        '.113131.',
        '11122111',
        '11222211',
        '.111111.',
      ],
    ),
    'abyss_wraith': BattleSpriteSpec(
      id: 'abyss_wraith',
      label: '심연의 망령',
      assetPath: 'assets/sprites/monsters/abyss_wraith.png',
      palette: {
        '1': Color(0xFF3A2D4F),
        '2': Color(0xFF8B7AA8),
        '3': Color(0xFF7FD9FF),
      },
      pixelGrid: [
        '..2222..',
        '.113311.',
        '.111111.',
        '21122112',
        '.111111.',
        '.111111.',
        '.1.11.1.',
        '...1.1..',
      ],
    ),
    'demon_commander': BattleSpriteSpec(
      id: 'demon_commander',
      label: '마왕군 사령관',
      assetPath: 'assets/sprites/monsters/demon_commander.png',
      palette: {
        '1': Color(0xFF2B1F2E),
        '2': Color(0xFFC1121F),
        '3': Color(0xFFFFB703),
        '4': Color(0xFF9FAEB8),
      },
      pixelGrid: [
        '3.1111.3',
        '.121121.',
        '.113311.',
        '41222214',
        '4112211.',
        '.111111.',
        '.11..11.',
        '.22..22.',
      ],
    ),
  };

  static BattleSpriteSpec forClass(String classId) {
    return classSprites[classId] ??
        classSprites['warrior']!;
  }

  static BattleSpriteSpec forMonster(String monsterId) {
    return monsterSprites[monsterId] ??
        const BattleSpriteSpec(
          id: 'unknown_monster',
          label: '미지의 마물',
          assetPath: 'assets/sprites/monsters/unknown.png',
          palette: {
            '1': Color(0xFF8F5A6A),
            '2': Color(0xFFE8DCC3),
          },
          pixelGrid: [
            '..1111..',
            '.111111.',
            '.121121.',
            '.111111.',
            '..1111..',
            '.11..11.',
            '.1....1.',
            '........',
          ],
        );
  }
}
