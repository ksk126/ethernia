import 'dart:convert';

import 'package:ethernia/data/repositories/local/content_repository.dart';
import 'package:ethernia/data/repositories/local/local_save_repository.dart';
import 'package:ethernia/domain/config/game_config.dart';
import 'package:ethernia/domain/models/account_progress.dart';
import 'package:ethernia/domain/models/character.dart';
import 'package:ethernia/domain/models/chronicle_entry.dart';
import 'package:ethernia/domain/models/stats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ContentRepository', () {
    test('loads MVP races (3), classes (4), and traits (12) from assets', () async {
      final repo = ContentRepository();
      final bundle = await repo.loadInitialContent(forceReload: true);

      expect(bundle.races.map((r) => r.name), equals(['인간', '엘프', '수인']));
      expect(
        bundle.classes.map((c) => c.name),
        equals(['전사', '마법사', '공학자', '성직자']),
      );
      expect(bundle.traits.length, 12);
      expect(
        bundle.traits.map((t) => t.name),
        containsAll([
          '천재',
          '노력가',
          '귀족의 혈통',
          '마력 친화',
          '검술 재능',
          '강철의 의지',
          '행운아',
          '매력적인 외모',
          '탐구심',
          '불굴의 생명력',
          '냉철한 판단',
          '평민의 지혜',
        ]),
      );
    });
  });

  group('LocalSaveRepository', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('saves and restores character and account progress separately with version', () async {
      final repo = LocalSaveRepository();
      expect(await repo.hasSavedCharacter(), isFalse);

      final character = Character(
        id: 'char_1',
        name: '세라',
        raceId: 'elf',
        classId: 'mage',
        age: GameConfig.startingAge,
        stats: const Stats(
          strength: 7,
          vitality: 8,
          dexterity: 10,
          intelligence: 14,
          wisdom: 11,
        ),
        mainStats: const [StatType.intelligence, StatType.wisdom],
        traitIds: const ['mana_affinity'],
        chronicle: [
          ChronicleEntry(
            age: GameConfig.startingAge,
            eventId: 'academy_admission',
            narrativeText: '15세, 왕립 아카데미에 입학했다.',
            timestamp: DateTime.utc(2026, 12, 29),
          ),
        ],
        createdAt: DateTime.utc(2026, 12, 29),
      );

      final account = AccountProgress(
        codex: {
          'npc_dean': CodexEntry(
            entryId: 'npc_dean',
            category: CodexCategory.character,
            discoveredLevel: 1,
            firstDiscoveredBy: '세라',
            discoveryHistory: const ['왕립 아카데미 입학식'],
          ),
        },
        unlockedStoryFlags: const {'seen_intro'},
        totalRuns: 1,
      );

      await repo.saveCurrentCharacter(character);
      await repo.saveAccountProgress(account);

      final prefs = await SharedPreferences.getInstance();
      final rawCharacter = jsonDecode(
        prefs.getString(LocalSaveRepository.currentCharacterKey)!,
      ) as Map<String, dynamic>;
      final rawAccount = jsonDecode(
        prefs.getString(LocalSaveRepository.accountProgressKey)!,
      ) as Map<String, dynamic>;

      expect(rawCharacter['saveVersion'], GameConfig.currentSaveVersion);
      expect(rawAccount['saveVersion'], GameConfig.currentSaveVersion);

      final restoredCharacter = await repo.loadCurrentCharacter();
      final restoredAccount = await repo.loadAccountProgress();

      expect(await repo.hasSavedCharacter(), isTrue);
      expect(restoredCharacter?.name, '세라');
      expect(restoredCharacter?.stats.total, 50);
      expect(
        restoredCharacter?.mainStats,
        equals(const [StatType.intelligence, StatType.wisdom]),
      );
      expect(restoredCharacter?.chronicle.length, 1);

      expect(restoredAccount.totalRuns, 1);
      expect(restoredAccount.codex.containsKey('npc_dean'), isTrue);
      expect(restoredAccount.unlockedStoryFlags, contains('seen_intro'));

      // 현재 캐릭터 삭제 시 계정 메타 데이터는 유지되어야 한다.
      await repo.clearCurrentCharacter();
      expect(await repo.hasSavedCharacter(), isFalse);
      final accountAfterClear = await repo.loadAccountProgress();
      expect(accountAfterClear.totalRuns, 1);
      expect(accountAfterClear.codex.containsKey('npc_dean'), isTrue);
    });

    test('handles corrupted JSON and mismatched saveVersion safely', () async {
      SharedPreferences.setMockInitialValues({
        LocalSaveRepository.currentCharacterKey: '{invalid-json',
        LocalSaveRepository.accountProgressKey: jsonEncode({
          'saveVersion': 999,
          'account': {'totalRuns': 5},
        }),
      });

      final repo = LocalSaveRepository();
      expect(await repo.loadCurrentCharacter(), isNull);
      expect(await repo.hasSavedCharacter(), isFalse);
      final account = await repo.loadAccountProgress();
      expect(account.totalRuns, 0);
    });
  });
}
