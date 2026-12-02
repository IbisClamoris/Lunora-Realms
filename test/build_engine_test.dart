import 'package:flutter_test/flutter_test.dart';
import 'package:lunora_realms/domain/build_engine.dart';

void main() {
  group('BuildEngine', () {
    test('provides a reusable schema for different game genres', () {
      expect(BuildEngine.universal.id, 'universal-v1');
      expect(BuildEngine.universal.fields.length, 8);
      expect(BuildEngine.universal.fields.first.key, 'name');
    });

    test('requires a build name', () {
      final values = BuildEngine.emptyValues(BuildEngine.universal);
      expect(BuildEngine.validate(BuildEngine.universal, values), isNotEmpty);
      values['name'] = 'Arcane ranger';
      expect(BuildEngine.validate(BuildEngine.universal, values), isEmpty);
    });

    test('round-trips saved build data', () {
      final values = BuildEngine.emptyValues(BuildEngine.universal)
        ..['name'] = 'Frost guardian'
        ..['loadout'] = 'Shield and frost staff';
      expect(BuildEngine.decode(BuildEngine.encode(values)), values);
    });
  });
}
