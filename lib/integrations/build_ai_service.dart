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
    required String language,
    required Map<String, String> currentValues,
  }) async {
    final properties = <String, dynamic>{
      for (final field in schema.fields)
        field.key: {
          'type': 'string',
          'description': field.type == BuildFieldType.statList
              ? 'JSON array string. Each item must have name and value.'
              : field.key,
        },
    };

    List<Map<String, String>> sources = [];
    String searchNotice = '';
    try {
      sources = await _searchGame(
        '$gameTitle official guide build progression skills stats items',
      );
      if (sources.isEmpty) {
        searchNotice = language == 'en'
            ? 'The search returned no results. Do not claim that facts were verified online.'
            : 'Поиск не вернул результатов. Не утверждай, что факты проверены по интернету.';
      }
    } catch (error) {
      searchNotice =
          language == 'en'
              ? 'Automatic search is temporarily unavailable: $error. Do not claim that facts were verified online.'
              : 'Автоматический поиск временно недоступен: $error. Не утверждай, что факты проверены по интернету.';
    }

    final sourceContext = sources.isEmpty
        ? (language == 'en' ? 'No reliable search results were found.' : 'Надёжные результаты поиска не получены.')
        : sources
              .map(
                (s) =>
                    '- ${s['title']}\n  URL: ${s['url']}\n  ${language == 'en' ? 'Snippet' : 'Фрагмент'}: ${s['snippet']}',
              )
              .join('\n');

    final outputLanguage = language == 'en' ? 'English' : 'Russian';
    final prompt = '''
Create a complete, specific, and verifiable game build for "$gameTitle".
Library genre: ${genre.isEmpty ? 'not specified' : genre}.
Schema ID: ${schema.id}.
Output fields: ${schema.fields.map((f) => f.key).join('; ')}.
Player preferences: ${preferences.trim().isEmpty ? 'none provided' : preferences.trim()}.
Existing values: ${jsonEncode(currentValues)}.

GAME SEARCH RESULTS:
$sourceContext
$searchNotice

REQUIREMENTS:
- Use search results as a starting point, but do not treat snippets as full factual confirmation.
- Do not replace the actual game with a generic genre template. Account for the game's specific patches, versions, rules, and restrictions.
- Fill every schema field with concrete recommendations. Do not leave fields empty without a reason.
- Describe progression by levels or clear stages, including specific attributes, skills, perks, items, and acquisition order.
- For statList, return a JSON array encoded as a string: [{"name":"stat name","value":"value"}].
- Do not invent item names, skills, requirements, numbers, or levels. Clearly mark any unverified information as requiring verification.
- In notes, list only search results actually received, with title and URL. If search failed, state clearly that sources were not automatically verified.
- Respect the player's preferences, but correct requests that conflict with the game's mechanics and explain why.
- Write ALL descriptive text values in ${outputLanguage}. This applies to every field without exception.
- Keep official game names, character names, skill names, item names, and proper nouns in their original spelling.
- Translate and summarize non-${outputLanguage} search snippets. Do not copy full sentences from sources in another language.
- Translate article and source titles in notes into ${outputLanguage}; keep URLs unchanged.
- Before returning, check every field and rewrite any descriptive phrase that is not in ${outputLanguage}, preserving exact game terminology and proper nouns.
Return only a JSON object with a "fields" key containing every schema key and string value.
''';

    final body = {
      'model': model,
      'messages': [
        {
          'role': 'system',
          'content': 'You are an expert game-build author. Write all descriptive values in the requested output language. Preserve official game terminology and proper nouns. Follow the JSON schema exactly and never invent game mechanics.',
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
