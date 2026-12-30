# Ethernia Chronicles 도트 스프라이트 확장 가이드

현재 전투 화면은 임시 8×8 도트 비트맵(`lib/features/battle/battle_sprite_registry.dart`)을 사용합니다.
실제 도트 아트 PNG 파일이 준비되면 아래 규칙대로 파일을 추가해 바로 교체할 수 있습니다.

## 폴더 및 파일명 규칙

- 직업 스프라이트 (`assets/sprites/classes/`):
  - `warrior.png` (전사)
  - `mage.png` (마법사)
  - `engineer.png` (공학자)
  - `cleric.png` (성직자)
- 몬스터 스프라이트 (`assets/sprites/monsters/`):
  - `forest_slime.png` (숲 슬라임)
  - `rogue_bandit.png` (골목 약탈자)
  - `shadow_wolf.png` (그림자 늑대)
  - `iron_boar.png` (강철 멧돼지)
  - `ruin_golem.png` (유적 파수꾼 골렘)
  - `ancient_sentinel.png` (고대 봉인 수호자)

## 적용 방법

1. 투명 배경의 정사각형 PNG(권장: `32×32` 또는 `64×64`)를 위 경로에 넣습니다.
2. `pubspec.yaml`의 `flutter.assets`에 아래 경로를 등록합니다.
   ```yaml
   - assets/sprites/classes/
   - assets/sprites/monsters/
   ```
3. `lib/features/battle/battle_sprite_registry.dart`에서 해당 항목의 `useAssetImage: true`로 변경합니다.
   - 파일이 누락되어도 자동으로 기존 임시 도트로 안전하게 폴백됩니다.
