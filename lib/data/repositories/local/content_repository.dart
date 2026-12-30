import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../domain/models/character_class.dart';
import '../../../domain/models/codex_definition.dart';
import '../../../domain/models/ending.dart';
import '../../../domain/models/event_definition.dart';
import '../../../domain/models/monster.dart';
import '../../../domain/models/race.dart';
import '../../../domain/models/trait.dart';

typedef AssetStringLoader = Future<String> Function(String path);

/// MVP 콘텐츠 묶음.
class GameContentBundle {
  GameContentBundle({
    required List<Race> races,
    required List<CharacterClass> classes,
    required List<CharacterTrait> traits,
    List<EventDefinition> events = const [],
    List<MonsterDefinition> monsters = const [],
    List<CodexDefinition> codex = const [],
    List<EndingDefinition> endings = const [],
  }) : races = List.unmodifiable(races),
       classes = List.unmodifiable(classes),
       traits = List.unmodifiable(traits),
       events = List.unmodifiable(events),
       monsters = List.unmodifiable(monsters),
       codex = List.unmodifiable(codex),
       endings = List.unmodifiable(endings);

  final List<Race> races;
  final List<CharacterClass> classes;
  final List<CharacterTrait> traits;
  final List<EventDefinition> events;
  final List<MonsterDefinition> monsters;
  final List<CodexDefinition> codex;
  final List<EndingDefinition> endings;

  Race? findRace(String id) {
    for (final race in races) {
      if (race.id == id) return race;
    }
    return null;
  }

  CharacterClass? findClass(String id) {
    for (final characterClass in classes) {
      if (characterClass.id == id) return characterClass;
    }
    return null;
  }

  CharacterTrait? findTrait(String id) {
    for (final trait in traits) {
      if (trait.id == id) return trait;
    }
    return null;
  }

  EventDefinition? findEvent(String id) {
    for (final event in events) {
      if (event.eventId == id) return event;
    }
    return null;
  }

  MonsterDefinition? findMonster(String id) {
    for (final monster in monsters) {
      if (monster.id == id) return monster;
    }
    return null;
  }

  CodexDefinition? findCodexDefinition(String entryId) {
    for (final entry in codex) {
      if (entry.entryId == entryId) return entry;
    }
    return null;
  }

  EndingDefinition? findEnding(String endingId) {
    for (final ending in endings) {
      if (ending.endingId == endingId) return ending;
    }
    return null;
  }
}

/// `content/` 디렉토리의 JSON 데이터를 읽어 도메인 모델로 변환한다.
class ContentRepository {
  ContentRepository({AssetStringLoader? assetLoader})
    : _loadString = assetLoader ?? _defaultLoadString;

  static Future<String> _defaultLoadString(String path) async {
    final data = await rootBundle.load(path);
    return utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
  }

  static const String racesPath = 'content/races/races.json';
  static const String classesPath = 'content/classes/classes.json';
  static const String traitsPath = 'content/traits/traits.json';
  static const String eventsPath = 'content/events/events.json';
  static const String monstersPath = 'content/monsters/monsters.json';
  static const String codexPath = 'content/codex/codex.json';
  static const String endingsPath = 'content/endings/endings.json';

  final AssetStringLoader _loadString;
  GameContentBundle? _cached;

  Future<GameContentBundle> loadInitialContent({
    bool forceReload = false,
  }) async {
    if (!forceReload && _cached != null) {
      return _cached!;
    }

    final results = await Future.wait([
      loadRaces(),
      loadClasses(),
      loadTraits(),
      loadEvents(),
      loadMonsters(),
      loadCodexDefinitions(),
      loadEndings(),
    ]);

    final bundle = GameContentBundle(
      races: results[0] as List<Race>,
      classes: results[1] as List<CharacterClass>,
      traits: results[2] as List<CharacterTrait>,
      events: results[3] as List<EventDefinition>,
      monsters: results[4] as List<MonsterDefinition>,
      codex: results[5] as List<CodexDefinition>,
      endings: results[6] as List<EndingDefinition>,
    );
    _cached = bundle;
    return bundle;
  }

  Future<List<Race>> loadRaces() async {
    final list = await _loadJsonList(racesPath);
    return list.map(Race.fromJson).toList();
  }

  Future<List<CharacterClass>> loadClasses() async {
    final list = await _loadJsonList(classesPath);
    return list.map(CharacterClass.fromJson).toList();
  }

  Future<List<CharacterTrait>> loadTraits() async {
    final list = await _loadJsonList(traitsPath);
    return list.map(CharacterTrait.fromJson).toList();
  }

  Future<List<EventDefinition>> loadEvents() async {
    final list = await _loadJsonList(eventsPath);
    return list.map(EventDefinition.fromJson).toList();
  }

  Future<List<MonsterDefinition>> loadMonsters() async {
    final list = await _loadJsonList(monstersPath);
    return list.map(MonsterDefinition.fromJson).toList();
  }

  Future<List<CodexDefinition>> loadCodexDefinitions() async {
    final list = await _loadJsonList(codexPath);
    return list.map(CodexDefinition.fromJson).toList();
  }

  Future<List<EndingDefinition>> loadEndings() async {
    final list = await _loadJsonList(endingsPath);
    return list.map(EndingDefinition.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> _loadJsonList(String path) async {
    final raw = await _loadString(path);
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw FormatException('Expected a JSON array in "$path".');
    }
    return decoded
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }
}
