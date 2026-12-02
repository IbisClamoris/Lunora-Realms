import 'dart:async';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class SteamProfile {
  final String steamId;
  final String personaName;
  final String? avatar;
  final String? profileUrl;
  const SteamProfile({required this.steamId, required this.personaName, this.avatar, this.profileUrl});
  factory SteamProfile.fromJson(Map<String, dynamic> json) => SteamProfile(
    steamId: json['steamId'] as String,
    personaName: json['personaName'] as String? ?? 'Steam user',
    avatar: json['avatar'] as String?,
    profileUrl: json['profileUrl'] as String?,
  );
}

class SteamGame {
  final int appId;
  final String name;
  final int playtimeMinutes;
  final int playtimeTwoWeeksMinutes;
  final String? iconUrl;
  final String? headerUrl;
  const SteamGame({
    required this.appId, required this.name, required this.playtimeMinutes,
    required this.playtimeTwoWeeksMinutes, this.iconUrl, this.headerUrl,
  });
  factory SteamGame.fromJson(Map<String, dynamic> json) => SteamGame(
    appId: (json['appId'] as num).toInt(),
    name: json['name'] as String? ?? 'Unknown Steam game',
    playtimeMinutes: (json['playtimeMinutes'] as num?)?.toInt() ?? 0,
    playtimeTwoWeeksMinutes: (json['playtimeTwoWeeksMinutes'] as num?)?.toInt() ?? 0,
    iconUrl: json['iconUrl'] as String?,
    headerUrl: json['headerUrl'] as String?,
  );
}

class SteamCatalogGame {
  final int appId;
  final String name;
  final String? imageUrl;
  final String? headerUrl;
  final String? price;
  const SteamCatalogGame({
    required this.appId, required this.name, this.imageUrl, this.headerUrl, this.price,
  });
  factory SteamCatalogGame.fromJson(Map<String, dynamic> json) => SteamCatalogGame(
    appId: (json['appId'] as num).toInt(),
    name: json['name'] as String? ?? 'Unknown Steam game',
    imageUrl: json['imageUrl'] as String?,
    headerUrl: json['headerUrl'] as String?,
    price: json['price'] as String?,
  );
}
class SteamGameDetails {
  final int appId;
  final String name;
  final String type;
  final String shortDescription;
  final String description;
  final String headerImage;
  final List<String> developers;
  final List<String> publishers;
  final String releaseDate;
  final List<String> genres;
  final List<String> categories;
  final Map<String, dynamic> platforms;
  final String website;
  final String storeUrl;
  final String price;

  const SteamGameDetails({
    required this.appId, required this.name, required this.type,
    required this.shortDescription, required this.description,
    required this.headerImage, required this.developers,
    required this.publishers, required this.releaseDate,
    required this.genres, required this.categories,
    required this.platforms, required this.website,
    required this.storeUrl, required this.price,
  });

  factory SteamGameDetails.fromJson(Map<String, dynamic> json) => SteamGameDetails(
    appId: (json['appId'] as num).toInt(),
    name: json['name'] as String? ?? '',
    type: json['type'] as String? ?? '',
    shortDescription: json['shortDescription'] as String? ?? '',
    description: json['description'] as String? ?? '',
    headerImage: json['headerImage'] as String? ?? '',
    developers: (json['developers'] as List<dynamic>? ?? []).cast<String>(),
    publishers: (json['publishers'] as List<dynamic>? ?? []).cast<String>(),
    releaseDate: json['releaseDate'] as String? ?? '',
    genres: (json['genres'] as List<dynamic>? ?? []).cast<String>(),
    categories: (json['categories'] as List<dynamic>? ?? []).cast<String>(),
    platforms: json['platforms'] as Map<String, dynamic>? ?? const {},
    website: json['website'] as String? ?? '',
    storeUrl: json['storeUrl'] as String? ?? '',
    price: json['price'] as String? ?? '',
  );
}
class SteamAchievement {
  final String apiName, name, description, icon, iconGray;
  final bool hidden, achieved;
  final int unlockTime;
  final double? rarity;
  const SteamAchievement({required this.apiName, required this.name,
    required this.description, required this.icon, required this.iconGray,
    required this.hidden, required this.achieved, required this.unlockTime,
    this.rarity});
  factory SteamAchievement.fromJson(Map<String, dynamic> json) => SteamAchievement(
    apiName: json['apiName'] as String? ?? '',
    name: json['name'] as String? ?? '',
    description: json['description'] as String? ?? '',
    icon: json['icon'] as String? ?? '',
    iconGray: json['iconGray'] as String? ?? '',
    hidden: json['hidden'] as bool? ?? false,
    achieved: json['achieved'] as bool? ?? false,
    unlockTime: (json['unlockTime'] as num?)?.toInt() ?? 0,
    rarity: (json['rarity'] as num?)?.toDouble(),
  );
}

