import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'domain/build_engine.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'integrations/steam_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
  await GameStore.instance.init();
  runApp(const RealmsApp());
}

class RealmTheme {
  final String id, name, decor, decorSecondary, brandMark;
  final Color bg, surface, panel, accent, text, muted;
  const RealmTheme(
    this.id,
    this.name,
    this.bg,
    this.surface,
    this.panel,
    this.accent,
    this.text,
    this.muted,
    this.decor,
    this.decorSecondary,
    this.brandMark,
  );
  static const all = <RealmTheme>[
    RealmTheme(
      'botanical',
      'Botanical',
      Color(0xFFF0F1E8),
      Color(0xFFFAF9F2),
      Color(0xFFE2E8D9),
      Color(0xFF71845E),
      Color(0xFF303A2B),
      Color(0xFF65715D),
      'assets/themes/botanical/decor/vetochka-evkalipta.svg',
      'assets/themes/botanical/decor/rastitelnyy-siluet.svg',
      'assets/themes/botanical/decor/vetochka-evkalipta.svg',
    ),
    RealmTheme(
      'lavender',
      'Lavender',
      Color(0xFFF0ECF5),
      Color(0xFFFAF7FC),
      Color(0xFFE5DDED),
      Color(0xFF9580AE),
      Color(0xFF393044),
      Color(0xFF71667D),
      'assets/themes/lavender/decor/vetochka-lavandy.svg',
      'assets/themes/lavender/decor/buket-lavandy.svg',
      'assets/themes/lavender/decor/vetochka-lavandy.svg',
    ),
    RealmTheme(
      'midnight',
      'Midnight',
      Color(0xFF171B30),
      Color(0xFF202641),
      Color(0xFF292F4D),
      Color(0xFFB4A7DF),
      Color(0xFFF5F1FC),
      Color(0xFFD0CBE0),
      'assets/themes/midnight/decor/alhimicheskiy-ornament.svg',
      'assets/themes/midnight/decor/sozvezdie.svg',
      'assets/themes/midnight/decor/alhimicheskiy-ornament.svg',
    ),
    RealmTheme(
      'moonlight',
      'Moonlight',
      Color(0xFF202943),
      Color(0xFF293451),
      Color(0xFF34415F),
      Color(0xFFC8CBEA),
      Color(0xFFFAF8FF),
      Color(0xFFD5D9EA),
      'assets/themes/moonlight/decor/vetochka-s-lunoy.svg',
      'assets/themes/moonlight/decor/sozvezdie.svg',
      'assets/themes/moonlight/decor/malenkaya-luna.svg',
    ),
    RealmTheme(
      'rose_garden',
      'Rose Garden',
      Color(0xFFF5ECEB),
      Color(0xFFFCF7F4),
      Color(0xFFEEDCDA),
      Color(0xFFB77D84),
      Color(0xFF49343A),
      Color(0xFF7C6268),
      'assets/themes/rose_garden/decor/roza.svg',
      'assets/themes/rose_garden/decor/venok.svg',
      'assets/themes/rose_garden/decor/roza.svg',
    ),
    RealmTheme(
      'vintage_library',
      'Vintage Library',
      Color(0xFFEAE0CC),
      Color(0xFFF7F0E2),
      Color(0xFFDED0B5),
      Color(0xFF92734B),
      Color(0xFF382D22),
      Color(0xFF71604D),
      'assets/themes/vintage_library/decor/raskrytaya-kniga.svg',
      'assets/themes/vintage_library/decor/chernilnica-s-perom.svg',
      'assets/themes/vintage_library/decor/chernilnica-s-perom.svg',
    ),
  ];
  bool get dark => id == 'midnight' || id == 'moonlight';
}

class ThemeIcon extends StatelessWidget {
  final RealmTheme theme;
  final String name;
  final double size;
  final double opacity;

  const ThemeIcon({
    super.key,
    required this.theme,
    required this.name,
    this.size = 24,
    this.opacity = 1,
  });

  int get _assetSize => size <= 16
      ? 16
      : size <= 20
      ? 20
      : size <= 24
      ? 24
      : size <= 32
      ? 32
      : 48;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: opacity,
    child: ColorFiltered(
      colorFilter: theme.dark
          ? ColorFilter.mode(theme.accent, BlendMode.srcIn)
          : const ColorFilter.mode(Colors.transparent, BlendMode.dst),
      child: SvgPicture.asset(
        'assets/themes/${theme.id}/icons/$_assetSize/$name.svg',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      ),
    ),
  );
}

class Game {
  final int? id;
  final String title, platform, status, genre;
  final int? steamAppId, playtimeMinutes;
  final String? iconUrl, headerUrl;
  Game({
    this.id,
    required this.title,
    required this.platform,
    required this.status,
    required this.genre,
    this.steamAppId,
    this.playtimeMinutes,
    this.iconUrl,
    this.headerUrl,
  });
  Map<String, Object?> toMap() => {
    'title': title,
    'platform': platform,
    'status': status,
    'genre': genre,
    'steam_app_id': steamAppId,
    'playtime_minutes': playtimeMinutes,
    'icon_url': iconUrl,
    'header_url': headerUrl,
  };
  factory Game.fromMap(Map<String, Object?> m) => Game(
    id: m['id'] as int,
    title: m['title'] as String,
    platform: m['platform'] as String,
    status: m['status'] as String,
    genre: m['genre'] as String,
    steamAppId: m['steam_app_id'] as int?,
    playtimeMinutes: m['playtime_minutes'] as int?,
    iconUrl: m['icon_url'] as String?,
    headerUrl: m['header_url'] as String?,
  );
}

class RealmCharacter {
  final int? id;
  final int? gameId;
  final String name, role, imagePath, biography, notes, appearance, attributes;

  const RealmCharacter({
    this.id,
    this.gameId,
    required this.name,
    this.role = '',
    this.imagePath = '',
    this.biography = '',
    this.notes = '',
    this.appearance = '',
    this.attributes = '[]',
  });

  factory RealmCharacter.fromMap(Map<String, Object?> map) => RealmCharacter(
    id: map['id'] as int?,
    gameId: map['game_id'] as int?,
    name: map['name'] as String,
    role: map['role'] as String? ?? '',
    imagePath: map['image_path'] as String? ?? '',
    biography: map['biography'] as String? ?? '',
    notes: map['notes'] as String? ?? '',
    appearance: map['appearance'] as String? ?? '',
    attributes: map['attributes'] as String? ?? '[]',
  );
}

class GameBuild {
  final int? id;
  final int gameId;
  final String title;
  final String schemaId;
  final String data;
  final DateTime updatedAt;

  const GameBuild({
    this.id,
    required this.gameId,
    required this.title,
    required this.schemaId,
    required this.data,
    required this.updatedAt,
  });

  factory GameBuild.fromMap(Map<String, Object?> m) => GameBuild(
    id: m['id'] as int,
    gameId: m['game_id'] as int,
    title: m['title'] as String,
    schemaId: m['schema_id'] as String,
    data: m['data'] as String,
    updatedAt: DateTime.parse(m['updated_at'] as String),
  );
}

class DiaryEntry {
  final int? id;
  final int gameId;
  final int? characterId;
  final String title, content, attachments;
  final DateTime createdAt;
  const DiaryEntry({
    this.id,
    required this.gameId,
    this.characterId,
    required this.title,
    required this.content,
    required this.attachments,
    required this.createdAt,
  });
  factory DiaryEntry.fromMap(Map<String, Object?> m) => DiaryEntry(
    id: m['id'] as int?,
    gameId: m['game_id'] as int,
    characterId: m['character_id'] as int?,
    title: m['title'] as String,
    content: m['content'] as String,
    attachments: m['attachments'] as String? ?? '[]',
    createdAt: DateTime.parse(m['created_at'] as String),
  );
}

class RealmAchievement {
  final int? id;
  final int gameId;
  final String source, title, description, apiName, iconUrl;
  final bool achieved, hidden;
  final int unlockTime;
  final double? rarity;
  const RealmAchievement({
    this.id,
    required this.gameId,
    required this.source,
    required this.title,
    required this.description,
    this.apiName = '',
    this.iconUrl = '',
    this.achieved = false,
    this.hidden = false,
    this.unlockTime = 0,
    this.rarity,
  });
  factory RealmAchievement.fromMap(Map<String, Object?> m) => RealmAchievement(
    id: m['id'] as int?,
    gameId: m['game_id'] as int,
    source: m['source'] as String,
    title: m['title'] as String,
    description: m['description'] as String? ?? '',
    apiName: m['api_name'] as String? ?? '',
    iconUrl: m['icon_url'] as String? ?? '',
    achieved: (m['achieved'] as int? ?? 0) == 1,
    hidden: (m['hidden'] as int? ?? 0) == 1,
    unlockTime: m['unlock_time'] as int? ?? 0,
    rarity: (m['rarity'] as num?)?.toDouble(),
  );
}

class PlaySession {
  final int? id;
  final int gameId;
  final int durationMinutes;
  final DateTime playedAt;
  final String note;
  const PlaySession({
    this.id,
    required this.gameId,
    required this.durationMinutes,
    required this.playedAt,
    this.note = '',
  });
  factory PlaySession.fromMap(Map<String, Object?> m) => PlaySession(
    id: m['id'] as int?,
    gameId: m['game_id'] as int,
    durationMinutes: m['duration_minutes'] as int,
    playedAt: DateTime.parse(m['played_at'] as String),
    note: m['note'] as String? ?? '',
  );
}

class GameStore {
  GameStore._();
  static final instance = GameStore._();
  Database? db;

  Future<void> init() async {
    final dir = await getApplicationSupportDirectory();
    await Directory(dir.path).create(recursive: true);
    db = await openDatabase(
      p.join(dir.path, 'lunora_realms.db'),
      version: 9,
      onCreate: (d, v) async {
        await d.execute(
          'CREATE TABLE games(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,platform TEXT NOT NULL,status TEXT NOT NULL,genre TEXT NOT NULL,steam_app_id INTEGER,playtime_minutes INTEGER,icon_url TEXT,header_url TEXT)',
        );
        await d.execute(
          'CREATE TABLE builds(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,title TEXT NOT NULL,schema_id TEXT NOT NULL,data TEXT NOT NULL,updated_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)',
        );
        await d.execute('CREATE INDEX idx_builds_game_id ON builds(game_id)');
        await d.execute(
          "CREATE TABLE characters(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER,name TEXT NOT NULL,role TEXT NOT NULL DEFAULT '',appearance TEXT NOT NULL DEFAULT '',image_path TEXT NOT NULL DEFAULT '',biography TEXT NOT NULL DEFAULT '',notes TEXT NOT NULL DEFAULT '',attributes TEXT NOT NULL DEFAULT '[]',FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE SET NULL)",
        );
        await d.execute(
          "CREATE TABLE character_builds(character_id INTEGER NOT NULL,build_id INTEGER NOT NULL,PRIMARY KEY(character_id,build_id),FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE CASCADE,FOREIGN KEY(build_id) REFERENCES builds(id) ON DELETE CASCADE)",
        );
        await d.execute(
          'CREATE UNIQUE INDEX idx_games_steam_app_id ON games(steam_app_id) WHERE steam_app_id IS NOT NULL',
        );
        await d.execute(
          "CREATE TABLE diary_entries(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,character_id INTEGER,title TEXT NOT NULL,content TEXT NOT NULL,attachments TEXT NOT NULL DEFAULT '[]',created_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE SET NULL)",
        );
        await d.execute(
          'CREATE INDEX idx_diary_created_at ON diary_entries(created_at DESC)',
        );
        await d.execute(
          "CREATE TABLE achievements(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,source TEXT NOT NULL,api_name TEXT,title TEXT NOT NULL,description TEXT NOT NULL DEFAULT '',icon_url TEXT NOT NULL DEFAULT '',achieved INTEGER NOT NULL DEFAULT 0,unlock_time INTEGER NOT NULL DEFAULT 0,rarity REAL,hidden INTEGER NOT NULL DEFAULT 0,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)",
        );
        await d.execute(
          'CREATE UNIQUE INDEX idx_achievements_steam_api ON achievements(game_id,api_name) WHERE api_name IS NOT NULL AND api_name != \'\'',
        );
        await d.execute(
          'CREATE INDEX idx_achievements_game ON achievements(game_id,achieved)',
        );
        await d.execute(
          "CREATE TABLE play_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,duration_minutes INTEGER NOT NULL,played_at TEXT NOT NULL,note TEXT NOT NULL DEFAULT '',FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)",
        );
        await d.execute(
          'CREATE INDEX idx_play_sessions_date ON play_sessions(played_at DESC)',
        );
      },
      onUpgrade: (d, oldVersion, newVersion) async {
        if (oldVersion < 9) {
          await d.execute(
            "ALTER TABLE achievements ADD COLUMN hidden INTEGER NOT NULL DEFAULT 0",
          );
        }
        if (oldVersion < 8) {
          await d.execute(
            "CREATE TABLE play_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,duration_minutes INTEGER NOT NULL,played_at TEXT NOT NULL,note TEXT NOT NULL DEFAULT '',FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)",
          );
          await d.execute(
            'CREATE INDEX idx_play_sessions_date ON play_sessions(played_at DESC)',
          );
        }
        if (oldVersion < 7) {
          await d.execute(
            "CREATE TABLE achievements(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,source TEXT NOT NULL,api_name TEXT,title TEXT NOT NULL,description TEXT NOT NULL DEFAULT '',icon_url TEXT NOT NULL DEFAULT '',achieved INTEGER NOT NULL DEFAULT 0,unlock_time INTEGER NOT NULL DEFAULT 0,rarity REAL,hidden INTEGER NOT NULL DEFAULT 0,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)",
          );
          await d.execute(
            'CREATE UNIQUE INDEX idx_achievements_steam_api ON achievements(game_id,api_name) WHERE api_name IS NOT NULL AND api_name != \'\'',
          );
          await d.execute(
            'CREATE INDEX idx_achievements_game ON achievements(game_id,achieved)',
          );
        }
        if (oldVersion < 6) {
          await d.execute(
            "CREATE TABLE diary_entries(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,character_id INTEGER,title TEXT NOT NULL,content TEXT NOT NULL,attachments TEXT NOT NULL DEFAULT '[]',created_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE SET NULL)",
          );
          await d.execute(
            'CREATE INDEX idx_diary_created_at ON diary_entries(created_at DESC)',
          );
        }
        if (oldVersion >= 4 && oldVersion < 5) {
          await d.execute(
            "ALTER TABLE characters ADD COLUMN image_path TEXT NOT NULL DEFAULT ''",
          );
        }
        if (oldVersion < 4) {
          await d.execute(
            "CREATE TABLE characters(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER,name TEXT NOT NULL,role TEXT NOT NULL DEFAULT '',appearance TEXT NOT NULL DEFAULT '',image_path TEXT NOT NULL DEFAULT '',biography TEXT NOT NULL DEFAULT '',notes TEXT NOT NULL DEFAULT '',attributes TEXT NOT NULL DEFAULT '[]',FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE SET NULL)",
          );
          await d.execute(
            "CREATE TABLE character_builds(character_id INTEGER NOT NULL,build_id INTEGER NOT NULL,PRIMARY KEY(character_id,build_id),FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE CASCADE,FOREIGN KEY(build_id) REFERENCES builds(id) ON DELETE CASCADE)",
          );
        }
        if (oldVersion < 2) {
          await d.execute(
            'CREATE TABLE builds(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,title TEXT NOT NULL,schema_id TEXT NOT NULL,data TEXT NOT NULL,updated_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)',
          );
          await d.execute('CREATE INDEX idx_builds_game_id ON builds(game_id)');
        }
        if (oldVersion < 3) {
          await d.execute('ALTER TABLE games ADD COLUMN steam_app_id INTEGER');
          await d.execute(
            'ALTER TABLE games ADD COLUMN playtime_minutes INTEGER',
          );
          await d.execute('ALTER TABLE games ADD COLUMN icon_url TEXT');
          await d.execute('ALTER TABLE games ADD COLUMN header_url TEXT');
          await d.execute(
            'CREATE UNIQUE INDEX idx_games_steam_app_id ON games(steam_app_id) WHERE steam_app_id IS NOT NULL',
          );
        }
      },
    );
    await db!.execute('PRAGMA foreign_keys = ON');
  }

  Future<List<Game>> games() async =>
      (await db!.query('games', orderBy: 'id DESC')).map(Game.fromMap).toList();

