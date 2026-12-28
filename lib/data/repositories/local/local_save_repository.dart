import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../domain/config/game_config.dart';
import '../../../domain/models/account_progress.dart';
import '../../../domain/models/character.dart';

/// 로컬 저장소 인터페이스.
///
/// 구상안 3.2·16장 원칙에 따라 현재 캐릭터(개인 런)와 계정 진행(메타)을 분리 저장하며,
/// 모든 저장 페이로드에는 [GameConfig.currentSaveVersion] 버전 번호를 포함한다.
abstract class SaveRepository {
  Future<bool> hasSavedCharacter();
  Future<Character?> loadCurrentCharacter();
  Future<void> saveCurrentCharacter(Character character);
  Future<void> clearCurrentCharacter();

  Future<AccountProgress> loadAccountProgress();
  Future<void> saveAccountProgress(AccountProgress progress);

  Future<void> clearAll();
}

/// `shared_preferences` 기반 웹/모바일 공용 로컬 저장소.
class LocalSaveRepository implements SaveRepository {
  LocalSaveRepository({Future<SharedPreferences>? preferences})
    : _preferencesFuture = preferences ?? SharedPreferences.getInstance();

  static const String currentCharacterKey = 'ethernia_current_character_v1';
  static const String accountProgressKey = 'ethernia_account_progress_v1';

  final Future<SharedPreferences> _preferencesFuture;

  @override
  Future<bool> hasSavedCharacter() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(currentCharacterKey);
    if (raw == null || raw.isEmpty) {
      return false;
    }
    return (await loadCurrentCharacter()) != null;
  }

  @override
  Future<Character?> loadCurrentCharacter() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(currentCharacterKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }

    try {
      final wrapper = _decodeWrapper(raw);
      if (wrapper == null) return null;

      final migrated = _migrateCharacterPayload(wrapper);
      if (migrated == null) return null;

      return Character.fromJson(migrated);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  @override
  Future<void> saveCurrentCharacter(Character character) async {
    final prefs = await _preferencesFuture;
    final payload = jsonEncode({
      'saveVersion': GameConfig.currentSaveVersion,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'character': character.toJson(),
    });
    await prefs.setString(currentCharacterKey, payload);
  }

  @override
  Future<void> clearCurrentCharacter() async {
    final prefs = await _preferencesFuture;
    await prefs.remove(currentCharacterKey);
  }

  @override
  Future<AccountProgress> loadAccountProgress() async {
    final prefs = await _preferencesFuture;
    final raw = prefs.getString(accountProgressKey);
    if (raw == null || raw.isEmpty) {
      return AccountProgress.initial();
    }

    try {
      final wrapper = _decodeWrapper(raw);
      if (wrapper == null) return AccountProgress.initial();

      final migrated = _migrateAccountPayload(wrapper);
      if (migrated == null) return AccountProgress.initial();

      return AccountProgress.fromJson(migrated);
    } on FormatException {
      return AccountProgress.initial();
    } on TypeError {
      return AccountProgress.initial();
    } on ArgumentError {
      return AccountProgress.initial();
    }
  }

  @override
  Future<void> saveAccountProgress(AccountProgress progress) async {
    final prefs = await _preferencesFuture;
    final payload = jsonEncode({
      'saveVersion': GameConfig.currentSaveVersion,
      'savedAt': DateTime.now().toUtc().toIso8601String(),
      'account': progress.toJson(),
    });
    await prefs.setString(accountProgressKey, payload);
  }

  @override
  Future<void> clearAll() async {
    final prefs = await _preferencesFuture;
    await prefs.remove(currentCharacterKey);
    await prefs.remove(accountProgressKey);
  }

  Map<String, dynamic>? _decodeWrapper(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      return null;
    }
    return decoded;
  }

  Map<String, dynamic>? _migrateCharacterPayload(Map<String, dynamic> wrapper) {
    final version = wrapper['saveVersion'];
    final data = wrapper['character'];
    if (version is! int || data is! Map<String, dynamic>) {
      return null;
    }
    if (version == GameConfig.currentSaveVersion) {
      return data;
    }
    // 추후 saveVersion 증가 시 이곳에 마이그레이션 단계를 추가한다.
    return null;
  }

  Map<String, dynamic>? _migrateAccountPayload(Map<String, dynamic> wrapper) {
    final version = wrapper['saveVersion'];
    final data = wrapper['account'];
    if (version is! int || data is! Map<String, dynamic>) {
      return null;
    }
    if (version == GameConfig.currentSaveVersion) {
      return data;
    }
    // 추후 saveVersion 증가 시 이곳에 마이그레이션 단계를 추가한다.
    return null;
  }
}
