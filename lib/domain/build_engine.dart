import 'dart:convert';

enum BuildFieldType { text, multiline, number, tags, statList }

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
  final String description;
  final List<BuildField> fields;

  const BuildSchema({
    required this.id,
    required this.name,
    this.description = '',
    required this.fields,
  });
}

class BuildEngine {
  static const universal = BuildSchema(
    id: 'universal-v1',
    name: 'Универсальный',
    description: 'Подходит для любой игры',
    fields: [
      BuildField(key: 'name', label: 'Название билда', hint: 'Например, Странник', type: BuildFieldType.text, required: true),
      BuildField(key: 'role', label: 'Роль / архетип', hint: 'Танк, маг, скрытный стиль, поддержка…', type: BuildFieldType.text),
      BuildField(key: 'progression', label: 'Уровень / прогрессия', hint: 'Уровень, этап игры, порядок развития…', type: BuildFieldType.text),
      BuildField(key: 'attributes', label: 'Характеристики', hint: 'Добавь нужные характеристики и их значения', type: BuildFieldType.statList),
      BuildField(key: 'loadout', label: 'Снаряжение / комплект', hint: 'Оружие, броня, предметы, модификации…'),
      BuildField(key: 'abilities', label: 'Навыки / способности', hint: 'Умения, перки, таланты, заклинания…'),
      BuildField(key: 'strategy', label: 'Стиль игры / тактика', hint: 'Ротация, тактика боя, сильные стороны…'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Дополнительные детали и ссылки…'),
    ],
  );

  static const rpg = BuildSchema(
    id: 'rpg-v1',
    name: 'RPG',
    description: 'Класс, характеристики, навыки, экипировка и спутники',
    fields: [
      BuildField(key: 'name', label: 'Название билда', hint: 'Название сборки', type: BuildFieldType.text, required: true),
      BuildField(key: 'class', label: 'Класс / происхождение', hint: 'Класс, раса, происхождение', type: BuildFieldType.text),
      BuildField(key: 'role', label: 'Роль и специализация', hint: 'Урон, танк, поддержка, гибрид', type: BuildFieldType.text),
      BuildField(key: 'attributes', label: 'Характеристики', hint: 'Добавь нужные характеристики и их значения', type: BuildFieldType.statList),
      BuildField(key: 'skills', label: 'Навыки и таланты', hint: 'Навыки, перки, заклинания'),
      BuildField(key: 'equipment', label: 'Экипировка', hint: 'Оружие, броня, аксессуары'),
      BuildField(key: 'companions', label: 'Спутники', hint: 'Группа, роли спутников и их снаряжение'),
      BuildField(key: 'progression', label: 'Прокачка по этапам', hint: 'Порядок развития персонажа'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Квесты, альтернативы, ссылки'),
    ],
  );

  static const soulslike = BuildSchema(
    id: 'soulslike-v1',
    name: 'Soulslike',
    description: 'Статы, оружие, скейлинг, талисманы и тактика боссов',
    fields: [
      BuildField(key: 'name', label: 'Название билда', hint: 'Название сборки', type: BuildFieldType.text, required: true),
      BuildField(key: 'level', label: 'Уровень и лимит', hint: 'Текущий уровень и целевой лимит', type: BuildFieldType.text),
      BuildField(key: 'attributes', label: 'Характеристики', hint: 'Добавь нужные характеристики и их значения', type: BuildFieldType.statList),
      BuildField(key: 'weapon', label: 'Оружие и скейлинг', hint: 'Основное и дополнительное оружие, улучшение'),
      BuildField(key: 'armor', label: 'Броня и нагрузка', hint: 'Комплект брони, вес и порог переката'),
      BuildField(key: 'talismans', label: 'Талисманы / кольца', hint: 'Пассивные бонусы и альтернативы'),
      BuildField(key: 'spells', label: 'Магия и способности', hint: 'Заклинания, пепел войны, умения'),
      BuildField(key: 'strategy', label: 'Тактика и боссы', hint: 'Стиль боя, уязвимости и сложные противники'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Маршрут получения предметов и прочее'),
    ],
  );

  static const shooter = BuildSchema(
    id: 'shooter-v1',
    name: 'Шутер',
    description: 'Оружие, модули, перки, класс и тактика',
    fields: [
      BuildField(key: 'name', label: 'Название билда', hint: 'Название сборки', type: BuildFieldType.text, required: true),
      BuildField(key: 'class', label: 'Класс / оператор', hint: 'Персонаж или роль', type: BuildFieldType.text),
      BuildField(key: 'primary', label: 'Основное оружие', hint: 'Модель, обвесы и модификации'),
      BuildField(key: 'secondary', label: 'Дополнительное оружие', hint: 'Пистолет, вторичное оружие, гаджеты'),
      BuildField(key: 'equipment', label: 'Снаряжение', hint: 'Гранаты, броня, гаджеты'),
      BuildField(key: 'perks', label: 'Перки и навыки', hint: 'Пассивные бонусы и способности'),
      BuildField(key: 'stats', label: 'Характеристики', hint: 'Добавь нужные характеристики и их значения', type: BuildFieldType.statList),
      BuildField(key: 'tactics', label: 'Тактика', hint: 'Дистанция, позиционирование, роль в команде'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Карты, режимы, альтернативы'),
    ],
  );

  static const strategy = BuildSchema(
    id: 'strategy-v1',
    name: 'Стратегия',
    description: 'Фракция, экономика, развитие и военная тактика',
    fields: [
      BuildField(key: 'name', label: 'Название стратегии', hint: 'Название плана', type: BuildFieldType.text, required: true),
      BuildField(key: 'faction', label: 'Фракция / цивилизация', hint: 'Выбранная сторона', type: BuildFieldType.text),
      BuildField(key: 'mode', label: 'Режим и условия', hint: 'Карта, сложность, правила'),
      BuildField(key: 'opening', label: 'Стартовый порядок', hint: 'Первые ходы и приоритеты'),
      BuildField(key: 'economy', label: 'Экономика', hint: 'Ресурсы, производство, торговля'),
      BuildField(key: 'research', label: 'Исследования и развитие', hint: 'Технологии, постройки, апгрейды'),
      BuildField(key: 'army', label: 'Армия и состав', hint: 'Юниты, состав войск и улучшения'),
      BuildField(key: 'tactics', label: 'Тактика и условия победы', hint: 'План действий и ключевые цели'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Контрмеры, альтернативные планы'),
    ],
  );

  static const survival = BuildSchema(
    id: 'survival-v1',
    name: 'Выживание',
    description: 'Инструменты, ресурсы, база, крафт и исследование',
    fields: [
      BuildField(key: 'name', label: 'Название плана', hint: 'Название сборки', type: BuildFieldType.text, required: true),
      BuildField(key: 'character', label: 'Персонаж / особенности', hint: 'Класс, навыки, стартовые бонусы', type: BuildFieldType.text),
      BuildField(key: 'tools', label: 'Инструменты и оружие', hint: 'Основные инструменты и средства защиты'),
      BuildField(key: 'resources', label: 'Ресурсы и припасы', hint: 'Еда, вода, материалы, медикаменты'),
      BuildField(key: 'base', label: 'База и производство', hint: 'Место, планировка, станции крафта'),
      BuildField(key: 'crafting', label: 'Крафт и улучшения', hint: 'Рецепты и приоритеты'),
      BuildField(key: 'exploration', label: 'Исследование мира', hint: 'Маршруты, биомы, опасности'),
      BuildField(key: 'progression', label: 'План развития', hint: 'Цели на раннем, среднем и позднем этапах'),
      BuildField(key: 'notes', label: 'Заметки', hint: 'Координаты, рецепты, полезные ссылки'),
    ],
  );

  static const all = <BuildSchema>[universal, rpg, soulslike, shooter, strategy, survival];

  static BuildSchema byId(String id) =>
      all.firstWhere((schema) => schema.id == id, orElse: () => universal);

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
