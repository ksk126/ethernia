import '../models/account_progress.dart';

/// 환생 횟수·도감 해금·달성 엔딩에 따라 유저에게 단계적으로 제공하는 팁 모음.
class ReincarnationTips {
  const ReincarnationTips._();

  /// 현재 계정 진행도에 맞는 실용 팁과 스포일러가 절제된 세계관 힌트를 반환한다.
  static List<String> getTipsForAccount(AccountProgress account) {
    final tips = <String>[];
    final codexCount = account.codex.length;
    final flags = account.unlockedStoryFlags;
    final endings = account.unlockedEndings;

    if (!flags.contains('codex_monster_corrupted_rabbit')) {
      tips.add(
        '팁: 아카데미 졸업 후 수도 인근 마을의 "오염된 산토끼" 소문을 조사하면 메인 스토리의 첫 단서에 닿을 수 있습니다.',
      );
    }
    if (codexCount < 5) {
      tips.add(
        '팁: 전투 조우와 이벤트 선택으로 도감을 5건 이상 채우면 숨겨진 진실이 단계적으로 열리기 시작합니다.',
      );
    }
    if (!flags.contains('codex_secret_black_constellation') && codexCount >= 3) {
      tips.add(
        '힌트: 대륙 곳곳의 실종과 몬스터 폭주는 하나의 비밀 조직 "검은 성좌"와 연결되어 있습니다.',
      );
    }
    if (codexCount >= 5 && !flags.contains('codex_history_fall_of_sky')) {
      tips.add(
        '힌트: 엘프의 세계수, 왕궁 지하 기록실, 사하라트 유적에서 천공의 낙성에 얽힌 서로 다른 기록을 찾을 수 있습니다.',
      );
    }
    if (!endings.contains('ending_legendary_merchant')) {
      tips.add(
        '팁: 마왕과 맞서지 않아도 떠돌이 상인 벨로스와의 인연과 자본을 쌓으면 "전설의 상인" 엔딩에 도달할 수 있습니다.',
      );
    }
    if (endings.contains('ending_demon_slayer') &&
        !endings.contains('ending_demon_redeemed')) {
      tips.add(
        '비밀 힌트: 마왕을 쓰러뜨리는 길 외에, 에테르의 심장과 마왕의 과거를 밝힌 뒤 "구원"을 선택하는 결말이 존재합니다.',
      );
    }
    if (endings.contains('ending_eternal_chronicler')) {
      tips.insert(
        0,
        '전생의 메아리: "영원한 기록자"로 남긴 흔적이 이제 다음 인생의 주점과 서고에서 소문으로 들려옵니다.',
      );
    } else if (codexCount >= 10) {
      tips.add(
        '비밀 힌트: 역사와 비밀 도감을 여러 인생에 걸쳐 깊이 모으면 세계의 기록과 마주하는 특수 엔딩이 열립니다.',
      );
    }

    tips.add(
      '팁: 특수 루트는 한 번에 하나만 진행되지만, 실패하거나 포기해도 인생은 계속되며 다른 길을 선택할 수 있습니다.',
    );

    return tips.take(3).toList();
  }

  /// 아카이브에서 특정 엔딩을 달성한 가장 최근 캐릭터 이름을 찾는다 (`{legacy_name}` 치환용).
  static String findLegacyCharacterName(
    AccountProgress account,
    String endingId,
  ) {
    for (final character in account.archive.reversed) {
      if (character.endingId == endingId) {
        return character.name;
      }
    }
    return '이름 없는 선구자';
  }
}
