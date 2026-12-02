import 'package:flutter_test/flutter_test.dart';
import 'package:lunora_realms/domain/build_engine.dart';

void main() {
  group('BuildEngine', () {
    test('provides a reusable schema for different game genres', () {
      expect(BuildEngine.universal.id, 'universal-v1');
      expect(BuildEngine.universal.fields.length, 8);
      expect(BuildEngine.universal.fields.first.key, 'name');
    });

    test('provides specialized templates for supported genres', () {
      expect(BuildEngine.all.map((schema) => schema.id), containsAll([
        'universal-v1', 'rpg-v1', 'soulslike-v1',
        'shooter-v1', 'strategy-v1', 'survival-v1',
      ]));
      expect(BuildEngine.soulslike.fields.map((field) => field.key),
        containsAll(['level', 'weapon', 'armor', 'talismans']));
      expect(BuildEngine.byId('unknown-template').id, 'universal-v1');
    });

    test('requires a build name', () {
      final values = BuildEngine.emptyValues(BuildEngine.universal);
      expect(BuildEngine.validate(BuildEngine.universal, values), isNotEmpty);
      values['name'] = 'Arcane ranger';
      expect(BuildEngine.validate(BuildEngine.universal, values), isEmpty);
    });

    test('round-trips user-defined stat names and values', () {
      final values = BuildEngine.emptyValues(BuildEngine.soulslike)
        ..['name'] = 'Moon knight'
        ..['attributes'] = '[{"name":"Сила","value":"40"},{"name":"Ловкость","value":"25"}]';
      final decoded = BuildEngine.decode(BuildEngine.encode(values));
      expect(decoded['attributes'], values['attributes']);
    });

    test('generates genre-aware progression stages', () {
      final souls = BuildProgressionPlanner.generate(
        gameTitle: 'Elden Ring', genre: 'Action RPG', schema: BuildEngine.soulslike,
        role: 'Dexterity samurai', stats: ['????????', '?????????'],
      );
      expect(souls, contains('Elden Ring'));
      expect(souls, contains('Dexterity samurai'));
      expect(souls, contains('Dexterity samurai'));
      final rpg = BuildProgressionPlanner.generate(
        gameTitle: 'Baldur?s Gate 3', genre: 'RPG', schema: BuildEngine.rpg,
        role: '????', stats: ['???????'],
      );
      expect(rpg, contains('Baldur'));
      expect(rpg, contains('Baldur'));
    });

    test('round-trips saved build data', () {
      final values = BuildEngine.emptyValues(BuildEngine.universal)
        ..['name'] = 'Frost guardian'
        ..['loadout'] = 'Shield and frost staff';
      expect(BuildEngine.decode(BuildEngine.encode(values)), values);
    });
  });
}
