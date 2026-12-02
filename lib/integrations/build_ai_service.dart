import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/build_engine.dart';

class BuildAiService {
  BuildAiService._();

  static const _storage = FlutterSecureStorage();
  static const _keyName = 'lunora_realms_groq_api_key';
  static const model = 'openai/gpt-oss-120b';
  static const _endpoint = 'https://api.groq.com/openai/v1/chat/completions';

  static Future<String?> readApiKey() => _storage.read(key: _keyName);
  static Future<void> saveApiKey(String key) =>
      _storage.write(key: _keyName, value: key.trim());
  static Future<void> clearApiKey() => _storage.delete(key: _keyName);

  static String _cleanHtml(String value) => value
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#x27;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static Future<List<Map<String, String>>> _searchGame(String query) async {
    final uri = Uri.https('html.duckduckgo.com', '/html/', {'q': query});
    final response = await http
        .get(
          uri,
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/124 Safari/537.36',
          },
        )
        .timeout(const Duration(seconds: 18));
    if (response.statusCode != 200) {
      throw Exception(
        'Поиск игровых источников вернул HTTP ${response.statusCode}.',
      );
    }
    final html = utf8.decode(response.bodyBytes, allowMalformed: true);
    final links = RegExp(
      r'<a[^>]*class="result__a"[^>]*href="([^"]+)"[^>]*>(.*?)</a>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(html).take(8);
    final snippets = RegExp(
      r'<(?:a|div)[^>]*class="result__snippet"[^>]*>(.*?)</(?:a|div)>',
      caseSensitive: false,
      dotAll: true,
    ).allMatches(html).map((m) => _cleanHtml(m.group(1) ?? '')).toList();
    final results = <Map<String, String>>[];
    var index = 0;
    for (final match in links) {
      final rawUrl = match.group(1) ?? '';
      final title = _cleanHtml(match.group(2) ?? '');
      if (title.isEmpty) continue;
      var url = rawUrl;
      try {
        final parsed = Uri.parse(rawUrl);
        final redirected = parsed.queryParameters['uddg'];
        if (redirected != null) url = Uri.decodeComponent(redirected);
      } catch (_) {}
      if (!url.startsWith('http')) continue;
      results.add({
        'title': title,
        'url': url,
        'snippet': index < snippets.length ? snippets[index] : '',
      });
      index++;
    }
    return results;
  }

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

    List<Map<String, String>> sources = [];
    String searchNotice = '';
    try {
      sources = await _searchGame(
        '$gameTitle official guide build progression skills stats items',
      );
      if (sources.isEmpty) {
        searchNotice = 'Поиск не вернул результатов. Не утверждай, что факты проверены по интернету.';
      }
    } catch (error) {
      searchNotice =
          'Автоматический поиск временно недоступен: $error. Не утверждай, что факты проверены по интернету.';
    }

    final sourceContext = sources.isEmpty
        ? 'Надёжные результаты поиска не получены.'
        : sources
              .map(
                (s) =>
                    '- ${s['title']}\n  URL: ${s['url']}\n  Фрагмент: ${s['snippet']}',
              )
              .join('\n');

    final prompt =
        '''
Создай полноценный, конкретный и проверяемый игровой билд для игры "$gameTitle".
Жанр из библиотеки: ${genre.isEmpty ? 'не указан' : genre}.
Тип билда: ${schema.name}.
Поля результата: ${schema.fields.map((f) => '${f.key} (${f.label})').join('; ')}.
Пожелания игрока: ${preferences.trim().isEmpty ? 'не заданы' : preferences.trim()}.
Уже введённые данные: ${jsonEncode(currentValues)}.

РЕЗУЛЬТАТЫ ПОИСКА ПО ИГРЕ:
$sourceContext
$searchNotice

ОБЯЗАТЕЛЬНО:
- Используй найденные источники как отправную точку, но не считай сниппеты полным подтверждением факта.
- Не подменяй игру жанровым шаблоном. Учитывай конкретные патчи, версии, правила и ограничения игры.
- Заполни каждое поле схемы конкретными рекомендациями. Не оставляй поля пустыми без причины.
- Прокачку распиши по уровням или понятным этапам с конкретными значениями характеристик, навыками, перками, предметами и порядком их получения.
- Для statList верни JSON-массив строкой: [{"name":"название стата","value":"значение"}].
- Не выдумывай названия предметов, навыков, требования, цифры и уровни. Если факт не удалось подтвердить, явно пометь его как требующий проверки.
- В поле notes перечисли только реально полученные результаты поиска: название и URL. Если поиск не сработал, прямо укажи, что источники автоматически не проверены.
- Учитывай введённые пользователем пожелания, но исправляй несовместимые с механиками игры запросы и объясняй почему.
- Язык ВСЕХ текстовых значений результата: ИСКЛЮЧИТЕЛЬНО русский. Это обязательное требование для каждого поля без исключений.
- Не пиши описания, заголовки, пояснения, инструкции или связный текст на английском.
- Названия игр, персонажей, официальные названия навыков, предметов и имена собственные оставляй в оригинальном написании, но сразу поясняй по-русски при первом упоминании.
- Англоязычные фрагменты поисковой выдачи переводи и пересказывай по-русски. Не копируй английские предложения из источников.
- Названия найденных статей и источников в notes также переводи на русский; URL оставляй без изменений.
- Все названия характеристик, этапов прокачки, пояснения к предметам, тактик и рекомендаций формулируй по-русски. Если официальное название существует только на английском, пиши его в скобках после русского перевода.
- Перед выдачей проверь каждое поле: если в нём есть английская фраза, переведи её на русский, сохранив точные игровые термины и имена собственные.
Верни только JSON-объект с ключом "fields", внутри которого есть все ключи схемы и строковые значения.
''';

    final body = {
      'model': model,
      'messages': [
        {
          'role': 'system',
          'content': 'Ты опытный русскоязычный автор игровых билдов. Весь связный текст пиши только на русском языке. Английскими могут оставаться исключительно официальные названия, имена собственные и термины игры. Переводи пояснения и описания. Не нарушай JSON Schema и не выдумывай игровые механики.',
        },
        {'role': 'user', 'content': prompt},
      ],
      'max_completion_tokens': 8192,
      'response_format': {
        'type': 'json_schema',
        'json_schema': {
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

    final response = await http
        .post(
          Uri.parse(_endpoint),
          headers: {
            'Authorization': 'Bearer ${apiKey.trim()}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(minutes: 3));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'Ошибка Groq API (${response.statusCode})';
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        message =
            data['error']?['message']?.toString() ??
            data['message']?.toString() ??
            message;
      } catch (_) {}
      throw Exception(message);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List? ?? const [];
    if (choices.isEmpty || choices.first is! Map) {
      throw Exception('Groq не вернул ответ модели. Попробуй ещё раз.');
    }
    final message = (choices.first as Map)['message'];
    final outputText = message is Map ? message['content']?.toString() : null;
    if (outputText == null || outputText.trim().isEmpty) {
      throw Exception('ИИ не вернул содержимое билда. Попробуй ещё раз.');
    }

    final decoded = jsonDecode(outputText) as Map<String, dynamic>;
    final rawFields = decoded['fields'];
    if (rawFields is! Map) {
      throw Exception('ИИ вернул ответ в неожиданном формате.');
    }
    final result = <String, dynamic>{};
    for (final field in schema.fields) {
      final value = rawFields[field.key];
      result[field.key] = value == null
          ? ''
          : value is String
          ? value
          : jsonEncode(value);
    }
    return result;
  }
}
