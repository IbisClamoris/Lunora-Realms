import 'dart:convert';

enum BuildFieldType { text, multiline, number, tags }

class BuildField {
  final String key;
  final String label;
  final String hint;
  final BuildFieldType type;
  final bool required;

  const BuildField({
    required this.key,
    required this.label,
    required this.hint,
    this.type = BuildFieldType.multiline,
    this.required = false,
  });
}

class BuildSchema {
  final String id;
  final String name;
  final List<BuildField> fields;

  const BuildSchema({required this.id, required this.name, required this.fields});
}

/// Game-agnostic build definition. Games can provide their own schemas later.
class BuildEngine {
  static const universal = BuildSchema(
    id: 'universal-v1',
    name: 'Универсальный билд',
    fields: [
      BuildField(key: 'name', label: 'Название билда', hint: 'Например, Странник', type: BuildFieldType.text, required: true),
      BuildField(key: 'role', label: 'Роль / архетип', hint: 'Танк, маг, скрытный стиль, поддержка…', type: BuildFieldType.text),
      BuildField(key: 'progression', label: 'Уровень / прогрессия', hint: 'Уровень, этап игры, порядок развития…', type: BuildFieldType.text),
      BuildField(key: 'attributes', label: 'Характеристики', hint: 'Статы, параметры, распределение очков…'),
      BuildField(key: 'loadout', label: 'Снаряжение / комплект', hint: 'Оружие, броня, предметы, модификации…'),
      BuildField(key: 'abilities', label: 'Навыки / способности', hint: 'Умения, перки, таланты, заклинания…'),
      BuildField(key: 'strategy', label: 'Стиль игры / тактика', hint: 'Ротация, тактика боя, сильные стороны…'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Дополнительные детали и ссылки…'),
    ],
  );

  static Map<String, String> emptyValues(BuildSchema schema) =>
      {for (final field in schema.fields) field.key: ''};

  static List<String> validate(BuildSchema schema, Map<String, String> values) =>
      schema.fields
          .where((field) => field.required && (values[field.key] ?? '').trim().isEmpty)
          .map((field) => 'Заполни поле «${field.label}».')
          .toList();

  static String encode(Map<String, String> values) => jsonEncode(values);

  static Map<String, String> decode(String source) {
    final raw = jsonDecode(source) as Map<String, dynamic>;
    return raw.map((key, value) => MapEntry(key, value?.toString() ?? ''));
  }
}