class SteamAchievementSet {
  final int appId;
  final String gameName;
  final List<SteamAchievement> achievements;
  final bool schemaAvailable, rarityAvailable;
  const SteamAchievementSet({required this.appId, required this.gameName,
    required this.achievements, required this.schemaAvailable, required this.rarityAvailable});
  factory SteamAchievementSet.fromJson(Map<String, dynamic> json) => SteamAchievementSet(
    appId: (json['appId'] as num).toInt(),
    gameName: json['gameName'] as String? ?? '',
    achievements: (json['achievements'] as List<dynamic>? ?? [])
      .map((item) => SteamAchievement.fromJson(item as Map<String, dynamic>)).toList(),
    schemaAvailable: (json['source'] as Map<String, dynamic>?)?['schema'] as bool? ?? false,
    rarityAvailable: (json['source'] as Map<String, dynamic>?)?['global'] as bool? ?? false,
  );
}

class SteamService {
  SteamService._();
  static final instance = SteamService._();
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'steam_session_token';
  static const _steamIdKey = 'steam_session_id';
  static const _backendKey = 'steam_backend_url';
  static const defaultBackendUrl = 'http://127.0.0.1:8787';

  Future<String> backendUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getString(_backendKey) ?? defaultBackendUrl).replaceAll(RegExp(r'/+$'), '');
  }

  Future<void> setBackendUrl(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_backendKey, value.trim().replaceAll(RegExp(r'/+$'), ''));
  }

  Future<String?> _token() => _storage.read(key: _tokenKey);
  Future<void> disconnect() async { await _storage.delete(key: _tokenKey); await _storage.delete(key: _steamIdKey); }

  Future<Map<String, dynamic>> _get(String path, {String? token}) async {
    final base = await backendUrl();
    final headers = <String, String>{'accept': 'application/json'};
    final auth = token ?? await _token();
    if (auth != null && auth.isNotEmpty) headers['authorization'] = 'Bearer $auth';
    final response = await http.get(Uri.parse('$base$path'), headers: headers)
        .timeout(const Duration(seconds: 20));
    final data = response.body.isEmpty ? <String, dynamic>{} :
        jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['error'] ?? 'Backend error: HTTP ${response.statusCode}');
    }
    return data;
  }

  Future<SteamProfile?> profile() async {
    final token = await _token();
    if (token == null) return null;
    final steamId = await _storage.read(key: _steamIdKey) ?? '';
    try {
      return SteamProfile.fromJson(await _get('/api/steam/me', token: token));
    } catch (error) {
      if (error.toString().contains('Steam session missing or expired')) {
        await disconnect();
        return null;
      }
      if (steamId.isEmpty) rethrow;
      return SteamProfile(steamId: steamId, personaName: 'Steam user');
    }
  }

  Future<SteamProfile> connect() async {
    final start = await _get('/auth/steam/start', token: '');
    final state = start['state'] as String;
    final authUrl = Uri.parse(start['authUrl'] as String);
    final launched = await launchUrl(authUrl, mode: LaunchMode.externalApplication);
    if (!launched) throw Exception('Не удалось открыть страницу авторизации Steam.');

    final deadline = DateTime.now().add(const Duration(minutes: 10));
    while (DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(seconds: 2));
      final status = await _get('/auth/steam/status?state=${Uri.encodeQueryComponent(state)}', token: '');
      if (status['status'] == 'failed') {
        throw Exception(status['error'] ?? 'Steam authorization failed.');
      }
      if (status['status'] == 'complete') {
        await _storage.write(key: _tokenKey, value: status['token'] as String);
        await _storage.write(key: _steamIdKey, value: status['steamId'] as String);
        final result = await profile();
        if (result == null) throw Exception('Steam подключён, но профиль не загрузился.');
        return result;
      }
    }
    throw Exception('Время ожидания авторизации истекло. Попробуй подключить Steam ещё раз.');
  }

  Future<SteamGameDetails> gameDetails(int appId) async {
    final data = await _get('/api/store/app/$appId', token: '');
    return SteamGameDetails.fromJson(data);
  }
  Future<List<SteamCatalogGame>> searchCatalog(String term) async {
    final path = '/api/steam/catalog?term=' + Uri.encodeQueryComponent(term.trim());
    final data = await _get(path, token: '');
    return (data['games'] as List<dynamic>? ?? [])
        .map((item) => SteamCatalogGame.fromJson(item as Map<String, dynamic>))
        .toList();
  }
  Future<SteamAchievementSet> achievements(int appId) async =>
      SteamAchievementSet.fromJson(await _get('/api/steam/achievements/$appId'));

  Future<List<SteamGame>> games() async {
    final data = await _get('/api/steam/games');
    return (data['games'] as List<dynamic>? ?? [])
        .map((item) => SteamGame.fromJson(item as Map<String, dynamic>)).toList();
  }
}