  Future<Game?> game(int id) async {
    final rows = await db!.query(
      'games',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : Game.fromMap(rows.first);
  }

  Future<void> add(Game g) async {
    await db!.insert('games', g.toMap());
  }

  Future<bool> addCatalogGame(SteamCatalogGame item) async {
    final existing = await db!.query(
      'games',
      where: 'steam_app_id = ?',
      whereArgs: [item.appId],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;
    await db!.insert('games', {
      'title': item.name,
      'platform': 'Steam',
      'status': '\u041d\u0435 \u043d\u0430\u0447\u0430\u0442\u0430',
      'genre': '',
      'steam_app_id': item.appId,
      'playtime_minutes': 0,
      'icon_url': item.imageUrl,
      'header_url': item.headerUrl,
    });
    return true;
  }

  Future<bool> containsSteamGame(int appId) async {
    final rows = await db!.query(
      'games',
      where: 'steam_app_id = ?',
      whereArgs: [appId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> updateSteamGenre(int appId, String genre) async {
    await db!.update(
      'games',
      {'genre': genre},
      where: 'steam_app_id = ?',
      whereArgs: [appId],
    );
  }

  Future<void> updateStatus(int id, String status) async {
    await db!.update(
      'games',
      {'status': status},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> importSteamGames(List<SteamGame> imported) async {
    return db!.transaction((txn) async {
      var added = 0;
      for (final item in imported) {
        final existing = await txn.query(
          'games',
          where: 'steam_app_id = ?',
          whereArgs: [item.appId],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('games', {
            'title': item.name,
            'platform': 'Steam',
            'status': '\u041d\u0435 \u043d\u0430\u0447\u0430\u0442\u043e',
            'genre': '',
            'steam_app_id': item.appId,
            'playtime_minutes': item.playtimeMinutes,
            'icon_url': item.iconUrl,
            'header_url': item.headerUrl,
          });
          added++;
        } else {
          await txn.update(
            'games',
            {
              'playtime_minutes': item.playtimeMinutes,
              'icon_url': item.iconUrl,
              'header_url': item.headerUrl,
            },
            where: 'steam_app_id = ?',
            whereArgs: [item.appId],
          );
        }
      }
      return added;
    });
  }

  Future<List<PlaySession>> playSessions() async => (await db!.query(
    'play_sessions',
    orderBy: 'played_at DESC',
  )).map(PlaySession.fromMap).toList();

  Future<void> addPlaySession(PlaySession session) async {
    await db!.insert('play_sessions', {
      'game_id': session.gameId,
      'duration_minutes': session.durationMinutes,
      'played_at': session.playedAt.toIso8601String(),
      'note': session.note,
    });
  }

  Future<void> deletePlaySession(int id) async =>
      db!.delete('play_sessions', where: 'id = ?', whereArgs: [id]);

  Future<List<GameBuild>> builds({int? gameId}) async {
    final rows = await db!.query(
      'builds',
      where: gameId == null ? null : 'game_id = ?',
      whereArgs: gameId == null ? null : [gameId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(GameBuild.fromMap).toList();
  }

  Future<void> addBuild(GameBuild build) async {
    await db!.insert('builds', {
      'game_id': build.gameId,
      'title': build.title,
      'schema_id': build.schemaId,
      'data': build.data,
      'updated_at': build.updatedAt.toIso8601String(),
    });
  }

  Future<void> updateBuild(GameBuild build) async {
    if (build.id == null) throw ArgumentError('Для обновления билда нужен ID');
    await db!.update(
      'builds',
      {
        'title': build.title,
        'schema_id': build.schemaId,
        'data': build.data,
        'updated_at': build.updatedAt.toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [build.id],
    );
  }

  Future<List<DiaryEntry>> diaryEntries({int? gameId}) async {
    final rows = await db!.query(
      'diary_entries',
      where: gameId == null ? null : 'game_id = ?',
      whereArgs: gameId == null ? null : [gameId],
      orderBy: 'created_at DESC',
    );
    return rows.map(DiaryEntry.fromMap).toList();
  }

  Future<void> saveDiaryEntry(DiaryEntry entry) async {
    final values = {
      'game_id': entry.gameId,
      'character_id': entry.characterId,
      'title': entry.title,
      'content': entry.content,
      'attachments': entry.attachments,
      'created_at': entry.createdAt.toIso8601String(),
    };
    if (entry.id == null) {
      await db!.insert('diary_entries', values);
    } else {
      await db!.update(
        'diary_entries',
        values,
        where: 'id = ?',
        whereArgs: [entry.id],
      );
    }
  }

  Future<void> deleteDiaryEntry(int id) async =>
      db!.delete('diary_entries', where: 'id = ?', whereArgs: [id]);

  Future<List<RealmAchievement>> achievements({int? gameId}) async {
    final rows = await db!.query(
      'achievements',
      where: gameId == null ? null : 'game_id = ?',
      whereArgs: gameId == null ? null : [gameId],
      orderBy: 'achieved DESC, title COLLATE NOCASE',
    );
    return rows.map(RealmAchievement.fromMap).toList();
  }

  Future<void> syncSteamAchievements(
    int gameId,
    List<SteamAchievement> items,
  ) async {
    await db!.transaction((txn) async {
      for (final item in items) {
        final values = {
          'game_id': gameId,
          'source': 'steam',
          'api_name': item.apiName,
          'title': item.name,
          'description': item.description,
          'icon_url': item.achieved
              ? item.icon
              : (item.iconGray.isNotEmpty ? item.iconGray : item.icon),
          'achieved': item.achieved ? 1 : 0,
          'unlock_time': item.unlockTime,
          'rarity': item.rarity,
          'hidden': item.hidden ? 1 : 0,
        };
        final existing = await txn.query(
          'achievements',
          where: 'game_id = ? AND api_name = ?',
          whereArgs: [gameId, item.apiName],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('achievements', values);
        } else {
          await txn.update(
            'achievements',
            values,
            where: 'game_id = ? AND api_name = ?',
            whereArgs: [gameId, item.apiName],
          );
        }
      }
    });
  }

  Future<void> saveCustomAchievement(RealmAchievement item) async {
    final values = {
      'game_id': item.gameId,
      'source': 'custom',
      'api_name': null,
      'title': item.title,
      'description': item.description,
      'icon_url': '',
      'achieved': item.achieved ? 1 : 0,
      'unlock_time': item.unlockTime,
      'rarity': null,
    };
    if (item.id == null) {
      await db!.insert('achievements', values);
    } else {
      await db!.update(
        'achievements',
        values,
        where: 'id = ? AND source = ?',
        whereArgs: [item.id, 'custom'],
      );
    }
  }

  Future<void> deleteAchievement(int id) async => db!.delete(
    'achievements',
    where: 'id = ? AND source = ?',
    whereArgs: [id, 'custom'],
  );

  Future<List<RealmCharacter>> characters() async => (await db!.query(
    'characters',
    orderBy: 'name COLLATE NOCASE',
  )).map(RealmCharacter.fromMap).toList();

  Future<int> saveCharacter(
    RealmCharacter character,
    List<int> buildIds,
  ) async {
    return db!.transaction((txn) async {
      final values = {
        'game_id': character.gameId,
        'name': character.name,
        'role': character.role,
        'image_path': character.imagePath,
        'biography': character.biography,
        'notes': character.notes,
        'appearance': character.appearance,
        'attributes': character.attributes,
      };
      final int id;
      if (character.id == null) {
        id = await txn.insert('characters', values);
      } else {
        id = character.id!;
        await txn.update(
          'characters',
          values,
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      await txn.delete(
        'character_builds',
        where: 'character_id = ?',
        whereArgs: [id],
      );
      for (final buildId in buildIds) {
        await txn.insert('character_builds', {
          'character_id': id,
          'build_id': buildId,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      return id;
    });
  }

  Future<void> deleteCharacter(int id) async =>
      db!.delete('characters', where: 'id = ?', whereArgs: [id]);

  Future<List<GameBuild>> characterBuilds(int characterId) async {
    final rows = await db!.rawQuery(
      'SELECT b.* FROM builds b INNER JOIN character_builds cb ON cb.build_id = b.id WHERE cb.character_id = ? ORDER BY b.updated_at DESC',
      [characterId],
    );
    return rows.map(GameBuild.fromMap).toList();
  }

  Future<void> attachBuild(int characterId, int buildId) async {
    await db!.insert('character_builds', {
      'character_id': characterId,
      'build_id': buildId,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> detachBuild(int characterId, int buildId) async {
    await db!.delete(
      'character_builds',
      where: 'character_id = ? AND build_id = ?',
      whereArgs: [characterId, buildId],
    );
  }
}

class RealmsApp extends StatefulWidget {
  const RealmsApp({super.key});
  @override
  State<RealmsApp> createState() => _RealmsAppState();
}

class _RealmsAppState extends State<RealmsApp> {
  static const MethodChannel _windowIconChannel = MethodChannel(
    'lunora_realms/window_icon',
  );
  RealmTheme theme = RealmTheme.all[3];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('realm_theme');
    if (mounted) {
      setState(
        () => theme = RealmTheme.all.firstWhere(
          (x) => x.id == id,
          orElse: () => RealmTheme.all[3],
        ),
      );
      await _updateWindowIcon(theme);
    }
  }

  Future<void> _updateWindowIcon(RealmTheme selectedTheme) async {
    if (!Platform.isWindows) return;
    try {
      final iconData = await rootBundle.load(
        'assets/icons/themes/${selectedTheme.id}.ico',
      );
      final directory = await getApplicationSupportDirectory();
      final iconFile = File(
        p.join(directory.path, 'lunora_realms_${selectedTheme.id}.ico'),
      );
      final bytes = iconData.buffer.asUint8List(
        iconData.offsetInBytes,
        iconData.lengthInBytes,
      );
      await iconFile.writeAsBytes(bytes, flush: true);
      await _windowIconChannel.invokeMethod<bool>(
        'setWindowIcon',
        iconFile.path,
      );
    } catch (_) {
      // Keep the current window icon if the theme asset cannot be applied.
    }
  }

  Future<void> _change(RealmTheme t) async {
    setState(() => theme = t);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('realm_theme', t.id);
    await _updateWindowIcon(t);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Lunora Realms',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      brightness: theme.dark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: theme.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: theme.accent,
        brightness: theme.dark ? Brightness.dark : Brightness.light,
        surface: theme.surface,
      ),
    ),
    home: Shell(theme: theme, onTheme: _change),
  );
}

class Shell extends StatefulWidget {
  final RealmTheme theme;
  final ValueChanged<RealmTheme> onTheme;
  const Shell({super.key, required this.theme, required this.onTheme});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int page = 0, refresh = 0;
  int _statsPeriodDays = 30;
  String _gameQuery = '';
  String _librarySort = 'Добавлены недавно';
  bool _libraryAscending = false;
  String _libraryStatus = 'Все статусы';
  SteamProfile? _steamProfile;
  bool _steamBusy = false;
  String? _steamError;
  String _gameAchievementFilter = 'Все';
  bool _genreSyncBusy = false;
  int _genreSyncDone = 0, _genreSyncTotal = 0;
  int? _steamImported;
  int? _achievementGameId;
  bool _achievementSyncing = false;
  final nav = <({String icon, String title})>[
    (icon: 'home', title: 'Обзор'),
    (icon: 'games', title: 'Библиотека'),
    (icon: 'tasks', title: 'Билды'),
    (icon: 'diary', title: 'Персонажи'),
    (icon: 'books', title: 'Дневник'),
    (icon: 'success', title: 'Достижения'),
    (icon: 'study', title: 'Статистика'),
    (icon: 'settings', title: 'Настройки'),
  ];
  @override
  void initState() {
    super.initState();
    _restoreSteam();
  }

  Future<void> _restoreSteam() async {
    try {
      final profile = await SteamService.instance.profile();
      if (mounted && profile != null) setState(() => _steamProfile = profile);
    } catch (_) {
      // Keep the account linked; the backend may simply be offline.
    }
  }

  Future<void> _connectSteam(RealmTheme t) async {
    setState(() {
      _steamBusy = true;
      _steamError = null;
    });
    try {
      final profile = await SteamService.instance.connect();
      if (mounted) setState(() => _steamProfile = profile);
    } catch (error) {
      if (mounted)
        setState(
          () => _steamError = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _steamBusy = false);
    }
  }

  Future<void> _syncMissingSteamGenres() async {
    if (_genreSyncBusy) return;
    final games = await GameStore.instance.games();
    final missing = games
        .where(
          (g) =>
              g.platform.toLowerCase().contains('steam') &&
              g.steamAppId != null &&
              g.genre.trim().isEmpty,
        )
        .toList();
    if (missing.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Все доступные жанры уже заполнены.')),
        );
      return;
    }
    setState(() {
      _genreSyncBusy = true;
      _genreSyncDone = 0;
      _genreSyncTotal = missing.length;
    });
    var updated = 0;
    var unavailable = 0;
    var errors = 0;
    for (final game in missing) {
      var completed = false;
      for (var attempt = 0; attempt < 2 && !completed; attempt++) {
        try {
          final details = await SteamService.instance.gameDetails(
            game.steamAppId!,
          );
          final genre = details.genres
              .where((g) => g.trim().isNotEmpty)
              .join(', ');
          if (genre.isNotEmpty) {
            await GameStore.instance.updateSteamGenre(game.steamAppId!, genre);
            updated++;
          } else {
            unavailable++;
          }
          completed = true;
        } catch (_) {
          if (attempt == 0) {
            await Future<void>.delayed(const Duration(milliseconds: 900));
          } else {
            errors++;
          }
        }
      }
      if (!mounted) return;
      _genreSyncDone++;
      if (_genreSyncDone % 5 == 0 || _genreSyncDone == _genreSyncTotal) {
        setState(() {
          refresh++;
        });
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted) return;
    setState(() {
      _genreSyncBusy = false;
      refresh++;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(
          'Жанры добавлены: $updated. Без жанров в Steam: $unavailable. Ошибок после повтора: $errors.',
        ),
      ),
    );
  }

  Future<void> _importSteam(RealmTheme t) async {
    setState(() {
      _steamBusy = true;
      _steamError = null;
    });
    try {
      final imported = await SteamService.instance.games();
      final added = await GameStore.instance.importSteamGames(imported);
      if (mounted)
        setState(() {
          refresh++;
          _steamImported = added;
        });
    } catch (error) {
      if (mounted)
        setState(
          () => _steamError = error.toString().replaceFirst('Exception: ', ''),
        );
    } finally {
      if (mounted) setState(() => _steamBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          final compact = c.maxWidth < 760;
          return Row(
            children: [
              if (!compact) _sidebar(t),
              Expanded(
                child: Stack(
                  children: [
                    Positioned.fill(child: ColoredBox(color: t.bg)),
                    Positioned(
                      right: -40,
                      top: -35,
                      width: 300,
                      height: 300,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: t.dark ? .23 : .20,
                          child: SvgPicture.asset(
                            t.decor,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const SizedBox(),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: -55,
                      bottom: -65,
                      width: 250,
                      height: 250,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: t.dark ? .16 : .13,
                          child: Transform.rotate(
                            angle: 3.14,
                            child: SvgPicture.asset(
                              t.decorSecondary,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const SizedBox(),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        _topbar(t, compact),
                        Expanded(child: _body(t, compact)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _sidebar(RealmTheme t) => Container(
    width: 232,
    color: t.surface,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 28),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(
            children: [
              SvgPicture.asset(
                t.brandMark,
                width: 34,
                height: 34,
                fit: BoxFit.contain,
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LUNORA',
                    style: TextStyle(
                      color: t.text,
                      letterSpacing: 3,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'REALMS',
                    style: TextStyle(
                      color: t.accent,
                      letterSpacing: 4,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 10, 10),
          child: Text(
            'ТВОЁ ИГРОВОЕ ПРОСТРАНСТВО',
            style: TextStyle(color: t.muted, fontSize: 9, letterSpacing: 1.2),
          ),
        ),
        ...List.generate(
          nav.length,
          (i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            child: Material(
              color: Colors.transparent,
              child: ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
                selected: page == i,
                selectedTileColor: t.accent.withValues(alpha: .14),
                leading: ThemeIcon(
                  theme: t,
                  name: nav[i].icon,
                  size: 19,
                  opacity: page == i ? 1 : .68,
                ),
                title: Text(
                  nav[i].title,
                  style: TextStyle(
                    color: page == i ? t.text : t.muted,
                    fontSize: 13,
                  ),
                ),
                onTap: () => setState(() => page = i),
              ),
            ),
          ),
        ),
        const Spacer(),
        Divider(color: t.accent.withValues(alpha: .18)),
        Padding(
          padding: const EdgeInsets.all(17),
          child: Row(
            children: [
              ThemeIcon(theme: t, name: 'warning', size: 17, opacity: .75),
              const SizedBox(width: 8),
              Text(
                'Локальный режим',
                style: TextStyle(color: t.muted, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    ),
  );
  Widget _topbar(RealmTheme t, bool compact) => Container(
    height: 72,
    padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 28),
    decoration: BoxDecoration(
      color: t.surface.withValues(alpha: .82),
      border: Border(
        bottom: BorderSide(color: t.accent.withValues(alpha: .16)),
      ),
    ),
    child: Row(
      children: [
        if (compact)
          IconButton(
            onPressed: () => showModalBottomSheet(
              context: context,
              backgroundColor: t.surface,
              builder: (_) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(
                    nav.length,
                    (i) => ListTile(
                      leading: ThemeIcon(theme: t, name: nav[i].icon, size: 20),
                      title: Text(nav[i].title),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() => page = i);
                      },
                    ),
                  ),
                ),
              ),
            ),
            icon: ThemeIcon(theme: t, name: 'menu', size: 22),
          ),
        const Spacer(),
        Text(t.name, style: TextStyle(color: t.muted, fontSize: 12)),
        const SizedBox(width: 12),
        PopupMenuButton<RealmTheme>(
          onSelected: widget.onTheme,
          itemBuilder: (_) => RealmTheme.all
              .map(
                (x) => PopupMenuItem(
                  value: x,
                  child: Row(
                    children: [
                      CircleAvatar(radius: 6, backgroundColor: x.accent),
                      const SizedBox(width: 10),
                      Text(x.name),
                      if (x.id == t.id) const Spacer(),
                      if (x.id == t.id)
                        ThemeIcon(theme: x, name: 'check', size: 16),
                    ],
                  ),
                ),
              )
              .toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              border: Border.all(color: t.accent.withValues(alpha: .35)),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                ThemeIcon(theme: t, name: 'view', size: 16),
                const SizedBox(width: 7),
                Text('Темы', style: TextStyle(color: t.text, fontSize: 12)),
                ThemeIcon(theme: t, name: 'expand', size: 16),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          onPressed: () => setState(() => page = 7),
          icon: ThemeIcon(theme: t, name: 'filter', size: 20),
        ),
      ],
    ),
  );
  Widget _body(RealmTheme t, bool compact) {
    if (page == 0 || page == 1)
      return _libraryHome(t, compact, showAll: page == 1);
    if (page == 2) return _buildLibrary(t, compact);
    if (page == 3) return _charactersPage(t, compact);
    if (page == 4) return _diaryPage(t, compact);
    if (page == 5) return _achievementsPage(t, compact);
    if (page == 6) return _statisticsPage(t, compact);
    if (page == 7) return _settings(t);
    final title = nav[page].title;
    final subtitle = switch (page) {
      2 => 'Сборки персонажей и планы прокачки.',
      3 => 'Герои и их игровые истории.',
      4 => 'Заметки и хроники прохождения.',
      5 => 'Трофеи из твоих игр.',
      _ => 'Игровое время и статистика.',
    };
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ThemeIcon(theme: t, name: 'wishes', size: 40),
          const SizedBox(height: 14),
          Text(title, style: TextStyle(color: t.text, fontSize: 27)),
          const SizedBox(height: 8),
          Text(subtitle, style: TextStyle(color: t.muted)),
        ],
      ),
    );
  }

  Widget _statisticsPage(
    RealmTheme t,
    bool compact,
  ) => FutureBuilder<List<Game>>(
    future: GameStore.instance.games(),
    builder: (context, gameSnapshot) {
      if (gameSnapshot.connectionState == ConnectionState.waiting)
        return const Center(child: CircularProgressIndicator());
      final games = gameSnapshot.data ?? [];
      return FutureBuilder<List<PlaySession>>(
        future: GameStore.instance.playSessions(),
        builder: (context, sessionSnapshot) {
          if (sessionSnapshot.connectionState == ConnectionState.waiting)
            return const Center(child: CircularProgressIndicator());
          final sessions = sessionSnapshot.data ?? [];
          final steamMinutes = games.fold<int>(
            0,
            (sum, game) => sum + (game.playtimeMinutes ?? 0),
          );
          final loggedMinutes = sessions.fold<int>(
            0,
            (sum, session) => sum + session.durationMinutes,
          );
          final cutoff = _statsPeriodDays == 0
              ? null
              : DateTime.now().subtract(Duration(days: _statsPeriodDays));
          final periodSessions = sessions
              .where(
                (session) =>
                    cutoff == null || !session.playedAt.isBefore(cutoff),
              )
              .toList();
          final periodMinutes = periodSessions.fold<int>(
            0,
            (sum, session) => sum + session.durationMinutes,
          );
          final sessionTotals = <int, int>{};
          for (final session in periodSessions) {
            sessionTotals[session.gameId] =
                (sessionTotals[session.gameId] ?? 0) + session.durationMinutes;
          }
          final sessionLeaders = sessionTotals.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          final activeDays = periodSessions
              .map(
                (s) =>
                    DateTime(s.playedAt.year, s.playedAt.month, s.playedAt.day),
              )
              .toSet()
              .length;
          final averageSession = periodSessions.isEmpty
              ? 0
              : periodMinutes ~/ periodSessions.length;
          final completed = games
              .where(
                (g) =>
                    g.status.toLowerCase().contains('заверш') ||
                    g.status.toLowerCase().contains('complete'),
              )
              .length;
          final statusCounts = <String, int>{};
          final genreCounts = <String, int>{};
          for (final game in games) {
            statusCounts[game.status.isEmpty ? 'Без статуса' : game.status] =
                (statusCounts[game.status.isEmpty
                        ? 'Без статуса'
                        : game.status] ??
                    0) +
                1;
            final genre = game.genre.trim().isEmpty
                ? 'Без жанра'
                : game.genre.trim();
            genreCounts[genre] = (genreCounts[genre] ?? 0) + 1;
          }
          final sortedGenres = genreCounts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          final topGames = [...games]
            ..sort(
              (a, b) =>
                  (b.playtimeMinutes ?? 0).compareTo(a.playtimeMinutes ?? 0),
            );
          final now = DateTime.now();
          final week = List<int>.generate(7, (i) {
            final day = DateTime(
              now.year,
              now.month,
              now.day,
            ).subtract(Duration(days: 6 - i));
            return sessions
                .where(
                  (s) =>
                      s.playedAt.year == day.year &&
                      s.playedAt.month == day.month &&
                      s.playedAt.day == day.day,
                )
                .fold<int>(0, (sum, s) => sum + s.durationMinutes);
          });
          final maxDay = week.fold<int>(0, (a, b) => a > b ? a : b);
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ТВОЯ ИГРОВАЯ ЛЕТОПИСЬ',
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 10,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Статистика',
                      style: TextStyle(
                        color: t.text,
                        fontSize: compact ? 25 : 31,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed:
                          games.any(
                            (g) =>
                                g.platform.toLowerCase().contains('steam') &&
                                g.steamAppId != null &&
                                g.genre.trim().isEmpty,
                          )
                          ? _syncMissingSteamGenres
                          : null,
                      icon: const Icon(Icons.category_outlined, size: 17),
                      label: const Text('Заполнить жанры Steam'),
                    ),
                    FilledButton.icon(
                      onPressed: games.isEmpty
                          ? null
                          : () => _addPlaySession(t, games),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Записать сессию'),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  'Обзор библиотеки и твоего игрового времени',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '?????? ??????:',
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                    for (final option in <(int, String)>[
                      (7, '7 ????'),
                      (30, '30 ????'),
                      (90, '90 ????'),
                      (0, '??? ?????'),
                    ])
                      ChoiceChip(
                        label: Text(option.$2),
                        selected: _statsPeriodDays == option.$1,
                        onSelected: (_) =>
                            setState(() => _statsPeriodDays = option.$1),
                        selectedColor: t.accent.withValues(alpha: .2),
                        labelStyle: TextStyle(
                          color: _statsPeriodDays == option.$1
                              ? t.text
                              : t.muted,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _stat(
                      t,
                      '????? ?? ??????',
                      '${periodMinutes ~/ 60} ? ${periodMinutes % 60} ???',
                      'calendar',
                    ),
                    _stat(t, '???????? ????', '$activeDays', 'diary'),
                    _stat(t, '??????? ??????', '$averageSession ???', 'study'),
                  ],
                ),
                const SizedBox(height: 22),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _stat(t, 'ИГР В БИБЛИОТЕКЕ', '${games.length}', 'games'),
                    _stat(t, 'ЗАВЕРШЕНО', '$completed', 'success'),
                    _stat(
                      t,
                      'ВРЕМЯ В STEAM',
                      '${steamMinutes ~/ 60} ч',
                      'calendar',
                    ),
                    _stat(t, 'ЗАПИСАНО СЕССИЙ', '${sessions.length}', 'diary'),
                  ],
                ),
                const SizedBox(height: 24),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Активность за 7 дней',
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${loggedMinutes ~/ 60} ч ${loggedMinutes % 60} мин записано вручную за всё время',
                          style: TextStyle(color: t.muted, fontSize: 11),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          height: 128,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: List.generate(7, (i) {
                              final day = DateTime(
                                now.year,
                                now.month,
                                now.day,
                              ).subtract(Duration(days: 6 - i));
                              final value = week[i];
                              final height = maxDay == 0
                                  ? 4.0
                                  : (value / maxDay * 88).clamp(4.0, 88.0);
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        value == 0 ? '' : '${value}м',
                                        style: TextStyle(
                                          color: t.muted,
                                          fontSize: 9,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Container(
                                        height: height,
                                        decoration: BoxDecoration(
                                          color: t.accent.withValues(
                                            alpha: value == 0 ? .18 : .85,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            7,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 7),
                                      Text(
                                        [
                                          'Пн',
                                          'Вт',
                                          'Ср',
                                          'Чт',
                                          'Пт',
                                          'Сб',
                                          'Вс',
                                        ][day.weekday - 1],
                                        style: TextStyle(
                                          color: t.muted,
                                          fontSize: 10,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Игры по времени в Steam',
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (topGames
                            .where((g) => (g.playtimeMinutes ?? 0) > 0)
                            .isEmpty)
                          Text(
                            'Пока нет данных о времени. Подключи Steam и импортируй библиотеку.',
                            style: TextStyle(color: t.muted, fontSize: 12),
                          )
                        else
                          ...topGames
                              .where((g) => (g.playtimeMinutes ?? 0) > 0)
                              .take(6)
                              .map((g) {
                                final maxMinutes =
                                    topGames.first.playtimeMinutes ?? 1;
                                final minutes = g.playtimeMinutes ?? 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              g.title,
                                              style: TextStyle(
                                                color: t.text,
                                                fontSize: 12,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            '${minutes ~/ 60} ч ${minutes % 60} мин',
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(5),
                                        child: LinearProgressIndicator(
                                          value: maxMinutes <= 0
                                              ? 0
                                              : minutes / maxMinutes,
                                          minHeight: 7,
                                          backgroundColor: t.panel,
                                          color: t.accent,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '????? ???????? ?? ????????? ??????',
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (sessionLeaders.isEmpty)
                          Text(
                            '?? ???? ?????? ??????? ?????? ???? ???. ?????? ?????? ??????, ????? ????? ????????? ??????????.',
                            style: TextStyle(color: t.muted, fontSize: 12),
                          )
                        else
                          ...sessionLeaders.take(6).map((entry) {
                            final game = games
                                .where((g) => g.id == entry.key)
                                .firstOrNull;
                            final maxMinutes = sessionLeaders.first.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          game?.title ?? '???? ???????',
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        '${entry.value ~/ 60} ? ${entry.value % 60} ???',
                                        style: TextStyle(
                                          color: t.muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(5),
                                    child: LinearProgressIndicator(
                                      value: maxMinutes <= 0
                                          ? 0
                                          : entry.value / maxMinutes,
                                      minHeight: 7,
                                      backgroundColor: t.panel,
                                      color: t.accent,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _card(
                        t,
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Статусы',
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (statusCounts.isEmpty)
                                Text(
                                  'Нет игр',
                                  style: TextStyle(color: t.muted),
                                )
                              else
                                ...statusCounts.entries.map(
                                  (e) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            e.key,
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${e.value}',
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _card(
                        t,
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Жанры',
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: _genreSyncBusy
                                        ? null
                                        : _syncMissingSteamGenres,
                                    icon: _genreSyncBusy
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.sync, size: 15),
                                    label: Text(
                                      _genreSyncBusy
                                          ? '$_genreSyncDone/$_genreSyncTotal'
                                          : 'Загрузить',
                                    ),
                                  ),
                                ],
                              ),
                              if (_genreSyncBusy)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: LinearProgressIndicator(
                                    value: _genreSyncTotal == 0
                                        ? null
                                        : _genreSyncDone / _genreSyncTotal,
                                  ),
                                ),
                              if (genreCounts.isEmpty)
                                Text(
                                  'Нет игр',
                                  style: TextStyle(color: t.muted),
                                )
                              else
                                ...sortedGenres.map(
                                  (e) => Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            e.key,
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 11,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        Text(
                                          '${e.value}',
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Последние игровые сессии',
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (sessions.isEmpty)
                          Text(
                            'Пока нет записей. Добавляй сессии вручную, чтобы отслеживать активность по дням.',
                            style: TextStyle(color: t.muted, fontSize: 12),
                          )
                        else
                          ...sessions.take(8).map((s) {
                            final game = games
                                .where((g) => g.id == s.gameId)
                                .firstOrNull;
                            return ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                game?.title ?? 'Удалённая игра',
                                style: TextStyle(color: t.text, fontSize: 12),
                              ),
                              subtitle: Text(
                                '${s.playedAt.day.toString().padLeft(2, '0')}.${s.playedAt.month.toString().padLeft(2, '0')}.${s.playedAt.year}${s.note.isEmpty ? '' : ' · ${s.note}'}',
                                style: TextStyle(color: t.muted, fontSize: 10),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${s.durationMinutes} мин',
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 11,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Удалить запись',
                                    onPressed: () async {
                                      await GameStore.instance
                                          .deletePlaySession(s.id!);
                                      if (mounted)
                                        setState(() {
                                          refresh++;
                                        });
                                    },
                                    icon: Icon(
                                      Icons.delete_outline,
                                      color: t.muted,
                                      size: 18,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );

  Future<void> _addPlaySession(RealmTheme t, List<Game> games) async {
    if (games.isEmpty) return;
    int? gameId = games.first.id;
    DateTime playedAt = DateTime.now();
    final duration = TextEditingController(text: '60');
    final note = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text('Новая игровая сессия', style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: gameId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Игра'),
                  items: games
                      .map(
                        (g) => DropdownMenuItem(
                          value: g.id,
                          child: Text(g.title, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => update(() => gameId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: duration,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Длительность, минут',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  decoration: const InputDecoration(
                    labelText: 'Заметка (необязательно)',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: dialogContext,
                        initialDate: playedAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (d != null)
                        update(
                          () => playedAt = DateTime(
                            d.year,
                            d.month,
                            d.day,
                            playedAt.hour,
                            playedAt.minute,
                          ),
                        );
                    },
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: Text(
                      '${playedAt.day.toString().padLeft(2, '0')}.${playedAt.month.toString().padLeft(2, '0')}.${playedAt.year}',
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                final mins = int.tryParse(duration.text.trim());
                if (gameId != null && mins != null && mins > 0)
                  Navigator.pop(dialogContext, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true && gameId != null) {
      final mins = int.parse(duration.text.trim());
      await GameStore.instance.addPlaySession(
        PlaySession(
          gameId: gameId!,
          durationMinutes: mins,
          playedAt: playedAt,
          note: note.text.trim(),
        ),
      );
      if (mounted)
        setState(() {
          refresh++;
        });
    }
    duration.dispose();
    note.dispose();
  }

  Widget _gamePicker({
    required RealmTheme theme,
    required List<Game> games,
    required int? selectedId,
    required ValueChanged<int?> onChanged,
    String label = 'Игра',
    bool allowNone = false,
    String noneLabel = 'Не привязывать',
  }) {
    final selected = games.where((g) => g.id == selectedId).firstOrNull;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final search = TextEditingController();
        final result = await showDialog<int>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (dialogContext, update) {
              final query = search.text.trim().toLowerCase();
              final filtered = games
                  .where((g) => g.title.toLowerCase().contains(query))
                  .toList();
              return AlertDialog(
                backgroundColor: theme.surface,
                title: Text(
                  'Выбрать игру',
                  style: TextStyle(color: theme.text),
                ),
                content: SizedBox(
                  width: 460,
                  height: 420,
                  child: Column(
                    children: [
                      TextField(
                        controller: search,
                        autofocus: true,
                        onChanged: (_) => update(() {}),
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Поиск по названию',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView(
                          children: [
                            if (allowNone)
                              ListTile(
                                leading: Icon(
                                  Icons.link_off,
                                  color: theme.muted,
                                ),
                                title: Text(
                                  noneLabel,
                                  style: TextStyle(color: theme.text),
                                ),
                                onTap: () => Navigator.pop(dialogContext, -1),
                              ),
                            ...filtered.map(
                              (g) => ListTile(
                                selected: g.id == selectedId,
                                selectedTileColor: theme.panel,
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(7),
                                  child:
                                      g.iconUrl != null && g.iconUrl!.isNotEmpty
                                      ? Image.network(
                                          g.iconUrl!,
                                          width: 42,
                                          height: 42,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) =>
                                              _gamePickerFallback(theme),
                                        )
                                      : _gamePickerFallback(theme),
                                ),
                                title: Text(
                                  g.title,
                                  style: TextStyle(color: theme.text),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${g.platform} · ${g.status}',
                                  style: TextStyle(
                                    color: theme.muted,
                                    fontSize: 11,
                                  ),
                                ),
                                trailing: g.id == selectedId
                                    ? Icon(
                                        Icons.check_circle,
                                        color: theme.accent,
                                      )
                                    : null,
                                onTap: () => Navigator.pop(dialogContext, g.id),
                              ),
                            ),
                            if (filtered.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(20),
                                child: Text(
                                  'Ничего не найдено',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: theme.muted),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Отмена'),
                  ),
                ],
              );
            },
          ),
        );
        search.dispose();
        if (result != null) onChanged(result < 0 ? null : result);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: Icon(Icons.expand_more, color: theme.accent),
        ),
        child: Row(
          children: [
            if (selected?.iconUrl != null && selected!.iconUrl!.isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  selected.iconUrl!,
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) =>
                      _gamePickerFallback(theme, size: 34),
                ),
              )
            else
              _gamePickerFallback(theme, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                selected?.title ?? (allowNone ? noneLabel : 'Выбрать игру'),
                style: TextStyle(
                  color: selected == null ? theme.muted : theme.text,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gamePickerFallback(RealmTheme theme, {double size = 42}) => Container(
    width: size,
    height: size,
    color: theme.panel,
    child: Icon(
      Icons.sports_esports_outlined,
      color: theme.accent,
      size: size * .55,
    ),
  );

  Widget _achievementsPage(
    RealmTheme t,
    bool compact,
  ) => FutureBuilder<List<Game>>(
    future: GameStore.instance.games(),
    builder: (context, gs) {
      final games = gs.data ?? [];
      if (gs.connectionState == ConnectionState.waiting)
        return const Center(child: CircularProgressIndicator());
      if (games.isEmpty)
        return Center(
          child: Text(
            'Сначала добавь игры в библиотеку.',
            style: TextStyle(color: t.muted),
          ),
        );
      final selectedId = games.any((g) => g.id == _achievementGameId)
          ? _achievementGameId!
          : games.first.id!;
      final game = games.firstWhere((g) => g.id == selectedId);
      return FutureBuilder<List<RealmAchievement>>(
        key: ValueKey('ach-\$refresh-\$selectedId'),
        future: GameStore.instance.achievements(gameId: selectedId),
        builder: (context, snap) {
          final items = snap.data ?? [];
          final unlocked = items.where((a) => a.achieved).length;
          final steam = items.where((a) => a.source == 'steam').toList();
          final custom = items.where((a) => a.source == 'custom').toList();
          final progress = items.isEmpty ? 0.0 : unlocked / items.length;
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 18 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'КОЛЛЕКЦИЯ ТРОФЕЕВ',
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 10,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  'Достижения',
                  style: TextStyle(color: t.text, fontSize: 29),
                ),
                Text(
                  'Собирай игровые награды и отмечай собственные цели.',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 20),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ВЫБРАННАЯ ИГРА',
                          style: TextStyle(
                            color: t.accent,
                            fontSize: 10,
                            letterSpacing: 1.5,
                          ),
                        ),
                        _gamePicker(
                          theme: t,
                          games: games,
                          selectedId: selectedId,
                          onChanged: (v) =>
                              setState(() => _achievementGameId = v),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${unlocked} из ${items.length} получено',
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 7),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                      value: progress,
                                      minHeight: 8,
                                      backgroundColor: t.panel,
                                      color: t.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              '${(progress * 100).round()}%',
                              style: TextStyle(
                                color: t.accent,
                                fontSize: 19,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (game.steamAppId != null)
                              FilledButton.icon(
                                onPressed:
                                    _achievementSyncing || _steamProfile == null
                                    ? null
                                    : () => _syncAchievements(game),
                                icon: _achievementSyncing
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.sync, size: 17),
                                label: Text(
                                  _achievementSyncing
                                      ? 'Синхронизация…'
                                      : 'Синхронизировать Steam',
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _editCustomAchievement(t, game, null),
                              icon: const Icon(Icons.add, size: 17),
                              label: const Text('Своё достижение'),
                            ),
                          ],
                        ),
                        if (game.steamAppId != null && _steamProfile == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'Подключи Steam в настройках, чтобы импортировать достижения.',
                              style: TextStyle(color: t.muted, fontSize: 11),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                if (snap.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator()),
                if (items.isEmpty &&
                    snap.connectionState == ConnectionState.done)
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.all(25),
                      child: Center(
                        child: Column(
                          children: [
                            ThemeIcon(theme: t, name: 'success', size: 38),
                            const SizedBox(height: 10),
                            Text(
                              'Пока нет достижений',
                              style: TextStyle(color: t.text, fontSize: 16),
                            ),
                            Text(
                              game.steamAppId == null
                                  ? 'Добавь собственные достижения для этой игры.'
                                  : 'Синхронизируй Steam или добавь собственные цели.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: t.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (steam.isNotEmpty) ...[
                  Text(
                    'STEAM',
                    style: TextStyle(
                      color: t.accent,
                      fontSize: 10,
                      letterSpacing: 1.7,
                    ),
                  ),
                  const SizedBox(height: 9),
                  ...steam.map((a) => _achievementTile(t, a)),
                ],
                if (custom.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'СОБСТВЕННЫЕ ДОСТИЖЕНИЯ',
                    style: TextStyle(
                      color: t.accent,
                      fontSize: 10,
                      letterSpacing: 1.7,
                    ),
                  ),
                  const SizedBox(height: 9),
                  ...custom.map((a) => _achievementTile(t, a)),
                ],
              ],
            ),
          );
        },
      );
    },
  );

  Widget _achievementTile(RealmTheme t, RealmAchievement item) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: _card(
      t,
      Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: item.iconUrl.isNotEmpty
                  ? Image.network(
                      item.iconUrl,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _achievementFallback(t, item.achieved),
                    )
                  : _achievementFallback(t, item.achieved),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    style: TextStyle(
                      color: t.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (item.description.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      item.description,
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      Text(
                        item.achieved ? 'Получено' : 'Не получено',
                        style: TextStyle(
                          color: item.achieved ? t.accent : t.muted,
                          fontSize: 10,
                        ),
                      ),
                      if (item.source == 'steam' && item.rarity != null)
                        Text(
                          'Редкость ${item.rarity!.toStringAsFixed(1)}%',
                          style: TextStyle(color: t.muted, fontSize: 10),
                        ),
                      if (item.achieved && item.unlockTime > 0)
                        Text(
                          _achievementDate(item.unlockTime),
                          style: TextStyle(color: t.muted, fontSize: 10),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (item.source == 'custom')
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert, color: t.muted, size: 19),
                onSelected: (action) async {
                  if (action == 'edit')
                    await _editCustomAchievement(t, null, item);
                  if (action == 'delete') {
                    await GameStore.instance.deleteAchievement(item.id!);
                    if (mounted) setState(() => refresh++);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Изменить')),
                  PopupMenuItem(value: 'delete', child: Text('Удалить')),
                ],
              ),
          ],
        ),
      ),
    ),
  );

  Widget _achievementFallback(RealmTheme t, bool achieved) => Container(
    width: 48,
    height: 48,
    color: t.panel,
    child: Icon(
      achieved ? Icons.emoji_events : Icons.lock_outline,
      color: achieved ? t.accent : t.muted,
      size: 25,
    ),
  );

  String _achievementDate(int timestamp) {
    final date = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000)
        .toLocal();
    return 'Получено ${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Future<bool> _syncAchievements(Game game) async {
    if (game.steamAppId == null || _steamProfile == null || _achievementSyncing)
      return false;
    setState(() => _achievementSyncing = true);
    var success = false;
    try {
      final result = await SteamService.instance.achievements(game.steamAppId!);
      await GameStore.instance.syncSteamAchievements(
        game.id!,
        result.achievements,
      );
      success = true;
      if (mounted) {
        setState(() => refresh++);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Синхронизировано достижений: ${result.achievements.length}',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
    } finally {
      if (mounted) setState(() => _achievementSyncing = false);
    }
    return success;
  }

  Future<void> _editCustomAchievement(
    RealmTheme t,
    Game? game,
    RealmAchievement? existing,
  ) async {
    final games = await GameStore.instance.games();
    if (games.isEmpty) return;
    final title = TextEditingController(text: existing?.title ?? '');
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    int gameId = existing?.gameId ?? game?.id ?? games.first.id!;
    bool achieved = existing?.achieved ?? false;
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            existing == null ? 'Новое достижение' : 'Изменить достижение',
            style: TextStyle(color: t.text),
          ),
          content: SizedBox(
            width: 480,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: const InputDecoration(labelText: 'Название'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Укажи название'
                          : null,
                    ),
                    TextFormField(
                      controller: description,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Описание'),
                    ),
                    if (game == null)
                      DropdownButtonFormField<int>(
                        value: gameId,
                        items: games
                            .map(
                              (g) => DropdownMenuItem(
                                value: g.id,
                                child: Text(g.title),
                              ),
                            )
                            .toList(),
                        onChanged: (v) => update(() => gameId = v!),
                        decoration: const InputDecoration(labelText: 'Игра'),
                      ),
                    CheckboxListTile(
                      value: achieved,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Уже получено'),
                      onChanged: (v) => update(() => achieved = v ?? false),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await GameStore.instance.saveCustomAchievement(
        RealmAchievement(
          id: existing?.id,
          gameId: gameId,
          source: 'custom',
          title: title.text.trim(),
          description: description.text.trim(),
          achieved: achieved,
          unlockTime: achieved
              ? (existing?.unlockTime ??
                    DateTime.now().millisecondsSinceEpoch ~/ 1000)
              : 0,
        ),
      );
      if (mounted) setState(() => refresh++);
    }
    title.dispose();
    description.dispose();
  }

  Widget _diaryPage(
    RealmTheme t,
    bool compact,
  ) => FutureBuilder<List<DiaryEntry>>(
    key: ValueKey(refresh),
    future: GameStore.instance.diaryEntries(),
    builder: (context, snapshot) {
      final entries = snapshot.data ?? [];
      return SingleChildScrollView(
        padding: EdgeInsets.all(compact ? 18 : 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ХРОНИКИ ПРИКЛЮЧЕНИЙ',
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        'Дневник прохождения',
                        style: TextStyle(color: t.text, fontSize: 29),
                      ),
                      Text(
                        'События, заметки и воспоминания из игр.',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _editDiaryEntry(t, null),
                  icon: const Icon(Icons.add),
                  label: const Text('Новая запись'),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (entries.isEmpty)
              _card(
                t,
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Column(
                      children: [
                        ThemeIcon(theme: t, name: 'diary', size: 42),
                        const SizedBox(height: 12),
                        Text(
                          'История пока не началась',
                          style: TextStyle(color: t.text, fontSize: 17),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Добавляй игровые события, заметки и скриншоты.',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              ...entries.map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _showDiaryEntry(t, entry),
                    child: _card(
                      t,
                      Padding(
                        padding: const EdgeInsets.all(17),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    entry.title,
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Text(
                                  _diaryDate(entry.createdAt),
                                  style: TextStyle(
                                    color: t.muted,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            FutureBuilder<Game?>(
                              future: GameStore.instance.game(entry.gameId),
                              builder: (context, s) => Text(
                                s.data?.title ?? 'Загрузка игры…',
                                style: TextStyle(color: t.accent, fontSize: 11),
                              ),
                            ),
                            if (entry.content.isNotEmpty) ...[
                              const SizedBox(height: 9),
                              Text(
                                entry.content,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.muted, fontSize: 12),
                              ),
                            ],
                            Builder(
                              builder: (_) {
                                try {
                                  final images =
                                      (jsonDecode(entry.attachments) as List)
                                          .where((a) => a['kind'] == 'image')
                                          .toList();
                                  if (images.isEmpty) return const SizedBox();
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: images.take(4).map((a) {
                                        final path = a['path'] as String? ?? '';
                                        return ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: File(path).existsSync()
                                              ? Image.file(
                                                  File(path),
                                                  width: 76,
                                                  height: 58,
                                                  fit: BoxFit.cover,
                                                )
                                              : Container(
                                                  width: 76,
                                                  height: 58,
                                                  color: t.panel,
                                                  child: const Icon(
                                                    Icons
                                                        .image_not_supported_outlined,
                                                  ),
                                                ),
                                        );
                                      }).toList(),
                                    ),
                                  );
                                } catch (_) {
                                  return const SizedBox();
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Открыть запись  ›',
                              style: TextStyle(color: t.accent, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );

  String _diaryDate(DateTime date) =>
      date.day.toString().padLeft(2, '0') +
      '.' +
      date.month.toString().padLeft(2, '0') +
      '.' +
      date.year.toString();

  Future<void> _editDiaryEntry(RealmTheme t, DiaryEntry? entry) async {
    final games = await GameStore.instance.games();
    final characters = await GameStore.instance.characters();
    if (games.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Сначала добавь игру в библиотеку.')),
        );
      return;
    }
    final title = TextEditingController(text: entry?.title ?? '');
    final content = TextEditingController(text: entry?.content ?? '');
    final link = TextEditingController();
    int gameId = entry?.gameId ?? games.first.id!;
    int? characterId = entry?.characterId;
    DateTime createdAt = entry?.createdAt ?? DateTime.now();
    List<Map<String, dynamic>> attachments = [];
    try {
      attachments = (jsonDecode(entry?.attachments ?? '[]') as List)
          .map((v) => Map<String, dynamic>.from(v))
          .toList();
    } catch (_) {}
    final form = GlobalKey<FormState>();

    Future<void> addFiles(
      StateSetter update, {
      required bool imagesOnly,
    }) async {
      final picked = await FilePicker.pickFiles(
        type: imagesOnly ? FileType.image : FileType.any,
      );
      if (picked.isEmpty) return;
      final dir = await getApplicationSupportDirectory();
      final folder = Directory(p.join(dir.path, 'diary_attachments'));
      await folder.create(recursive: true);
      for (final file in picked) {
        if (file.path == null) continue;
        final source = File(file.path!);
        final ext = p.extension(source.path);
        final destination = p.join(
          folder.path,
          'entry_' +
              DateTime.now().microsecondsSinceEpoch.toString() +
              '_' +
              attachments.length.toString() +
              ext,
        );
        await source.copy(destination);
        update(
          () => attachments.add({
            'kind': imagesOnly ? 'image' : 'file',
            'name': file.name,
            'path': destination,
          }),
        );
      }
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            entry == null ? 'Новая запись' : 'Редактировать запись',
            style: TextStyle(color: t.text),
          ),
          content: SizedBox(
            width: 570,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: title,
                      decoration: const InputDecoration(labelText: 'Заголовок'),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Укажи заголовок'
                          : null,
                    ),
                    _gamePicker(
                      theme: t,
                      games: games,
                      selectedId: gameId,
                      label: 'Игра',
                      onChanged: (v) => update(() {
                        if (v != null) {
                          gameId = v;
                          if (characterId != null &&
                              !characters.any(
                                (c) =>
                                    c.id == characterId && c.gameId == gameId,
                              ))
                            characterId = null;
                        }
                      }),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () async {
                        final search = TextEditingController();
                        final available = characters
                            .where((c) => c.gameId == gameId)
                            .toList();
                        final result = await showDialog<int>(
                          context: ctx,
                          builder: (pickerContext) => StatefulBuilder(
                            builder: (pickerContext, refreshPicker) {
                              final query = search.text.trim().toLowerCase();
                              final filtered = available
                                  .where(
                                    (c) =>
                                        c.name.toLowerCase().contains(query) ||
                                        c.role.toLowerCase().contains(query),
                                  )
                                  .toList();
                              return AlertDialog(
                                backgroundColor: t.surface,
                                title: Text(
                                  'Выбрать персонажа',
                                  style: TextStyle(color: t.text),
                                ),
                                content: SizedBox(
                                  width: 440,
                                  height: 400,
                                  child: Column(
                                    children: [
                                      TextField(
                                        controller: search,
                                        autofocus: true,
                                        onChanged: (_) => refreshPicker(() {}),
                                        decoration: const InputDecoration(
                                          prefixIcon: Icon(Icons.search),
                                          hintText: 'Поиск по имени или роли',
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Expanded(
                                        child: ListView(
                                          children: [
                                            ListTile(
                                              leading: Icon(
                                                Icons.person_outline,
                                                color: t.muted,
                                              ),
                                              title: Text(
                                                'Без персонажа',
                                                style: TextStyle(color: t.text),
                                              ),
                                              onTap: () => Navigator.pop(
                                                pickerContext,
                                                -1,
                                              ),
                                            ),
                                            ...filtered.map(
                                              (c) => ListTile(
                                                selected: c.id == characterId,
                                                selectedTileColor: t.panel,
                                                leading: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(7),
                                                  child:
                                                      c.imagePath.isNotEmpty &&
                                                          File(c.imagePath)
                                                              .existsSync()
                                                      ? Image.file(
                                                          File(c.imagePath),
                                                          width: 42,
                                                          height: 42,
                                                          fit: BoxFit.cover,
                                                        )
                                                      : Container(
                                                          width: 42,
                                                          height: 42,
                                                          color: t.panel,
                                                          child: Icon(
                                                            Icons
                                                                .person_outline,
                                                            color: t.accent,
                                                          ),
                                                        ),
                                                ),
                                                title: Text(
                                                  c.name,
                                                  style: TextStyle(
                                                    color: t.text,
                                                  ),
                                                ),
                                                subtitle: Text(
                                                  c.role.isEmpty
                                                      ? 'Без роли'
                                                      : c.role,
                                                  style: TextStyle(
                                                    color: t.muted,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                                trailing: c.id == characterId
                                                    ? Icon(
                                                        Icons.check_circle,
                                                        color: t.accent,
                                                      )
                                                    : null,
                                                onTap: () => Navigator.pop(
                                                  pickerContext,
                                                  c.id,
                                                ),
                                              ),
                                            ),
                                            if (filtered.isEmpty)
                                              Padding(
                                                padding: const EdgeInsets.all(
                                                  20,
                                                ),
                                                child: Text(
                                                  'Персонажи не найдены',
                                                  style: TextStyle(
                                                    color: t.muted,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(pickerContext),
                                    child: const Text('Отмена'),
                                  ),
                                ],
                              );
                            },
                          ),
                        );
                        search.dispose();
                        if (result != null)
                          update(
                            () => characterId = result < 0 ? null : result,
                          );
                      },
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: 'Персонаж (необязательно)',
                          suffixIcon: Icon(Icons.expand_more, color: t.accent),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.person_outline, color: t.accent),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                characters
                                        .where((c) => c.id == characterId)
                                        .firstOrNull
                                        ?.name ??
                                    'Без персонажа',
                                style: TextStyle(
                                  color: characterId == null ? t.muted : t.text,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    TextFormField(
                      controller: content,
                      maxLines: 6,
                      decoration: const InputDecoration(
                        labelText: 'Что произошло?',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'ВЛОЖЕНИЯ',
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => addFiles(update, imagesOnly: true),
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Скриншоты'),
                        ),
                        TextButton.icon(
                          onPressed: () => addFiles(update, imagesOnly: false),
                          icon: const Icon(Icons.attach_file),
                          label: const Text('Файлы'),
                        ),
                      ],
                    ),
                    ...attachments.asMap().entries.map(
                      (e) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          e.value['kind'] == 'image'
                              ? Icons.image
                              : Icons.insert_drive_file,
                          color: t.accent,
                        ),
                        title: Text(
                          e.value['name'] ?? 'Вложение',
                          style: TextStyle(color: t.text, fontSize: 12),
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.close, size: 17),
                          onPressed: () =>
                              update(() => attachments.removeAt(e.key)),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: link,
                            decoration: const InputDecoration(
                              labelText: 'Ссылка',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Добавить ссылку',
                          icon: const Icon(Icons.add_link),
                          onPressed: () {
                            final value = link.text.trim();
                            final uri = Uri.tryParse(value);
                            if (uri != null &&
                                (uri.scheme == 'https' ||
                                    uri.scheme == 'http') &&
                                uri.host.isNotEmpty) {
                              update(() {
                                attachments.add({
                                  'kind': 'link',
                                  'name': value,
                                  'url': value,
                                });
                                link.clear();
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    ...attachments
                        .where((a) => a['kind'] == 'link')
                        .map(
                          (a) => ListTile(
                            dense: true,
                            leading: Icon(Icons.link, color: t.accent),
                            title: Text(
                              a['name'],
                              style: TextStyle(color: t.text, fontSize: 11),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 17),
                              onPressed: () =>
                                  update(() => attachments.remove(a)),
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      await GameStore.instance.saveDiaryEntry(
        DiaryEntry(
          id: entry?.id,
          gameId: gameId,
          characterId: characterId,
          title: title.text.trim(),
          content: content.text.trim(),
          attachments: jsonEncode(attachments),
          createdAt: createdAt,
        ),
      );
      if (mounted) setState(() => refresh++);
    }
    title.dispose();
    content.dispose();
    link.dispose();
  }

  Future<void> _showDiaryEntry(RealmTheme t, DiaryEntry entry) async {
    List<dynamic> attachments = [];
    try {
      attachments = jsonDecode(entry.attachments) as List;
    } catch (_) {}
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(entry.title, style: TextStyle(color: t.text)),
        content: SizedBox(
          width: 570,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _diaryDate(entry.createdAt),
                  style: TextStyle(color: t.accent, fontSize: 11),
                ),
                const SizedBox(height: 8),
                FutureBuilder<Game?>(
                  future: GameStore.instance.game(entry.gameId),
                  builder: (context, s) => Text(
                    s.data?.title ?? '',
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ),
                if (entry.content.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SelectableText(
                    entry.content,
                    style: TextStyle(color: t.text),
                  ),
                ],
                const SizedBox(height: 14),
                ...attachments.map((a) {
                  if (a['kind'] == 'image') {
                    final path = a['path'] as String? ?? '';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: File(path).existsSync()
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Image.file(
                                File(path),
                                width: double.infinity,
                                fit: BoxFit.contain,
                              ),
                            )
                          : Text(
                              'Изображение недоступно',
                              style: TextStyle(color: t.muted),
                            ),
                    );
                  }
                  if (a['kind'] == 'link') {
                    final url = a['url'] as String;
                    return TextButton.icon(
                      onPressed: () => launchUrl(
                        Uri.parse(url),
                        mode: LaunchMode.externalApplication,
                      ),
                      icon: const Icon(Icons.open_in_new),
                      label: Text(url),
                    );
                  }
                  final path = a['path'] as String? ?? '';
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.insert_drive_file),
                    title: Text(a['name'] ?? 'Файл'),
                    subtitle: Text(
                      File(path).existsSync() ? path : 'Файл недоступен',
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _editDiaryEntry(t, entry);
            },
            child: const Text('Редактировать'),
          ),
          TextButton(
            onPressed: () async {
              await GameStore.instance.deleteDiaryEntry(entry.id!);
              if (mounted) setState(() => refresh++);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Удалить'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Widget _charactersPage(RealmTheme t, bool compact) =>
      FutureBuilder<List<RealmCharacter>>(
        key: ValueKey(refresh),
        future: GameStore.instance.characters(),
        builder: (context, snapshot) {
          final items = snapshot.data ?? [];
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 18 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ТВОИ ГЕРОИ',
                            style: TextStyle(
                              color: t.accent,
                              fontSize: 10,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Персонажи',
                            style: TextStyle(color: t.text, fontSize: 29),
                          ),
                          Text(
                            'Истории, характеристики и билды.',
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: () => _editCharacter(t, null),
                      icon: const Icon(Icons.add),
                      label: const Text('Добавить'),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                if (items.isEmpty)
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.all(28),
                      child: Center(
                        child: Column(
                          children: [
                            ThemeIcon(theme: t, name: 'diary', size: 38),
                            const SizedBox(height: 12),
                            Text(
                              'Здесь пока нет персонажей',
                              style: TextStyle(color: t.text, fontSize: 17),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Создай героя и привяжи его к игре.',
                              style: TextStyle(color: t.muted, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 13,
                    runSpacing: 13,
                    children: items
                        .map(
                          (c) => InkWell(
                            onTap: () => _showCharacter(t, c),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              width: compact ? 240 : 285,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: t.surface,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: t.accent.withValues(alpha: .2),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(9),
                                        child:
                                            c.imagePath.isNotEmpty &&
                                                File(c.imagePath).existsSync()
                                            ? Image.file(
                                                File(c.imagePath),
                                                width: 48,
                                                height: 48,
                                                fit: BoxFit.cover,
                                              )
                                            : Container(
                                                width: 48,
                                                height: 48,
                                                color: t.panel,
                                                child: Center(
                                                  child: ThemeIcon(
                                                    theme: t,
                                                    name: 'diary',
                                                    size: 24,
                                                  ),
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              c.name,
                                              style: TextStyle(
                                                color: t.text,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              c.role.isEmpty
                                                  ? 'Без роли'
                                                  : c.role,
                                              style: TextStyle(
                                                color: t.muted,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  FutureBuilder<Game?>(
                                    future: c.gameId == null
                                        ? Future.value(null)
                                        : GameStore.instance.game(c.gameId!),
                                    builder: (context, s) => Text(
                                      s.data?.title ?? 'Игра не привязана',
                                      style: TextStyle(
                                        color: t.accent,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                  if (c.biography.isNotEmpty)
                                    Text(
                                      c.biography,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
          );
        },
      );

  List<MapEntry<String, String>> _characterStats(
    RealmCharacter character,
    List<GameBuild> builds,
  ) {
    final result = <MapEntry<String, String>>[];
    for (final build in builds) {
      final values = BuildEngine.decode(build.data);
      final schema = BuildEngine.byId(build.schemaId);
      for (final field in schema.fields.where(
        (field) => field.type == BuildFieldType.statList,
      )) {
        try {
          final rows = jsonDecode(values[field.key] ?? '[]');
          if (rows is List) {
            for (final row in rows) {
              if (row is Map) {
                final name = row['name']?.toString().trim() ?? '';
                final value = row['value']?.toString().trim() ?? '';
                if (name.isNotEmpty) result.add(MapEntry(name, value));
              }
            }
          }
        } catch (_) {}
      }
    }
    if (result.isNotEmpty) return result;
    try {
      final legacy = jsonDecode(character.attributes);
      if (legacy is Map)
        return legacy.entries
            .map((e) => MapEntry(e.key.toString(), e.value.toString()))
            .toList();
      if (legacy is List)
        return legacy
            .whereType<Map>()
            .map(
              (e) => MapEntry(
                e['name']?.toString() ?? '',
                e['value']?.toString() ?? '',
              ),
            )
            .where((e) => e.key.isNotEmpty)
            .toList();
    } catch (_) {}
    return [];
  }

  Future<void> _editCharacter(RealmTheme t, RealmCharacter? character) async {
    final name = TextEditingController(text: character?.name ?? '');
    final role = TextEditingController(text: character?.role ?? '');
    final biography = TextEditingController(text: character?.biography ?? '');
    final notes = TextEditingController(text: character?.notes ?? '');
    final appearance = TextEditingController(text: character?.appearance ?? '');
    String imagePath = character?.imagePath ?? '';
    final games = await GameStore.instance.games();
    final allBuilds = await GameStore.instance.builds();
    final existingBuilds = character?.id == null
        ? <GameBuild>[]
        : await GameStore.instance.characterBuilds(character!.id!);
    final selectedBuildIds = existingBuilds.map((b) => b.id!).toSet();
    int? gameId = character?.gameId;
    final form = GlobalKey<FormState>();

    Future<void> chooseImage(StateSetter update) async {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty || files.first.path == null) return;
      final source = File(files.first.path!);
      final dir = await getApplicationSupportDirectory();
      final images = Directory(p.join(dir.path, 'character_images'));
      await images.create(recursive: true);
      final extension = p.extension(source.path).toLowerCase();
      final destination = p.join(
        images.path,
        'character_' +
            DateTime.now().microsecondsSinceEpoch.toString() +
            extension,
      );
      await source.copy(destination);
      update(() => imagePath = destination);
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            character == null ? 'Новый персонаж' : 'Редактировать персонажа',
            style: TextStyle(color: t.text),
          ),
          content: SizedBox(
            width: 560,
            child: Form(
              key: form,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(labelText: 'Имя'),
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Укажи имя' : null,
                    ),
                    _gamePicker(
                      theme: t,
                      games: games,
                      selectedId: gameId,
                      allowNone: true,
                      label: 'Связанная игра',
                      onChanged: (v) => update(() {
                        gameId = v;
                      }),
                    ),
                    TextFormField(
                      controller: role,
                      decoration: const InputDecoration(
                        labelText: 'Класс / роль / происхождение',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'ПОРТРЕТ ПЕРСОНАЖА',
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      height: 190,
                      decoration: BoxDecoration(
                        color: t.panel,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .25),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child:
                          imagePath.isNotEmpty && File(imagePath).existsSync()
                          ? Image.file(File(imagePath), fit: BoxFit.contain)
                          : Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.image_outlined,
                                    size: 38,
                                    color: t.muted,
                                  ),
                                  const SizedBox(height: 7),
                                  Text(
                                    'Изображение ещё не выбрано',
                                    style: TextStyle(
                                      color: t.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: () => chooseImage(update),
                          icon: const Icon(Icons.upload_file, size: 17),
                          label: const Text('Выбрать изображение'),
                        ),
                        if (imagePath.isNotEmpty)
                          IconButton(
                            tooltip: 'Убрать изображение',
                            onPressed: () => update(() => imagePath = ''),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'ПРИВЯЗАННЫЕ БИЛДЫ',
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (allBuilds
                        .where((b) => gameId == null || b.gameId == gameId)
                        .isEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Для выбранной игры пока нет билдов.',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      )
                    else
                      ...allBuilds
                          .where((b) => gameId == null || b.gameId == gameId)
                          .map(
                            (b) => CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: selectedBuildIds.contains(b.id),
                              title: Text(
                                b.title,
                                style: TextStyle(color: t.text, fontSize: 12),
                              ),
                              subtitle: Text(
                                BuildEngine.byId(b.schemaId).name,
                                style: TextStyle(color: t.muted, fontSize: 10),
                              ),
                              onChanged: (value) => update(() {
                                if (value == true) {
                                  selectedBuildIds.add(b.id!);
                                } else {
                                  selectedBuildIds.remove(b.id);
                                }
                              }),
                            ),
                          ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: appearance,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Внешность / описание образа',
                      ),
                    ),
                    TextFormField(
                      controller: biography,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Биография и история',
                      ),
                    ),
                    TextFormField(
                      controller: notes,
                      maxLines: 3,
                      decoration: const InputDecoration(labelText: 'Заметки'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (saved == true) {
      final allowedBuildIds = selectedBuildIds
          .where(
            (id) => allBuilds.any(
              (b) => b.id == id && (gameId == null || b.gameId == gameId),
            ),
          )
          .toList();
      await GameStore.instance.saveCharacter(
        RealmCharacter(
          id: character?.id,
          gameId: gameId,
          name: name.text.trim(),
          role: role.text.trim(),
          imagePath: imagePath,
          biography: biography.text.trim(),
          notes: notes.text.trim(),
          appearance: appearance.text.trim(),
          attributes: character?.attributes ?? '[]',
        ),
        allowedBuildIds,
      );
      if (mounted) setState(() => refresh++);
    }
    for (final c in [name, role, biography, notes, appearance]) {
      c.dispose();
    }
  }

  Future<void> _showCharacter(RealmTheme t, RealmCharacter c) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(c.name, style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (c.role.isNotEmpty)
                    Text(c.role, style: TextStyle(color: t.accent)),
                  if (c.gameId != null)
                    FutureBuilder<Game?>(
                      future: GameStore.instance.game(c.gameId!),
                      builder: (context, s) => Text(
                        s.data?.title ?? '',
                        style: TextStyle(color: t.muted, fontSize: 11),
                      ),
                    ),
                  if (c.imagePath.isNotEmpty &&
                      File(c.imagePath).existsSync()) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(c.imagePath),
                        width: double.infinity,
                        height: 260,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                  if (c.appearance.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'ОБРАЗ',
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 10,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(c.appearance, style: TextStyle(color: t.text)),
                  ],
                  if (c.biography.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'БИОГРАФИЯ',
                      style: TextStyle(color: t.accent, fontSize: 10),
                    ),
                    Text(c.biography, style: TextStyle(color: t.text)),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'СВЯЗАННЫЕ БИЛДЫ',
                    style: TextStyle(color: t.accent, fontSize: 10),
                  ),
                  FutureBuilder<List<GameBuild>>(
                    key: ValueKey(refresh),
                    future: GameStore.instance.characterBuilds(c.id!),
                    builder: (context, s) {
                      final list = s.data ?? [];
                      final stats = _characterStats(c, list);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (stats.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              'ХАРАКТЕРИСТИКИ ИЗ БИЛДА',
                              style: TextStyle(
                                color: t.accent,
                                fontSize: 10,
                                letterSpacing: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: stats
                                  .map(
                                    (stat) => _detailChip(
                                      t,
                                      '${stat.key}: ${stat.value}',
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                          if (list.isEmpty)
                            Text(
                              'Пока нет привязанных билдов',
                              style: TextStyle(color: t.muted),
                            ),
                          ...list.map(
                            (b) => ListTile(
                              dense: true,
                              title: Text(
                                b.title,
                                style: TextStyle(color: t.text),
                              ),
                              subtitle: Text(BuildEngine.byId(b.schemaId).name),
                              trailing: IconButton(
                                icon: const Icon(Icons.link_off),
                                onPressed: () async {
                                  await GameStore.instance.detachBuild(
                                    c.id!,
                                    b.id!,
                                  );
                                  update(() => refresh++);
                                },
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await _attachCharacterBuild(t, c);
                              update(() => refresh++);
                            },
                            icon: const Icon(Icons.add_link),
                            label: const Text('Привязать билд'),
                          ),
                        ],
                      );
                    },
                  ),
                  if (c.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'ЗАМЕТКИ',
                      style: TextStyle(color: t.accent, fontSize: 10),
                    ),
                    Text(c.notes, style: TextStyle(color: t.text)),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await _editCharacter(t, c);
              },
              child: const Text('Редактировать'),
            ),
            TextButton(
              onPressed: () async {
                await GameStore.instance.deleteCharacter(c.id!);
                if (mounted) setState(() => refresh++);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Удалить'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _attachCharacterBuild(RealmTheme t, RealmCharacter c) async {
    final builds = await GameStore.instance.builds(gameId: c.gameId);
    if (builds.isEmpty) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Для этой игры пока нет билдов.')),
        );
      return;
    }
    int? selected = builds.first.id;
    final id = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: const Text('Привязать билд'),
          content: DropdownButtonFormField<int>(
            initialValue: selected,
            items: builds
                .map((b) => DropdownMenuItem(value: b.id, child: Text(b.title)))
                .toList(),
            onChanged: (v) => update(() => selected = v),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: const Text('Привязать'),
            ),
          ],
        ),
      ),
    );
    if (id != null) await GameStore.instance.attachBuild(c.id!, id);
  }

  Widget _libraryHome(
    RealmTheme t,
    bool compact, {
    required bool showAll,
  }) => FutureBuilder<List<Game>>(
    key: ValueKey(refresh),
    future: GameStore.instance.games(),
    builder: (context, s) {
      final games = s.data ?? [];
      final query = _gameQuery.trim().toLowerCase();
      final filteredGames = games.where((g) {
        final matchesQuery =
            query.isEmpty ||
            g.title.toLowerCase().contains(query) ||
            g.genre.toLowerCase().contains(query) ||
            g.platform.toLowerCase().contains(query) ||
            g.status.toLowerCase().contains(query);
        return matchesQuery &&
            (_libraryStatus == 'Все статусы' || g.status == _libraryStatus);
      }).toList();
      filteredGames.sort((a, b) {
        int result;
        switch (_librarySort) {
          case 'По названию':
            result = a.title.toLowerCase().compareTo(b.title.toLowerCase());
            break;
          case 'Время в Steam':
            result = (a.playtimeMinutes ?? 0).compareTo(b.playtimeMinutes ?? 0);
            break;
          case 'По статусу':
            result = a.status.toLowerCase().compareTo(b.status.toLowerCase());
            break;
          case 'По жанру':
            result = a.genre.toLowerCase().compareTo(b.genre.toLowerCase());
            break;
          default:
            result = (a.id ?? 0).compareTo(b.id ?? 0);
        }
        return _libraryAscending ? result : -result;
      });
      return SingleChildScrollView(
        padding: EdgeInsets.all(compact ? 18 : 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              showAll
                  ? '\u041a\u041e\u041b\u041b\u0415\u041a\u0426\u0418\u042f'
                  : '\u0422\u0412\u041e\u0418 \u041c\u0418\u0420\u042b, \u0422\u0412\u041e\u0418 \u041f\u0420\u0410\u0412\u0418\u041b\u0410',
              style: TextStyle(color: t.accent, fontSize: 10, letterSpacing: 2),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    showAll
                        ? '\u041c\u043e\u044f \u0431\u0438\u0431\u043b\u0438\u043e\u0442\u0435\u043a\u0430'
                        : '\u0414\u043e\u0431\u0440\u043e \u043f\u043e\u0436\u0430\u043b\u043e\u0432\u0430\u0442\u044c \u0432 Realms',
                    style: TextStyle(
                      color: t.text,
                      fontSize: compact ? 24 : 31,
                    ),
                  ),
                ),
                if (showAll)
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _searchSteamCatalog(t),
                        icon: ThemeIcon(theme: t, name: 'search', size: 16),
                        label: const Text(
                          '\u041d\u0430\u0439\u0442\u0438 \u0432 Steam',
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _addGame(t),
                        icon: ThemeIcon(theme: t, name: 'add', size: 17),
                        label: const Text(
                          '\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c',
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Игровая библиотека, персонажи и истории прохождения.',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 22),
            _steamCard(t),
            if (!showAll) const SizedBox(height: 20),
            if (!showAll)
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _stat(t, 'ИГРЫ', games.length.toString(), 'games'),
                  _stat(t, 'БИЛДЫ', '0', 'tasks'),
                  _stat(
                    t,
                    'ИГРОВЫЕ ЧАСЫ',
                    (games.fold<int>(
                              0,
                              (sum, g) => sum + (g.playtimeMinutes ?? 0),
                            ) ~/
                            60)
                        .toString(),
                    'calendar',
                  ),
                ],
              ),
            const SizedBox(height: 26),
            if (!showAll)
              Text(
                'Твоя библиотека',
                style: TextStyle(color: t.text, fontSize: 20),
              ),
            if (!showAll) const SizedBox(height: 12),
            if (showAll) ...[
              const SizedBox(height: 18),
              TextField(
                onChanged: (value) => setState(() => _gameQuery = value),
                style: TextStyle(color: t.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: '\u041f\u043e\u0438\u0441\u043a \u043f\u043e \u043d\u0430\u0437\u0432\u0430\u043d\u0438\u044e, \u0436\u0430\u043d\u0440\u0443 \u0438\u043b\u0438 \u043f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u0435',
                  hintStyle: TextStyle(color: t.muted, fontSize: 12),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ThemeIcon(theme: t, name: 'search', size: 19),
                  ),
                  suffixIcon: _gameQuery.isEmpty
                      ? null
                      : IconButton(
                          onPressed: () => setState(() => _gameQuery = ''),
                          icon: ThemeIcon(theme: t, name: 'close', size: 17),
                        ),
                  filled: true,
                  fillColor: t.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(
                      color: t.accent.withValues(alpha: .2),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(
                      color: t.accent.withValues(alpha: .2),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: BorderSide(color: t.accent, width: 1.4),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    child: DropdownButtonFormField<String>(
                      initialValue: _librarySort,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Сортировка',
                        prefixIcon: Icon(Icons.sort),
                      ),
                      items:
                          [
                                'Добавлены недавно',
                                'По названию',
                                'Время в Steam',
                                'По статусу',
                                'По жанру',
                              ]
                              .map(
                                (v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(
                                    v,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: (v) =>
                          setState(() => _librarySort = v ?? _librarySort),
                    ),
                  ),
                  IconButton(
                    tooltip: _libraryAscending
                        ? 'По возрастанию'
                        : 'По убыванию',
                    onPressed: () =>
                        setState(() => _libraryAscending = !_libraryAscending),
                    icon: Icon(
                      _libraryAscending
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      color: t.accent,
                    ),
                  ),
                  SizedBox(
                    width: 190,
                    child: DropdownButtonFormField<String>(
                      initialValue: _libraryStatus,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Статус',
                        prefixIcon: Icon(Icons.filter_list),
                      ),
                      items:
                          [
                                'Все статусы',
                                'Не начата',
                                'Играю',
                                'Пройдена',
                                'На паузе',
                                'Заброшена',
                              ]
                              .map(
                                (v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(
                                    v,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                      onChanged: (v) =>
                          setState(() => _libraryStatus = v ?? _libraryStatus),
                    ),
                  ),
                  Text(
                    '${filteredGames.length} из ${games.length}',
                    style: TextStyle(color: t.muted, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 18),
            ],
            if (games.isEmpty)
              _empty(t)
            else if (filteredGames.isEmpty)
              _card(
                t,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      children: [
                        ThemeIcon(theme: t, name: 'search', size: 32),
                        const SizedBox(height: 10),
                        Text(
                          'РќРёС‡РµРіРѕ РЅРµ РЅР°Р№РґРµРЅРѕ',
                          style: TextStyle(color: t.text, fontSize: 16),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'РџРѕРїСЂРѕР±СѓР№ РёР·РјРµРЅРёС‚СЊ РїРѕРёСЃРєРѕРІС‹Р№ Р·Р°РїСЂРѕСЃ.',
                          style: TextStyle(color: t.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              _gameGrid(
                t,
                showAll ? filteredGames : games.take(4).toList(),
                compact,
              ),
          ],
        ),
      );
    },
  );
  Widget _steamCard(RealmTheme t) => _card(
    t,
    Row(
      children: [
        ThemeIcon(theme: t, name: 'games', size: 27),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Steam',
                style: TextStyle(color: t.text, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 3),
              Text(
                _steamProfile == null
                    ? '\u041f\u043e\u0434\u043a\u043b\u044e\u0447\u0438 \u0430\u043a\u043a\u0430\u0443\u043d\u0442 Steam, \u0447\u0442\u043e\u0431\u044b \u0438\u043c\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u0442\u044c \u0431\u0438\u0431\u043b\u0438\u043e\u0442\u0435\u043a\u0443 \u0438 \u0438\u0433\u0440\u043e\u0432\u043e\u0435 \u0432\u0440\u0435\u043c\u044f.'
                    : '\u041f\u043e\u0434\u043a\u043b\u044e\u0447\u0451\u043d \u0430\u043a\u043a\u0430\u0443\u043d\u0442 ${_steamProfile!.personaName}',
                style: TextStyle(color: t.muted, fontSize: 11),
              ),
              if (_steamError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    _steamError!,
                    style: TextStyle(
                      color: t.dark
                          ? const Color(0xFFFFB4AB)
                          : const Color(0xFFB3261E),
                      fontSize: 11,
                    ),
                  ),
                ),
              if (_steamImported != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '\u041d\u043e\u0432\u044b\u0445 \u0438\u0433\u0440 \u0434\u043e\u0431\u0430\u0432\u043b\u0435\u043d\u043e: ${_steamImported}',
                    style: TextStyle(color: t.accent, fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
        if (_steamBusy)
          const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else if (_steamProfile == null)
          OutlinedButton(
            onPressed: () => _connectSteam(t),
            child: Text(
              '\u041f\u043e\u0434\u043a\u043b\u044e\u0447\u0438\u0442\u044c Steam',
              style: TextStyle(color: t.accent, fontSize: 11),
            ),
          )
        else
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton(
                onPressed: () => _importSteam(t),
                child: Text(
                  '\u0418\u043c\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u0442\u044c \u0438\u0433\u0440\u044b',
                  style: TextStyle(color: t.accent, fontSize: 11),
                ),
              ),
              IconButton(
                tooltip: '\u041e\u0442\u043a\u043b\u044e\u0447\u0438\u0442\u044c Steam',
                onPressed: () async {
                  await SteamService.instance.disconnect();
                  if (mounted)
                    setState(() {
                      _steamProfile = null;
                      _steamImported = null;
                      _steamError = null;
                    });
                },
                icon: ThemeIcon(theme: t, name: 'close', size: 18),
              ),
            ],
          ),
      ],
    ),
  );
  Widget _stat(RealmTheme t, String label, String value, String icon) =>
      Container(
        width: 170,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: t.accent.withValues(alpha: .17)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ThemeIcon(theme: t, name: icon, size: 24),
            const SizedBox(height: 12),
            Text(value, style: TextStyle(color: t.text, fontSize: 22)),
            Text(
              label,
              style: TextStyle(color: t.muted, fontSize: 9, letterSpacing: 1),
            ),
          ],
        ),
      );
  Widget _empty(RealmTheme t) => _card(
    t,
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Center(
        child: Column(
          children: [
            ThemeIcon(theme: t, name: 'wishes', size: 38),
            const SizedBox(height: 12),
            Text(
              'Твоя коллекция пока пуста',
              style: TextStyle(color: t.text, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              'Добавь игру вручную или подключи Steam.',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: () => _addGame(t),
              icon: ThemeIcon(theme: t, name: 'add', size: 24),
              label: const Text('Добавить игру'),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _gameGrid(RealmTheme t, List<Game> games, bool compact) {
    return Wrap(
      spacing: 13,
      runSpacing: 13,
      children: games.map((g) {
        return InkWell(
          borderRadius: BorderRadius.circular(15),
          onTap: () => _openGame(g, t),
          child: Container(
            width: compact ? 175 : 220,
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: t.accent.withValues(alpha: .17)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 78,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: t.panel,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: g.headerUrl == null
                      ? ThemeIcon(theme: t, name: 'games', size: 31)
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Image.network(
                            g.headerUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) =>
                                ThemeIcon(theme: t, name: 'games', size: 31),
                          ),
                        ),
                ),
                const SizedBox(height: 10),
                Text(
                  g.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: t.text, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  g.platform,
                  style: TextStyle(color: t.muted, fontSize: 10),
                ),
                if (g.playtimeMinutes != null)
                  Text(
                    'Playtime: ${g.playtimeMinutes} min',
                    style: TextStyle(color: t.muted, fontSize: 10),
                  ),
                const SizedBox(height: 8),
                const SizedBox(height: 5),
                PopupMenuButton<String>(
                  tooltip: '\u0418\u0437\u043c\u0435\u043d\u0438\u0442\u044c \u0441\u0442\u0430\u0442\u0443\u0441 \u0438\u0433\u0440\u044b',
                  onSelected: (value) async {
                    if (g.id == null || value == g.status) return;
                    await GameStore.instance.updateStatus(g.id!, value);
                    if (mounted) setState(() => refresh++);
                  },
                  itemBuilder: (context) =>
                      [
                            '\u041d\u0435 \u043d\u0430\u0447\u0430\u0442\u0430',
                            '\u0418\u0433\u0440\u0430\u044e',
                            '\u041f\u0440\u043e\u0439\u0434\u0435\u043d\u0430',
                            '\u041d\u0430 \u043f\u0430\u0443\u0437\u0435',
                            '\u0417\u0430\u0431\u0440\u043e\u0448\u0435\u043d\u0430',
                          ]
                          .map(
                            (value) => PopupMenuItem<String>(
                              value: value,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (value == g.status)
                                    Icon(Icons.check, size: 16, color: t.accent)
                                  else
                                    const SizedBox(width: 16),
                                  const SizedBox(width: 7),
                                  Text(value),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: t.panel,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: t.accent.withValues(alpha: .22),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          g.status,
                          style: TextStyle(color: t.accent, fontSize: 10),
                        ),
                        const SizedBox(width: 5),
                        Icon(Icons.expand_more, size: 16, color: t.accent),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Future<void> _searchSteamCatalog(RealmTheme t) async {
    final controller = TextEditingController();
    List<SteamCatalogGame> results = [];
    final addedIds = <int>{};
    bool loading = false;
    bool searched = false;
    String? error;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> search() async {
            final term = controller.text.trim();
            if (term.length < 2) {
              setDialogState(() {
                error = '\u0412\u0432\u0435\u0434\u0438\u0442\u0435 \u0445\u043e\u0442\u044f \u0431\u044b \u0434\u0432\u0430 \u0441\u0438\u043c\u0432\u043e\u043b\u0430.';
                results = [];
                searched = false;
              });
              return;
            }
            setDialogState(() {
              loading = true;
              error = null;
              searched = true;
            });
            try {
              final found = await SteamService.instance.searchCatalog(term);
              final existing = <int>{};
              for (final item in found) {
                if (await GameStore.instance.containsSteamGame(item.appId))
                  existing.add(item.appId);
              }
              setDialogState(() {
                results = found;
                addedIds
                  ..clear()
                  ..addAll(existing);
              });
            } catch (e) {
              setDialogState(() {
                error = e.toString().replaceFirst('Exception: ', '');
                results = [];
              });
            } finally {
              setDialogState(() => loading = false);
            }
          }

          return AlertDialog(
            backgroundColor: t.surface,
            title: Text(
              '\u041f\u043e\u0438\u0441\u043a \u0438\u0433\u0440 \u0432 Steam',
              style: TextStyle(color: t.text),
            ),
            content: SizedBox(
              width: 620,
              height: 480,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: controller,
                          autofocus: true,
                          style: TextStyle(color: t.text),
                          decoration: InputDecoration(
                            hintText: '\u041d\u0430\u0437\u0432\u0430\u043d\u0438\u0435 \u0438\u0433\u0440\u044b',
                            prefixIcon: const Icon(Icons.search),
                            filled: true,
                            fillColor: t.panel,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onSubmitted: (_) => search(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: loading ? null : search,
                        child: const Text('\u041d\u0430\u0439\u0442\u0438'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: loading
                        ? const Center(child: CircularProgressIndicator())
                        : error != null
                        ? Center(
                            child: Text(
                              error!,
                              style: TextStyle(color: t.muted),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : results.isEmpty
                        ? Center(
                            child: Text(
                              searched
                                  ? '\u041d\u0438\u0447\u0435\u0433\u043e \u043d\u0435 \u043d\u0430\u0439\u0434\u0435\u043d\u043e'
                                  : '\u0412\u0432\u0435\u0434\u0438 \u043d\u0430\u0437\u0432\u0430\u043d\u0438\u0435 \u0438\u0433\u0440\u044b \u0434\u043b\u044f \u043f\u043e\u0438\u0441\u043a\u0430 \u0432 \u043a\u0430\u0442\u0430\u043b\u043e\u0433\u0435 Steam.',
                              style: TextStyle(color: t.muted),
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView.separated(
                            itemCount: results.length,
                            separatorBuilder: (_, _) =>
                                Divider(color: t.accent.withValues(alpha: .14)),
                            itemBuilder: (context, index) {
                              final item = results[index];
                              final added = addedIds.contains(item.appId);
                              return Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(7),
                                    child: SizedBox(
                                      width: 112,
                                      height: 53,
                                      child: item.imageUrl == null
                                          ? ColoredBox(
                                              color: t.panel,
                                              child: Icon(
                                                Icons.videogame_asset,
                                                color: t.muted,
                                              ),
                                            )
                                          : Image.network(
                                              item.imageUrl!,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  ColoredBox(
                                                    color: t.panel,
                                                    child: Icon(
                                                      Icons.videogame_asset,
                                                      color: t.muted,
                                                    ),
                                                  ),
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.text,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          'AppID ' +
                                              item.appId.toString() +
                                              (item.price == null
                                                  ? ''
                                                  : ' В· ' + item.price!),
                                          style: TextStyle(
                                            color: t.muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  if (added)
                                    Text(
                                      '\u0412 \u0431\u0438\u0431\u043b\u0438\u043e\u0442\u0435\u043a\u0435',
                                      style: TextStyle(
                                        color: t.accent,
                                        fontSize: 11,
                                      ),
                                    )
                                  else
                                    OutlinedButton(
                                      onPressed: () async {
                                        final ok = await GameStore.instance
                                            .addCatalogGame(item);
                                        if (!dialogContext.mounted) return;
                                        setDialogState(
                                          () => addedIds.add(item.appId),
                                        );
                                        if (ok && mounted)
                                          setState(() => refresh++);
                                      },
                                      child: const Text(
                                        '\u0414\u043e\u0431\u0430\u0432\u0438\u0442\u044c',
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('\u0417\u0430\u043a\u0440\u044b\u0442\u044c'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _addGame(RealmTheme t) async {
    final title = TextEditingController(), genre = TextEditingController();
    String platform = 'Steam', status = 'Не начата';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: t.surface,
          title: Text('Добавить игру', style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: const InputDecoration(labelText: 'Название игры'),
                ),
                TextField(
                  controller: genre,
                  decoration: const InputDecoration(labelText: 'Жанр'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField(
                  initialValue: platform,
                  decoration: const InputDecoration(
                    labelText: 'Магазин / платформа',
                  ),
                  items:
                      [
                            'Steam',
                            'GOG',
                            'Epic Games',
                            'Microsoft Store',
                            'Другой PC',
                          ]
                          .map(
                            (x) => DropdownMenuItem(value: x, child: Text(x)),
                          )
                          .toList(),
                  onChanged: (v) => setD(() => platform = v ?? platform),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Статус'),
                  items:
                      [
                            'Не начата',
                            'Играю',
                            'Пройдена',
                            'На паузе',
                            'Заброшена',
                          ]
                          .map(
                            (x) => DropdownMenuItem(value: x, child: Text(x)),
                          )
                          .toList(),
                  onChanged: (v) => setD(() => status = v ?? status),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty) {
      await GameStore.instance.add(
        Game(
          title: title.text.trim(),
          genre: genre.text.trim(),
          platform: platform,
          status: status,
        ),
      );
      setState(() => refresh++);
    }
    title.dispose();
    genre.dispose();
  }

  Widget _buildLibrary(
    RealmTheme t,
    bool compact,
  ) => FutureBuilder<List<GameBuild>>(
    future: GameStore.instance.builds(),
    builder: (context, snapshot) {
      final builds = snapshot.data ?? [];
      return FutureBuilder<List<Game>>(
        future: GameStore.instance.games(),
        builder: (context, gameSnapshot) {
          final games = gameSnapshot.data ?? [];
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 18 : 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'КОНСТРУКТОР СБОРОК',
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 10,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Твои билды',
                  style: TextStyle(color: t.text, fontSize: 29),
                ),
                const SizedBox(height: 8),
                Text(
                  'Универсальные сборки для разных жанров и игровых систем.',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 22),
                if (snapshot.connectionState == ConnectionState.waiting)
                  const Center(child: CircularProgressIndicator())
                else if (builds.isEmpty)
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 25),
                      child: Column(
                        children: [
                          ThemeIcon(theme: t, name: 'planner', size: 38),
                          const SizedBox(height: 12),
                          Text(
                            'Здесь пока нет билдов',
                            style: TextStyle(color: t.text, fontSize: 17),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            'Открой игру в библиотеке и создай первую сборку.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 15),
                          OutlinedButton(
                            onPressed: () => setState(() => page = 1),
                            child: const Text('Перейти в библиотеку'),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: builds.map((build) {
                      final game = games
                          .where((g) => g.id == build.gameId)
                          .firstOrNull;
                      return Container(
                        width: compact ? 260 : 300,
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(15),
                          border: Border.all(
                            color: t.accent.withValues(alpha: .18),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ThemeIcon(theme: t, name: 'tasks', size: 23),
                            const SizedBox(height: 10),
                            Text(
                              build.title,
                              style: TextStyle(
                                color: t.text,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              game?.title ?? 'Игра удалена',
                              style: TextStyle(color: t.muted, fontSize: 11),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Изменён: ${build.updatedAt.toLocal().toString().substring(0, 16)}',
                              style: TextStyle(color: t.muted, fontSize: 10),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          );
        },
      );
    },
  );

  Future<void> _openGame(Game game, RealmTheme t) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: t.bg,
          appBar: AppBar(
            backgroundColor: t.surface,
            foregroundColor: t.text,
            title: Text(game.title),
          ),
          body: Stack(
            children: [
              Positioned(
                right: -40,
                top: -30,
                width: 280,
                height: 280,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t.dark ? .22 : .19,
                    child: SvgPicture.asset(
                      t.decor,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: -45,
                bottom: -55,
                width: 210,
                height: 210,
                child: IgnorePointer(
                  child: Opacity(
                    opacity: t.dark ? .15 : .12,
                    child: Transform.rotate(
                      angle: 3.14,
                      child: SvgPicture.asset(
                        t.decorSecondary,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
                    ),
                  ),
                ),
              ),
              FutureBuilder<List<dynamic>>(
                future: Future.wait<dynamic>([
                  GameStore.instance.builds(gameId: game.id),
                  GameStore.instance.diaryEntries(gameId: game.id),
                  GameStore.instance.achievements(gameId: game.id),
                  GameStore.instance.characters().then(
                    (items) => items.where((c) => c.gameId == game.id).toList(),
                  ),
                  GameStore.instance.playSessions().then(
                    (items) => items
                        .where((session) => session.gameId == game.id)
                        .toList(),
                  ),
                ]),
                builder: (context, snapshot) {
                  final data = snapshot.data ?? const <dynamic>[];
                  final builds = data.isEmpty
                      ? <GameBuild>[]
                      : data[0] as List<GameBuild>;
                  final diary = data.length < 2
                      ? <DiaryEntry>[]
                      : data[1] as List<DiaryEntry>;
                  final achievements = data.length < 3
                      ? <RealmAchievement>[]
                      : data[2] as List<RealmAchievement>;
                  final characters = data.length < 4
                      ? <RealmCharacter>[]
                      : data[3] as List<RealmCharacter>;
                  final sessions = data.length < 5
                      ? <PlaySession>[]
                      : data[4] as List<PlaySession>;
                  final unlocked = achievements.where((a) => a.achieved).length;
                  final sessionMinutes = sessions.fold<int>(
                    0,
                    (sum, item) => sum + item.durationMinutes,
                  );
                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(22),
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: t.accent.withValues(alpha: .2),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ThemeIcon(theme: t, name: 'games', size: 34),
                              const SizedBox(height: 16),
                              Text(
                                game.title,
                                style: TextStyle(color: t.text, fontSize: 26),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _detailChip(t, game.platform),
                                  _detailChip(t, game.status),
                                  if (game.genre.isNotEmpty)
                                    _detailChip(t, game.genre),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _stat(
                              t,
                              'ПЕРСОНАЖИ',
                              '${characters.length}',
                              'books',
                            ),
                            _stat(t, 'БИЛДЫ', '${builds.length}', 'tasks'),
                            _stat(
                              t,
                              'ДОСТИЖЕНИЯ',
                              '$unlocked/${achievements.length}',
                              'success',
                            ),
                            _stat(
                              t,
                              'ЗАПИСИ ДНЕВНИКА',
                              '${diary.length}',
                              'diary',
                            ),
                            _stat(
                              t,
                              'СЕССИИ',
                              '${sessions.length}',
                              'calendar',
                            ),
                            _stat(
                              t,
                              'ВРЕМЯ В СЕССИЯХ',
                              '${sessionMinutes ~/ 60} ч ${sessionMinutes % 60} м',
                              'calendar',
                            ),
                          ],
                        ),
                        if (game.steamAppId != null) ...[
                          const SizedBox(height: 20),
                          _steamDetails(t, game.steamAppId!),
                        ],
                        const SizedBox(height: 12),
                        _gameCharactersSection(t, game, characters, diary),
                        const SizedBox(height: 12),
                        _gameSection(
                          t,
                          'Дневник прохождения',
                          diary.isEmpty
                              ? 'Записей пока нет.'
                              : diary
                                    .take(4)
                                    .map(
                                      (entry) =>
                                          '${entry.title} · ${entry.createdAt.toLocal().toString().substring(0, 10)}',
                                    )
                                    .join('  •  '),
                        ),
                        const SizedBox(height: 12),
                        _gameAchievementSection(
                          t,
                          game,
                          achievements,
                          unlocked,
                        ),
                        const SizedBox(height: 12),
                        _gameSection(
                          t,
                          'Последние игровые сессии',
                          sessions.isEmpty
                              ? 'Игровые сессии пока не записаны.'
                              : sessions
                                    .take(4)
                                    .map(
                                      (session) =>
                                          '${session.playedAt.toLocal().toString().substring(0, 10)} · ${session.durationMinutes} мин${session.note.isEmpty ? '' : ' · ${session.note}'}',
                                    )
                                    .join('  •  '),
                        ),
                        const SizedBox(height: 26),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Сборки игры',
                                style: TextStyle(color: t.text, fontSize: 20),
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () async {
                                await _createBuild(game, t);
                                if (context.mounted) {
                                  Navigator.pop(context);
                                  _openGame(game, t);
                                }
                              },
                              icon: ThemeIcon(theme: t, name: 'add', size: 17),
                              label: const Text('Новый билд'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (builds.isEmpty)
                          _card(
                            t,
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  ThemeIcon(theme: t, name: 'wishes', size: 30),
                                  const SizedBox(height: 9),
                                  Text(
                                    'Пока нет сборок для этой игры',
                                    style: TextStyle(color: t.text),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Создай первую и сохрани характеристики, экипировку и тактику.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: t.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...builds.map(
                            (build) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _card(
                                t,
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ThemeIcon(
                                          theme: t,
                                          name: 'tasks',
                                          size: 22,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Text(
                                            build.title,
                                            style: TextStyle(
                                              color: t.text,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Редактировать билд',
                                          onPressed: () async {
                                            await _editBuild(game, t, build);
                                            if (context.mounted) {
                                              Navigator.pop(context);
                                              _openGame(game, t);
                                            }
                                          },
                                          icon: Icon(
                                            Icons.edit_outlined,
                                            color: t.accent,
                                            size: 19,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      BuildEngine.byId(build.schemaId).name,
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      'Сохранено ${build.updatedAt.toLocal().toString().substring(0, 16)}',
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gameCharactersSection(
    RealmTheme t,
    Game game,
    List<RealmCharacter> characters,
    List<DiaryEntry> diary,
  ) {
    return _card(
      t,
      Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Персонажи',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${characters.length}',
                  style: TextStyle(
                    color: t.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                IconButton(
                  tooltip: 'Добавить персонажа',
                  onPressed: () async {
                    await _editCharacter(t, null);
                  },
                  icon: Icon(Icons.person_add_alt_1, color: t.accent),
                ),
              ],
            ),
            if (characters.isEmpty)
              Text(
                'В этой игре пока нет персонажей. Создай первого героя, чтобы вести его историю.',
                style: TextStyle(color: t.muted),
              )
            else
              ...characters.map((c) {
                final history =
                    diary.where((entry) => entry.characterId == c.id).toList()
                      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

                return Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => _showCharacter(t, c),
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: t.panel.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .14),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child:
                                c.imagePath.isNotEmpty &&
                                    File(c.imagePath).existsSync()
                                ? Image.file(
                                    File(c.imagePath),
                                    width: 76,
                                    height: 88,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    width: 76,
                                    height: 88,
                                    color: t.surface,
                                    child: Center(
                                      child: Icon(
                                        Icons.person_outline,
                                        size: 32,
                                        color: t.muted,
                                      ),
                                    ),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  style: TextStyle(
                                    color: t.text,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                if (c.role.isNotEmpty)
                                  Text(
                                    c.role,
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 11,
                                    ),
                                  ),
                                if (c.appearance.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      c.appearance,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 7),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 5,
                                  children: [
                                    _detailChip(
                                      t,
                                      '${history.length} записей дневника',
                                    ),
                                  ],
                                ),
                                if (history.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Последнее: ${history.first.title} · ${history.first.createdAt.toLocal().toString().substring(0, 10)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                FutureBuilder<List<GameBuild>>(
                                  future: GameStore.instance.characterBuilds(
                                    c.id!,
                                  ),
                                  builder: (context, snap) {
                                    final linked = snap.data ?? [];
                                    final stats = _characterStats(c, linked);
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 6,
                                          ),
                                          child: Text(
                                            linked.isEmpty
                                                ? 'Нет привязанных билдов'
                                                : 'Билды: ${linked.map((b) => b.title).join(', ')}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: t.accent,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                        if (stats.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 7,
                                            ),
                                            child: Wrap(
                                              spacing: 5,
                                              runSpacing: 5,
                                              children: stats
                                                  .take(6)
                                                  .map(
                                                    (stat) => _detailChip(
                                                      t,
                                                      '${stat.key}: ${stat.value}',
                                                    ),
                                                  )
                                                  .toList(),
                                            ),
                                          ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          Icon(Icons.chevron_right, color: t.muted),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _gameAchievementSection(
    RealmTheme t,
    Game game,
    List<RealmAchievement> achievements,
    int unlocked,
  ) {
    final filtered = achievements.where((a) {
      switch (_gameAchievementFilter) {
        case 'Полученные':
          return a.achieved;
        case 'Не полученные':
          return !a.achieved && !a.hidden;
        case 'Скрытые':
          return a.hidden;
        case 'Свои':
          return a.source == 'custom';
        default:
          return true;
      }
    }).toList();
    return _card(
      t,
      Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Достижения',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Добавить своё достижение',
                  onPressed: () => _editCustomAchievement(t, game, null),
                  icon: Icon(Icons.add_circle_outline, color: t.accent),
                ),
                if (game.steamAppId != null)
                  OutlinedButton.icon(
                    onPressed: _achievementSyncing || _steamProfile == null
                        ? null
                        : () async {
                            await _syncAchievements(game);
                            if (mounted) setState(() => refresh++);
                          },
                    icon: _achievementSyncing
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.sync, size: 16),
                    label: Text(
                      _steamProfile == null
                          ? 'Подключи Steam'
                          : (_achievementSyncing
                                ? 'Синхронизация…'
                                : 'Синхронизировать'),
                    ),
                  ),
              ],
            ),
            Text(
              '\u041f\u043e\u043b\u0443\u0447\u0435\u043d\u043e $unlocked \u0438\u0437 \${achievements.length}',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            if (achievements.isNotEmpty) ...[
              const SizedBox(height: 9),
              LinearProgressIndicator(
                value: unlocked / achievements.length,
                minHeight: 5,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children:
                  [
                        '\u0412\u0441\u0435',
                        '\u041f\u043e\u043b\u0443\u0447\u0435\u043d\u043d\u044b\u0435',
                        '\u041d\u0435 \u043f\u043e\u043b\u0443\u0447\u0435\u043d\u043d\u044b\u0435',
                        '\u0421\u043a\u0440\u044b\u0442\u044b\u0435',
                        '\u0421\u0432\u043e\u0438',
                      ]
                      .map(
                        (f) => ChoiceChip(
                          label: Text(f),
                          selected: _gameAchievementFilter == f,
                          onSelected: (_) =>
                              setState(() => _gameAchievementFilter = f),
                        ),
                      )
                      .toList(),
            ),
            const SizedBox(height: 8),
            if (filtered.isEmpty)
              Text(
                '\u0412 \u044d\u0442\u043e\u0439 \u043a\u0430\u0442\u0435\u0433\u043e\u0440\u0438\u0438 \u043f\u043e\u043a\u0430 \u043d\u0438\u0447\u0435\u0433\u043e \u043d\u0435\u0442.',
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
            ...filtered.map(
              (a) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: a.iconUrl.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: Image.network(
                          a.iconUrl,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Icon(
                            a.achieved
                                ? Icons.emoji_events
                                : Icons.lock_outline,
                            color: t.muted,
                          ),
                        ),
                      )
                    : Icon(
                        a.achieved ? Icons.emoji_events : Icons.lock_outline,
                        color: a.achieved ? t.accent : t.muted,
                      ),
                title: Text(
                  a.hidden && !a.achieved ? 'Скрытое достижение' : a.title,
                  style: TextStyle(color: t.text, fontSize: 12),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  a.hidden && !a.achieved
                      ? 'Секретное достижение'
                      : (a.description.isEmpty
                            ? (a.source == 'steam' ? 'Steam' : 'Собственное')
                            : a.description),
                  style: TextStyle(color: t.muted, fontSize: 10),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (a.achieved)
                      Icon(Icons.check_circle, color: t.accent, size: 17),
                    if (a.source == 'custom')
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          if (v == 'edit')
                            await _editCustomAchievement(t, game, a);
                          if (v == 'delete' && a.id != null) {
                            await GameStore.instance.deleteAchievement(a.id!);
                            if (mounted) setState(() => refresh++);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Изменить')),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Удалить'),
                          ),
                        ],
                      ),
                  ],
                ),
                onTap: () => _showAchievementDetails(t, a),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAchievementDetails(RealmTheme t, RealmAchievement a) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          a.hidden && !a.achieved ? 'Скрытое достижение' : a.title,
          style: TextStyle(color: t.text),
        ),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (a.iconUrl.isNotEmpty)
                Center(
                  child: Image.network(
                    a.iconUrl,
                    width: 84,
                    height: 84,
                    errorBuilder: (_, __, ___) =>
                        Icon(Icons.emoji_events, size: 64, color: t.muted),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                a.hidden && !a.achieved
                    ? 'Описание скрыто до получения достижения.'
                    : (a.description.isEmpty
                          ? 'Описание отсутствует.'
                          : a.description),
                style: TextStyle(color: t.muted),
              ),
              const SizedBox(height: 10),
              Text(
                a.achieved ? 'Получено' : 'Ещё не получено',
                style: TextStyle(
                  color: a.achieved ? t.accent : t.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (a.unlockTime > 0)
                Text(
                  'Дата получения: ${DateTime.fromMillisecondsSinceEpoch(a.unlockTime * 1000).toLocal().toString().substring(0, 16)}',
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              if (a.rarity != null)
                Text(
                  'Редкость: ${a.rarity!.toStringAsFixed(1)}%',
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              Text(
                a.source == 'steam'
                    ? 'Источник: Steam'
                    : 'Собственное достижение',
                style: TextStyle(color: t.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Widget _gameSection(RealmTheme t, String title, String content) => _card(
    t,
    Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: t.text,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            content,
            style: TextStyle(color: t.muted, fontSize: 12, height: 1.55),
          ),
        ],
      ),
    ),
  );

  Widget _steamDetails(
    RealmTheme t,
    int appId,
  ) => FutureBuilder<SteamGameDetails>(
    future: SteamService.instance.gameDetails(appId),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return _card(
          t,
          const Padding(
            padding: EdgeInsets.all(18),
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return _card(
          t,
          Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                ThemeIcon(theme: t, name: 'warning', size: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '\u041d\u0435 \u0443\u0434\u0430\u043b\u043e\u0441\u044c \u0437\u0430\u0433\u0440\u0443\u0437\u0438\u0442\u044c \u0441\u0432\u0435\u0434\u0435\u043d\u0438\u044f Steam. \u041b\u043e\u043a\u0430\u043b\u044c\u043d\u0430\u044f \u0431\u0438\u0431\u043b\u0438\u043e\u0442\u0435\u043a\u0430 \u0438 \u0431\u0438\u043b\u0434\u044b \u0434\u043e\u0441\u0442\u0443\u043f\u043d\u044b.',
                    style: TextStyle(color: t.muted, fontSize: 12),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => refresh++),
                  child: const Text(
                    '\u041f\u043e\u0432\u0442\u043e\u0440\u0438\u0442\u044c',
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final details = snapshot.data!;
      final supported = <String>[
        if (details.platforms['windows'] == true) 'Windows',
        if (details.platforms['mac'] == true) 'macOS',
        if (details.platforms['linux'] == true) 'Linux',
      ];
      return _card(
        t,
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '\u041e\u0411 \u0418\u0413\u0420\u0415',
              style: TextStyle(color: t.accent, fontSize: 10, letterSpacing: 2),
            ),
            if (details.headerImage.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  details.headerImage,
                  width: double.infinity,
                  height: 230,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ],
            if (details.shortDescription.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                details.shortDescription,
                style: TextStyle(color: t.text, fontSize: 13, height: 1.5),
              ),
            ],
            const SizedBox(height: 14),
            if (details.genres.isNotEmpty) ...[
              Text(
                '\u0416\u0410\u041d\u0420\u042b',
                style: TextStyle(color: t.muted, fontSize: 9, letterSpacing: 1),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: details.genres.map((x) => _detailChip(t, x)).toList(),
              ),
              const SizedBox(height: 12),
            ],
            if (details.developers.isNotEmpty)
              _metadataLine(
                t,
                '\u0420\u0430\u0437\u0440\u0430\u0431\u043e\u0442\u0447\u0438\u043a',
                details.developers.join(', '),
              ),
            if (details.publishers.isNotEmpty)
              _metadataLine(
                t,
                '\u0418\u0437\u0434\u0430\u0442\u0435\u043b\u044c',
                details.publishers.join(', '),
              ),
            if (details.releaseDate.isNotEmpty)
              _metadataLine(
                t,
                '\u0414\u0430\u0442\u0430 \u0432\u044b\u0445\u043e\u0434\u0430',
                details.releaseDate,
              ),
            if (supported.isNotEmpty)
              _metadataLine(
                t,
                '\u041f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u044b',
                supported.join(' В· '),
              ),
            if (details.price.isNotEmpty)
              _metadataLine(
                t,
                '\u0426\u0435\u043d\u0430 \u0432 Steam',
                details.price,
              ),
            if (details.website.isNotEmpty)
              _metadataLine(t, '\u0421\u0430\u0439\u0442', details.website),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => launchUrl(
                  Uri.parse(details.storeUrl),
                  mode: LaunchMode.externalApplication,
                ),
                icon: ThemeIcon(theme: t, name: 'view', size: 16),
                label: const Text(
                  '\u041e\u0442\u043a\u0440\u044b\u0442\u044c \u0441\u0442\u0440\u0430\u043d\u0438\u0446\u0443 \u0432 Steam',
                ),
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _metadataLine(RealmTheme t, String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 115,
          child: Text(label, style: TextStyle(color: t.muted, fontSize: 11)),
        ),
        Expanded(
          child: Text(value, style: TextStyle(color: t.text, fontSize: 11)),
        ),
      ],
    ),
  );
  Widget _detailChip(RealmTheme t, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
    decoration: BoxDecoration(
      color: t.accent.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(label, style: TextStyle(color: t.accent, fontSize: 11)),
  );

  Future<void> _createBuild(Game game, RealmTheme t) =>
      _editBuild(game, t, null);

  Future<void> _editBuild(Game game, RealmTheme t, GameBuild? existing) async {
    final initialSchema = BuildEngine.byId(
      existing?.schemaId ?? BuildEngine.universal.id,
    );
    final savedValues = existing == null
        ? <String, String>{}
        : BuildEngine.decode(existing.data);
    final controllers = <String, TextEditingController>{};
    final statRows = <String, List<List<TextEditingController>>>{};
    for (final schema in BuildEngine.all) {
      for (final field in schema.fields) {
        controllers.putIfAbsent(
          field.key,
          () => TextEditingController(text: savedValues[field.key] ?? ''),
        );
      }
    }
    for (final schema in BuildEngine.all) {
      for (final field in schema.fields) {
        if (field.type == BuildFieldType.statList &&
            !statRows.containsKey(field.key)) {
          List<dynamic> decodedRows = [];
          try {
            final decoded = jsonDecode(savedValues[field.key] ?? '[]');
            if (decoded is List) decodedRows = decoded;
          } catch (_) {}
          final rows = decodedRows
              .map(
                (row) => <TextEditingController>[
                  TextEditingController(
                    text: row is Map ? (row['name']?.toString() ?? '') : '',
                  ),
                  TextEditingController(
                    text: row is Map ? (row['value']?.toString() ?? '') : '',
                  ),
                ],
              )
              .toList();
          if (rows.isEmpty)
            rows.add([TextEditingController(), TextEditingController()]);
          statRows[field.key] = rows;
        }
      }
    }
    var selectedSchema = initialSchema;
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            existing == null
                ? 'Новый билд · ${game.title}'
                : 'Редактировать · ${game.title}',
            style: TextStyle(color: t.text, fontSize: 18),
          ),
          content: SizedBox(
            width: 540,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedSchema.id,
                      decoration: const InputDecoration(
                        labelText: 'Шаблон билда',
                      ),
                      dropdownColor: t.surface,
                      items: BuildEngine.all
                          .map(
                            (schema) => DropdownMenuItem(
                              value: schema.id,
                              child: Text(schema.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(
                          () => selectedSchema = BuildEngine.byId(value),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        selectedSchema.description,
                        style: TextStyle(color: t.muted, fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ...selectedSchema.fields.map((field) {
                      if (field.type == BuildFieldType.statList) {
                        final rows = statRows[field.key]!;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                field.label,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Добавляй только те параметры, которые есть в этой игре.',
                                style: TextStyle(color: t.muted, fontSize: 11),
                              ),
                              const SizedBox(height: 9),
                              ...rows.asMap().entries.map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: TextFormField(
                                          controller: entry.value[0],
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'Название характеристики',
                                            filled: true,
                                            fillColor: t.panel.withValues(
                                              alpha: .55,
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 12,
                                                ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 2,
                                        child: TextFormField(
                                          controller: entry.value[1],
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: 'Значение',
                                            filled: true,
                                            fillColor: t.panel.withValues(
                                              alpha: .55,
                                            ),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 12,
                                                ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Удалить характеристику',
                                        onPressed: rows.length <= 1
                                            ? null
                                            : () => setDialogState(() {
                                                final removed = rows.removeAt(
                                                  entry.key,
                                                );
                                                for (final controller
                                                    in removed) {
                                                  controller.dispose();
                                                }
                                              }),
                                        icon: Icon(
                                          Icons.remove_circle_outline,
                                          color: t.muted,
                                          size: 19,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () => setDialogState(
                                    () => rows.add([
                                      TextEditingController(),
                                      TextEditingController(),
                                    ]),
                                  ),
                                  icon: Icon(
                                    Icons.add,
                                    color: t.accent,
                                    size: 17,
                                  ),
                                  label: Text(
                                    'Добавить характеристику',
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      final multiline =
                          field.type == BuildFieldType.multiline ||
                          field.type == BuildFieldType.tags;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 13),
                        child: TextFormField(
                          controller: controllers[field.key],
                          keyboardType: field.type == BuildFieldType.number
                              ? TextInputType.number
                              : TextInputType.text,
                          maxLines: multiline ? 3 : 1,
                          minLines: multiline ? 2 : 1,
                          style: TextStyle(color: t.text, fontSize: 13),
                          decoration: InputDecoration(
                            labelText: field.label,
                            hintText: field.hint,
                            alignLabelWithHint: multiline,
                            filled: true,
                            fillColor: t.panel.withValues(alpha: .55),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(
                                color: t.accent.withValues(alpha: .2),
                              ),
                            ),
                          ),
                          validator: field.required
                              ? (value) =>
                                    (value == null || value.trim().isEmpty)
                                    ? 'Обязательное поле'
                                    : null
                              : null,
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: Text(
                existing == null ? 'Сохранить билд' : 'Сохранить изменения',
              ),
            ),
          ],
        ),
      ),
    );

    if (saved == true && game.id != null) {
      final values = BuildEngine.emptyValues(selectedSchema);
      for (final field in selectedSchema.fields) {
        if (field.type == BuildFieldType.statList) {
          values[field.key] = jsonEncode(
            statRows[field.key]!
                .where((row) => row[0].text.trim().isNotEmpty)
                .map(
                  (row) => {
                    'name': row[0].text.trim(),
                    'value': row[1].text.trim(),
                  },
                )
                .toList(),
          );
        } else {
          values[field.key] = controllers[field.key]!.text.trim();
        }
      }
      if (BuildEngine.validate(selectedSchema, values).isEmpty) {
        final build = GameBuild(
          id: existing?.id,
          gameId: game.id!,
          title: values['name']!.isEmpty ? 'Без названия' : values['name']!,
          schemaId: selectedSchema.id,
          data: BuildEngine.encode(values),
          updatedAt: DateTime.now(),
        );
        if (existing == null) {
          await GameStore.instance.addBuild(build);
        } else {
          await GameStore.instance.updateBuild(build);
        }
        if (mounted) setState(() => refresh++);
      }
    }
    for (final controller in controllers.values) {
      controller.dispose();
    }
    for (final rows in statRows.values) {
      for (final row in rows) {
        for (final controller in row) {
          controller.dispose();
        }
      }
    }
  }

  Widget _settings(RealmTheme t) => SingleChildScrollView(
    padding: const EdgeInsets.all(30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ПЕРСОНАЛИЗАЦИЯ',
          style: TextStyle(color: t.accent, fontSize: 10, letterSpacing: 2),
        ),
        const SizedBox(height: 8),
        Text('Темы оформления', style: TextStyle(color: t.text, fontSize: 27)),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: RealmTheme.all
              .map(
                (x) => InkWell(
                  onTap: () => widget.onTheme(x),
                  child: Container(
                    width: 155,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: x.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: x.id == t.id
                            ? x.accent
                            : x.accent.withValues(alpha: .2),
                        width: x.id == t.id ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: x.bg,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Center(
                            child: ThemeIcon(
                              theme: x,
                              name: 'wishes',
                              size: 24,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          x.name,
                          style: TextStyle(
                            color: x.text,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 25),
        _steamCard(t),
        const SizedBox(height: 12),
        _card(
          t,
          Text(
            'Данные игр сохраняются локально. Облачная синхронизация будет добавлена отдельно.',
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
        ),
      ],
    ),
  );
  Widget _card(RealmTheme t, Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: t.accent.withValues(alpha: .17)),
    ),
    child: child,
  );
}
