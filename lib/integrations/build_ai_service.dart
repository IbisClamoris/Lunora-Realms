import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/build_engine.dart';

class BuildAiService {
  BuildAiService._();

  static const _storage = FlutterSecureStorage();
  static const _keyName = 'lunora_realms_openai_api_key';
  static const model = 'gpt-6.2-astra';

  static Future<String?> readApiKey() => _storage.read(key: _keyName);
  static Future<void> saveApiKey(String key) => _storage.write(key: _keyName, value: key.trim());
  static Future<void> clearApiKey() => _storage.delete(key: _keyName);

  static Future<Map<String, dynamic>> generate({
    required String apiKey,
    required String gameTitle,
    required String genre,
    required BuildSchema schema,
    required String preferences,
    required Map<String, String> currentValues,
  }) async {
    final properties = <String, dynamic>{
      for (final field in schema.fields)
        field.key: {
          'type': 'string',
          'description': field.type == BuildFieldType.statList
              ? 'JSON array string. Each item must have name and value.'
              : field.label,
        },
    };

    final prompt = '''
Создай полноценный, конкретный и проверяемый игровой билд для игры "$gameTitle".
Жанр из библиотеки: ${genre.isEmpty ? 'не указан' : genre}.
Тип билда: ${schema.name}.
Поля результата: ${schema.fields.map((f) => '${f.key} (${f.label})').join('; ')}.
Пожелания игрока: ${preferences.trim().isEmpty ? 'не заданы' : preferences.trim()}.
Уже введённые данные: ${jsonEncode(currentValues)}.

ОБЯЗАТЕЛЬНО:
- Используй web search для поиска актуальных гайдов, официальных описаний механик, таблиц характеристик и предметов именно этой игры.
- Не подменяй игру жанровым шаблоном. Учитывай конкретные патчи, версии, правила и ограничения игры.
- Заполни каждое поле схемы конкретными рекомендациями. Не оставляй поля пустыми без причины.
- Прокачку распиши по уровням или понятным этапам с конкретными значениями характеристик, навыками, перками, предметами и порядком их получения.
- Для statList верни JSON-массив строкой: [{"name":"название стата","value":"значение"}].
- Не выдумывай названия предметов, навыков, требования, цифры и уровни. Если факт не удалось подтвердить, явно пометь его как требующий проверки.
- В поле notes перечисли использованные источники: название и URL, а также важные оговорки по версии/патчу.
- Учитывай введённые пользователем пожелания, но исправляй несовместимые с механиками игры запросы и объясняй почему.
- Язык ответа: русский.
Верни только JSON-объект с ключом "fields", внутри которого есть все ключи схемы и строковые значения.
''';

    final body = {
      'model': model,
      'tools': [
        {'type': 'web_search', 'search_context_size': 'high'}
      ],
      'input': prompt,
      'text': {
        'format': {
          'type': 'json_schema',
          'name': 'lunora_game_build',
          'strict': true,
          'schema': {
            'type': 'object',
            'properties': {
              'fields': {
                'type': 'object',
                'properties': properties,
                'required': schema.fields.map((f) => f.key).toList(),
                'additionalProperties': false,
              },
            },
            'required': ['fields'],
            'additionalProperties': false,
          },
        },
      },
    };

    final response = await http.post(
      Uri.parse('https://api.openai.com/v1/responses'),
      headers: {
        'Authorization': 'Bearer ${apiKey.trim()}',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    ).timeout(const Duration(minutes: 3));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Ошибка OpenAI API (${response.statusCode})';
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        message = data['error']?['message']?.toString() ?? message;
      } catch (_) {}
      throw Exception(message);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    String? outputText;
    for (final item in (data['output'] as List? ?? const [])) {
      if (item is! Map || item['type'] != 'message') continue;
      for (final part in (item['content'] as List? ?? const [])) {
        if (part is Map && part['type'] == 'output_text') {
          outputText = part['text']?.toString();
          break;
        }
      }
      if (outputText != null) break;
    }
    if (outputText == null || outputText.trim().isEmpty) {
      throw Exception('ИИ не вернул содержимое билда. Попробуй ещё раз.');
    }

    final decoded = jsonDecode(outputText) as Map<String, dynamic>;
    final rawFields = decoded['fields'];
    if (rawFields is! Map) throw Exception('ИИ вернул ответ в неожиданном формате.');
    final result = <String, dynamic>{};
    for (final field in schema.fields) {
      final value = rawFields[field.key];
      if (value == null) {
        result[field.key] = '';
      } else if (value is String) {
        result[field.key] = value;
      } else {
        result[field.key] = jsonEncode(value);
      }
    }
    return result;
  }
}
