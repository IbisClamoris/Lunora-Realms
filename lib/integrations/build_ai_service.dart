import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../domain/build_engine.dart';

class BuildAiService {
  BuildAiService._();

  static const _storage = FlutterSecureStorage();
  static const _keyName = 'lunora_realms_gemini_api_key';
  static const model = 'gemini-3.8-flash';
  static const _endpoint =
      'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';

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
        'РџРѕРёСЃРє РёРіСЂРѕРІС‹С… РёСЃС‚РѕС‡РЅРёРєРѕРІ РІРµСЂРЅСѓР» HTTP ${response.statusCode}.',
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

  static Map<String, dynamic> _geminiSchema(BuildSchema schema) {
    final properties = <String, dynamic>{
      for (final field in schema.fields)
        field.key: {
          'type': 'STRING',
          'description': field.type == BuildFieldType.statList
              ? 'JSON array encoded as a string. Each item has name and value.'
              : field.label,
        },
    };
    return {
      'type': 'OBJECT',
      'properties': {
        'fields': {
          'type': 'OBJECT',
          'properties': properties,
          'required': schema.fields.map((f) => f.key).toList(),
        },
      },
      'required': ['fields'],
    };
  }

  static Future<Map<String, dynamic>> generate({
    required String apiKey,
    required String gameTitle,
    required String genre,
    required BuildSchema schema,
    required String preferences,
    required Map<String, String> currentValues,
  }) async {
    List<Map<String, String>> sources = [];
    String searchNotice = '';
    try {
      sources = await _searchGame(
        '$gameTitle official guide build progression skills stats items',
      );
      if (sources.isEmpty) searchNotice = 'РџРѕРёСЃРє РЅРµ РІРµСЂРЅСѓР» СЂРµР·СѓР»СЊС‚Р°С‚РѕРІ. РќРµ СѓС‚РІРµСЂР¶РґР°Р№, С‡С‚Рѕ С„Р°РєС‚С‹ РїСЂРѕРІРµСЂРµРЅС‹ РїРѕ РёРЅС‚РµСЂРЅРµС‚Сѓ.';
    } catch (error) {
      searchNotice =
          'РђРІС‚РѕРјР°С‚РёС‡РµСЃРєРёР№ РїРѕРёСЃРє РІСЂРµРјРµРЅРЅРѕ РЅРµРґРѕСЃС‚СѓРїРµРЅ: $error. РќРµ СѓС‚РІРµСЂР¶РґР°Р№, С‡С‚Рѕ С„Р°РєС‚С‹ РїСЂРѕРІРµСЂРµРЅС‹ РїРѕ РёРЅС‚РµСЂРЅРµС‚Сѓ.';
    }

    final sourceContext = sources.isEmpty
        ? 'РќР°РґС‘Р¶РЅС‹Рµ СЂРµР·СѓР»СЊС‚Р°С‚С‹ РїРѕРёСЃРєР° РЅРµ РїРѕР»СѓС‡РµРЅС‹.'
        : sources
              .map(
                (s) =>
                    '- ${s['title']}\n  URL: ${s['url']}\n  Р¤СЂР°РіРјРµРЅС‚: ${s['snippet']}',
              )
              .join('\n');

    final prompt =
        '''
РЎРѕР·РґР°Р№ РїРѕР»РЅРѕС†РµРЅРЅС‹Р№, РєРѕРЅРєСЂРµС‚РЅС‹Р№ Рё РїСЂРѕРІРµСЂСЏРµРјС‹Р№ РёРіСЂРѕРІРѕР№ Р±РёР»Рґ РґР»СЏ РёРіСЂС‹ "$gameTitle".
Р–Р°РЅСЂ РёР· Р±РёР±Р»РёРѕС‚РµРєРё: ${genre.isEmpty ? 'РЅРµ СѓРєР°Р·Р°РЅ' : genre}.
РўРёРї Р±РёР»РґР°: ${schema.name}.
РџРѕР»СЏ СЂРµР·СѓР»СЊС‚Р°С‚Р°: ${schema.fields.map((f) => '${f.key} (${f.label})').join('; ')}.
РџРѕР¶РµР»Р°РЅРёСЏ РёРіСЂРѕРєР°: ${preferences.trim().isEmpty ? 'РЅРµ Р·Р°РґР°РЅС‹' : preferences.trim()}.
РЈР¶Рµ РІРІРµРґС‘РЅРЅС‹Рµ РґР°РЅРЅС‹Рµ: ${jsonEncode(currentValues)}.

Р Р•Р—РЈР›Р¬РўРђРўР« РџРћРРЎРљРђ РџРћ РР“Р Р•:
$sourceContext
$searchNotice

РћР‘РЇР—РђРўР•Р›Р¬РќРћ:
- РСЃРїРѕР»СЊР·СѓР№ РЅР°Р№РґРµРЅРЅС‹Рµ РёСЃС‚РѕС‡РЅРёРєРё РєР°Рє РѕС‚РїСЂР°РІРЅСѓСЋ С‚РѕС‡РєСѓ, РЅРѕ РЅРµ СЃС‡РёС‚Р°Р№ СЃРЅРёРїРїРµС‚С‹ РїРѕР»РЅС‹Рј РїРѕРґС‚РІРµСЂР¶РґРµРЅРёРµРј С„Р°РєС‚Р°.
- РќРµ РїРѕРґРјРµРЅСЏР№ РёРіСЂСѓ Р¶Р°РЅСЂРѕРІС‹Рј С€Р°Р±Р»РѕРЅРѕРј. РЈС‡РёС‚С‹РІР°Р№ РєРѕРЅРєСЂРµС‚РЅС‹Рµ РїР°С‚С‡Рё, РІРµСЂСЃРёРё, РїСЂР°РІРёР»Р° Рё РѕРіСЂР°РЅРёС‡РµРЅРёСЏ РёРіСЂС‹.
- Р—Р°РїРѕР»РЅРё РєР°Р¶РґРѕРµ РїРѕР»Рµ СЃС…РµРјС‹ РєРѕРЅРєСЂРµС‚РЅС‹РјРё СЂРµРєРѕРјРµРЅРґР°С†РёСЏРјРё. РќРµ РѕСЃС‚Р°РІР»СЏР№ РїРѕР»СЏ РїСѓСЃС‚С‹РјРё Р±РµР· РїСЂРёС‡РёРЅС‹.
- РџСЂРѕРєР°С‡РєСѓ СЂР°СЃРїРёС€Рё РїРѕ СѓСЂРѕРІРЅСЏРј РёР»Рё РїРѕРЅСЏС‚РЅС‹Рј СЌС‚Р°РїР°Рј СЃ РєРѕРЅРєСЂРµС‚РЅС‹РјРё Р·РЅР°С‡РµРЅРёСЏРјРё С…Р°СЂР°РєС‚РµСЂРёСЃС‚РёРє, РЅР°РІС‹РєР°РјРё, РїРµСЂРєР°РјРё, РїСЂРµРґРјРµС‚Р°РјРё Рё РїРѕСЂСЏРґРєРѕРј РёС… РїРѕР»СѓС‡РµРЅРёСЏ.
- Р”Р»СЏ statList РІРµСЂРЅРё JSON-РјР°СЃСЃРёРІ СЃС‚СЂРѕРєРѕР№: [{"name":"РЅР°Р·РІР°РЅРёРµ СЃС‚Р°С‚Р°","value":"Р·РЅР°С‡РµРЅРёРµ"}].
- РќРµ РІС‹РґСѓРјС‹РІР°Р№ РЅР°Р·РІР°РЅРёСЏ РїСЂРµРґРјРµС‚РѕРІ, РЅР°РІС‹РєРѕРІ, С‚СЂРµР±РѕРІР°РЅРёСЏ, С†РёС„СЂС‹ Рё СѓСЂРѕРІРЅРё. Р•СЃР»Рё С„Р°РєС‚ РЅРµ СѓРґР°Р»РѕСЃСЊ РїРѕРґС‚РІРµСЂРґРёС‚СЊ, СЏРІРЅРѕ РїРѕРјРµС‚СЊ РµРіРѕ РєР°Рє С‚СЂРµР±СѓСЋС‰РёР№ РїСЂРѕРІРµСЂРєРё.
- Р’ РїРѕР»Рµ notes РїРµСЂРµС‡РёСЃР»Рё С‚РѕР»СЊРєРѕ СЂРµР°Р»СЊРЅРѕ РїРѕР»СѓС‡РµРЅРЅС‹Рµ СЂРµР·СѓР»СЊС‚Р°С‚С‹ РїРѕРёСЃРєР°: РЅР°Р·РІР°РЅРёРµ Рё URL. Р•СЃР»Рё РїРѕРёСЃРє РЅРµ СЃСЂР°Р±РѕС‚Р°Р», РїСЂСЏРјРѕ СѓРєР°Р¶Рё, С‡С‚Рѕ РёСЃС‚РѕС‡РЅРёРєРё Р°РІС‚РѕРјР°С‚РёС‡РµСЃРєРё РЅРµ РїСЂРѕРІРµСЂРµРЅС‹.
- РЈС‡РёС‚С‹РІР°Р№ РІРІРµРґС‘РЅРЅС‹Рµ РїРѕР»СЊР·РѕРІР°С‚РµР»РµРј РїРѕР¶РµР»Р°РЅРёСЏ, РЅРѕ РёСЃРїСЂР°РІР»СЏР№ РЅРµСЃРѕРІРјРµСЃС‚РёРјС‹Рµ СЃ РјРµС…Р°РЅРёРєР°РјРё РёРіСЂС‹ Р·Р°РїСЂРѕСЃС‹ Рё РѕР±СЉСЏСЃРЅСЏР№ РїРѕС‡РµРјСѓ.
- РЇР·С‹Рє РѕС‚РІРµС‚Р°: СЂСѓСЃСЃРєРёР№.
Р’РµСЂРЅРё С‚РѕР»СЊРєРѕ JSON-РѕР±СЉРµРєС‚ СЃ РєР»СЋС‡РѕРј "fields", РІРЅСѓС‚СЂРё РєРѕС‚РѕСЂРѕРіРѕ РµСЃС‚СЊ РІСЃРµ РєР»СЋС‡Рё СЃС…РµРјС‹ Рё СЃС‚СЂРѕРєРѕРІС‹Рµ Р·РЅР°С‡РµРЅРёСЏ.
''';

    final uri = Uri.parse(_endpoint);
    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey.trim(),
          },
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {
                  'text': 'РўС‹ РѕРїС‹С‚РЅС‹Р№ Р°РІС‚РѕСЂ РёРіСЂРѕРІС‹С… Р±РёР»РґРѕРІ. РћС‚РІРµС‡Р°Р№ РїСЂРµРґРјРµС‚РЅРѕ, РЅРµ РІС‹РґСѓРјС‹РІР°Р№ РёРіСЂРѕРІС‹Рµ РјРµС…Р°РЅРёРєРё Рё СЃС‚СЂРѕРіРѕ СЃРѕР±Р»СЋРґР°Р№ С„РѕСЂРјР°С‚ JSON.',
                },
              ],
            },
            'contents': [
              {
                'role': 'user',
                'parts': [
                  {'text': prompt},
                ],
              },
            ],
            'generationConfig': {
              'temperature': 0.35,
              'maxOutputTokens': 8192,
              'responseMimeType': 'application/json',
              'responseSchema': _geminiSchema(schema),
            },
          }),
        )
        .timeout(const Duration(minutes: 3));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'РћС€РёР±РєР° Gemini API (${response.statusCode})';
      try {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        message = data['error']?['message']?.toString() ?? message;
      } catch (_) {}
      throw Exception(message);
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List? ?? const [];
    if (candidates.isEmpty || candidates.first is! Map) {
      final feedback = data['promptFeedback'];
      throw Exception(
        feedback?['blockReason']?.toString() ?? 'Gemini РЅРµ РІРµСЂРЅСѓР» РѕС‚РІРµС‚. РџРѕРїСЂРѕР±СѓР№ РµС‰С‘ СЂР°Р·.',
      );
    }
    final content = (candidates.first as Map)['content'];
    final parts = content is Map
        ? content['parts'] as List? ?? const []
        : const [];
    final outputText = parts
        .whereType<Map>()
        .map((part) => part['text']?.toString() ?? '')
        .join()
        .trim();
    if (outputText.isEmpty)
      throw Exception(
        'Gemini РІРµСЂРЅСѓР» РїСѓСЃС‚РѕР№ РѕС‚РІРµС‚. РџРѕРїСЂРѕР±СѓР№ РµС‰С‘ СЂР°Р·.',
      );

    final decoded = jsonDecode(outputText) as Map<String, dynamic>;
    final rawFields = decoded['fields'];
    if (rawFields is! Map)
      throw Exception(
        'РР РІРµСЂРЅСѓР» РѕС‚РІРµС‚ РІ РЅРµРѕР¶РёРґР°РЅРЅРѕРј С„РѕСЂРјР°С‚Рµ.',
      );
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
