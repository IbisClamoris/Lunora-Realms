import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'domain/build_engine.dart';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'integrations/steam_service.dart';
import 'integrations/build_ai_service.dart';

String _plainSteamDescription(String source) {
  var text = source
      .replaceAll(
        RegExp(
          r'<(script|style|video|audio)[^>]*>[\s\S]*?</\1>',
          caseSensitive: false,
        ),
        ' ',
      )
      .replaceAll(
        RegExp(r'<(br|/p|/div|/h[1-6]|/li|/tr)[^>]*>', caseSensitive: false),
        '\n',
      )
      .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '- ')
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'[ \t]+'), ' ')
      .replaceAll(RegExp(r' *\n *'), '\n')
      .trim();

  text = text.replaceAllMapped(
    RegExp(
      r'&(#x[0-9a-f]+|#\d+|amp|lt|gt|quot|apos|nbsp);',
      caseSensitive: false,
    ),
    (match) {
      final entity = match[1]!.toLowerCase();
      if (entity == 'amp') return '&';
      if (entity == 'lt') return '<';
      if (entity == 'gt') return '>';
      if (entity == 'quot') return '"';
      if (entity == 'apos') return "'";
      if (entity == 'nbsp') return ' ';
      try {
        final code = entity.startsWith('#x')
            ? int.parse(entity.substring(2), radix: 16)
            : int.parse(entity.substring(1));
        return String.fromCharCode(code);
      } catch (_) {
        return match[0]!;
      }
    },
  );

  return text.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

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
  final String id, name, decor, decorSecondary, decorThird, brandMark;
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
    this.decorThird,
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
      'assets/themes/botanical/decor/gerbarnaya-kompoziciya.svg',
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
      'assets/themes/lavender/decor/cvetochnaya-kompoziciya.svg',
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
      'assets/themes/midnight/decor/zvezdnaya-rossyp.svg',
      'assets/themes/midnight/decor/alhimicheskiy-ornament.svg',
    ),
    RealmTheme(
      'moonlight',
      'Moonlight',
      Color(0xFF202B34),
      Color(0xFF2A3741),
      Color(0xFF34434D),
      Color(0xFFA8C9DD),
      Color(0xFFF1F5F7),
      Color(0xFFB8C6CE),
      'assets/themes/moonlight/decor/vetochka-s-lunoy.svg',
      'assets/themes/moonlight/decor/sozvezdie.svg',
      'assets/themes/moonlight/decor/nebolshie-zvezdy.svg',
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
      'assets/themes/rose_garden/decor/cvetochnaya-kompoziciya.svg',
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
      'assets/themes/vintage_library/decor/bibliotechnaya-kompoziciya.svg',
      'assets/themes/vintage_library/decor/chernilnica-s-perom.svg',
    ),
  ];
  bool get dark => id == 'midnight' || id == 'moonlight';
}

class ThemeOrnaments extends StatelessWidget {
  final RealmTheme theme;
  const ThemeOrnaments({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    final t = theme;
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          right: -24,
          top: 72,
          child: IgnorePointer(
            child: Opacity(
              opacity: t.dark ? .32 : .19,
              child: SizedBox(
                width: 205,
                height: 190,
                child: SvgPicture.asset(
                  _themeBackgroundDetail(t, upper: true),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: -38,
          bottom: 12,
          child: IgnorePointer(
            child: Opacity(
              opacity: t.dark ? .25 : .14,
              child: SizedBox(
                width: 175,
                height: 155,
                child: SvgPicture.asset(
                  _themeBackgroundDetail(t, upper: false),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _themeTextureAsset(RealmTheme theme) {
  final file = switch (theme.id) {
    'botanical' => 'belaya-hlopkovaya-bumaga.png',
    'lavender' => 'svetlaya-lavandovaya-bumaga.png',
    'rose_garden' => 'rozovataya-bumaga.png',
    'vintage_library' => 'starinnaya-bumaga-s-voloknami.png',
    'moonlight' => 'lunno-kremovaya-bumaga.png',
    _ => 'temno-sinyaya-bumaga.png',
  };
  return 'assets/themes/${theme.id}/textures/$file';
}

String _themeArtworkAsset(RealmTheme theme) {
  final file = switch (theme.id) {
    'botanical' => 'gerbarnaya-kompoziciya.svg',
    'lavender' => 'buket-lavandy.svg',
    'rose_garden' => 'venok.svg',
    'vintage_library' => 'bibliotechnaya-kompoziciya.svg',
    'moonlight' => 'sozvezdie.svg',
    _ => 'alhimicheskiy-ornament.svg',
  };
  return 'assets/themes/${theme.id}/decor/$file';
}

String _themeBackgroundDetail(RealmTheme theme, {required bool upper}) {
  // Each theme gets its own recognizable signature artwork, not just a
  // recolored version of the same generic background ornament.
  final file = switch (theme.id) {
    'botanical' => upper ? 'gerbarnaya-kompoziciya.svg' : 'vetochka-olivy.svg',
    'lavender' => upper ? 'buket-lavandy.svg' : 'zasushennye-cvety.svg',
    'midnight' => upper ? 'alhimicheskiy-ornament.svg' : 'sozvezdie.svg',
    'moonlight' =>
      upper ? 'vetochka-s-lunoy.svg' : 'podvesnye-luny-dlya-kraya.svg',
    'rose_garden' => upper ? 'cvetochnaya-kompoziciya.svg' : 'roza.svg',
    _ => upper ? 'bibliotechnaya-kompoziciya.svg' : 'siluet-knizhnyh-polok.svg',
  };
  return 'assets/themes/${theme.id}/decor/$file';
}

String _themeDividerAsset(RealmTheme theme, {bool compact = false}) {
  final file = compact
      ? 'korotkiy-dlya-kartochek.svg'
      : switch (theme.id) {
          'botanical' => 's-vetochkami.svg',
          'lavender' => 's-malenkimi-cvetami.svg',
          'rose_garden' => 's-butonami-i-listyami.svg',
          'vintage_library' => 's-perom.svg',
          'moonlight' => 'lunnye-fazy.svg',
          _ => 'temnye-cvety-i-listya.svg',
        };
  return 'assets/themes/${theme.id}/dividers/$file';
}

String _themeFrameAsset(RealmTheme theme, {bool dialog = false}) =>
    'assets/themes/${theme.id}/frames/${dialog ? 'dialogovoe-okno.svg' : 'prostaya-kartochka.svg'}';

String _themeExtraAsset(RealmTheme theme) {
  final file = switch (theme.id) {
    'botanical' => 'pechat-gerbariya.svg',
    'lavender' => 'cvetochnaya-pechat.svg',
    'rose_garden' => 'rozetka.svg',
    'vintage_library' => 'surguchnaya-pechat.svg',
    'moonlight' => 'nebesnaya-pechat.svg',
    _ => 'misticheskaya-pechat.svg',
  };
  return 'assets/themes/${theme.id}/extras/$file';
}

Widget _themeDivider(
  RealmTheme theme, {
  double height = 30,
  double opacity = .65,
  double horizontalPadding = 4,
  bool? compact,
}) {
  final useCompact = compact ?? height <= 30;
  final effectiveHeight = useCompact
      ? (height < 36 ? 36.0 : height)
      : (height < 48 ? 48.0 : height);
  return SizedBox(
    height: effectiveHeight,
    width: double.infinity,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: Opacity(
        opacity: opacity * (theme.dark ? .72 : 1),
        child: SvgPicture.asset(
          _themeDividerAsset(theme, compact: useCompact),
          fit: BoxFit.contain,
          alignment: Alignment.center,
          errorBuilder: (_, _, _) => Divider(
            height: height,
            color: theme.accent.withValues(alpha: .25),
          ),
        ),
      ),
    ),
  );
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
  final String? iconUrl, headerUrl, executablePath;
  final bool isFavorite, isHidden;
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
    this.executablePath,
    this.isFavorite = false,
    this.isHidden = false,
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
    'executable_path': executablePath,
    'is_favorite': isFavorite ? 1 : 0,
    'is_hidden': isHidden ? 1 : 0,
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
    executablePath: m['executable_path'] as String?,
    isFavorite: (m['is_favorite'] as int? ?? 0) == 1,
    isHidden: (m['is_hidden'] as int? ?? 0) == 1,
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
  final int? parentBuildId;

  const GameBuild({
    this.id,
    required this.gameId,
    required this.title,
    required this.schemaId,
    required this.data,
    required this.updatedAt,
    this.parentBuildId,
  });

  factory GameBuild.fromMap(Map<String, Object?> m) => GameBuild(
    id: m['id'] as int,
    gameId: m['game_id'] as int,
    title: m['title'] as String,
    schemaId: m['schema_id'] as String,
    data: m['data'] as String,
    updatedAt: DateTime.parse(m['updated_at'] as String),
    parentBuildId: m['parent_build_id'] as int?,
  );
}

class DiaryEntry {
  final int? id;
  final int gameId;
  final int? characterId;
  final String title, content, attachments, category;
  final DateTime createdAt;
  const DiaryEntry({
    this.id,
    required this.gameId,
    this.characterId,
    required this.title,
    required this.content,
    required this.attachments,
    this.category = 'Событие',
    required this.createdAt,
  });
  factory DiaryEntry.fromMap(Map<String, Object?> m) => DiaryEntry(
    id: m['id'] as int?,
    gameId: m['game_id'] as int,
    characterId: m['character_id'] as int?,
    title: m['title'] as String,
    content: m['content'] as String,
    attachments: m['attachments'] as String? ?? '[]',
    category: m['category'] as String? ?? 'Событие',
    createdAt: DateTime.parse(m['created_at'] as String),
  );
}

class RealmAchievement {
  final int? id;
  final int gameId;
  final int? characterId, diaryEntryId;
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
    this.characterId,
    this.diaryEntryId,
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
    characterId: m['character_id'] as int?,
    diaryEntryId: m['diary_entry_id'] as int?,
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
      version: 15,
      onCreate: (d, v) async {
        await d.execute(
          'CREATE TABLE games(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,platform TEXT NOT NULL,status TEXT NOT NULL,genre TEXT NOT NULL,steam_app_id INTEGER,playtime_minutes INTEGER,icon_url TEXT,header_url TEXT,executable_path TEXT,is_favorite INTEGER NOT NULL DEFAULT 0,is_hidden INTEGER NOT NULL DEFAULT 0)',
        );
        await d.execute(
          'CREATE TABLE game_collections(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL UNIQUE,created_at TEXT NOT NULL)',
        );
        await d.execute(
          'CREATE TABLE game_collection_items(collection_id INTEGER NOT NULL,game_id INTEGER NOT NULL,PRIMARY KEY(collection_id,game_id),FOREIGN KEY(collection_id) REFERENCES game_collections(id) ON DELETE CASCADE,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)',
        );
        await d.execute(
          'CREATE TABLE builds(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,title TEXT NOT NULL,schema_id TEXT NOT NULL,data TEXT NOT NULL,updated_at TEXT NOT NULL,parent_build_id INTEGER,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(parent_build_id) REFERENCES builds(id) ON DELETE SET NULL)',
        );
        await d.execute(
          'CREATE INDEX idx_builds_parent_id ON builds(parent_build_id)',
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
          "CREATE TABLE diary_entries(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,character_id INTEGER,title TEXT NOT NULL,content TEXT NOT NULL,attachments TEXT NOT NULL DEFAULT '[]',category TEXT NOT NULL DEFAULT 'Событие',created_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE SET NULL)",
        );
        await d.execute(
          'CREATE INDEX idx_diary_created_at ON diary_entries(created_at DESC)',
        );
        await d.execute(
          "CREATE TABLE achievements(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,source TEXT NOT NULL,api_name TEXT,title TEXT NOT NULL,description TEXT NOT NULL DEFAULT '',icon_url TEXT NOT NULL DEFAULT '',achieved INTEGER NOT NULL DEFAULT 0,unlock_time INTEGER NOT NULL DEFAULT 0,rarity REAL,hidden INTEGER NOT NULL DEFAULT 0,character_id INTEGER,diary_entry_id INTEGER,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE SET NULL,FOREIGN KEY(diary_entry_id) REFERENCES diary_entries(id) ON DELETE SET NULL)",
        );
        await d.execute(
          'CREATE UNIQUE INDEX idx_achievements_steam_api ON achievements(game_id,api_name) WHERE api_name IS NOT NULL AND api_name != \'\'',
        );
        await d.execute(
          'CREATE INDEX idx_achievements_game ON achievements(game_id,achieved)',
        );
        await d.execute(
          'CREATE INDEX idx_achievements_character ON achievements(character_id)',
        );
        await d.execute(
          'CREATE INDEX idx_achievements_diary ON achievements(diary_entry_id)',
        );
        await d.execute(
          "CREATE TABLE play_sessions(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,duration_minutes INTEGER NOT NULL,played_at TEXT NOT NULL,note TEXT NOT NULL DEFAULT '',FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)",
        );
        await d.execute(
          'CREATE INDEX idx_play_sessions_date ON play_sessions(played_at DESC)',
        );
      },
      onUpgrade: (d, oldVersion, newVersion) async {
        if (oldVersion >= 6 && oldVersion < 14) {
          await d.execute(
            "ALTER TABLE diary_entries ADD COLUMN category TEXT NOT NULL DEFAULT 'Событие'",
          );
        }
        if (oldVersion < 13) {
          await d.execute(
            'ALTER TABLE builds ADD COLUMN parent_build_id INTEGER REFERENCES builds(id) ON DELETE SET NULL',
          );
          await d.execute(
            'CREATE INDEX idx_builds_parent_id ON builds(parent_build_id)',
          );
        }
        if (oldVersion < 12) {
          await d.execute(
            'CREATE TABLE game_collections(id INTEGER PRIMARY KEY AUTOINCREMENT,name TEXT NOT NULL UNIQUE,created_at TEXT NOT NULL)',
          );
          await d.execute(
            'CREATE TABLE game_collection_items(collection_id INTEGER NOT NULL,game_id INTEGER NOT NULL,PRIMARY KEY(collection_id,game_id),FOREIGN KEY(collection_id) REFERENCES game_collections(id) ON DELETE CASCADE,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE)',
          );
        }
        if (oldVersion < 11) {
          await d.execute(
            'ALTER TABLE games ADD COLUMN is_hidden INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (oldVersion < 10) {
          await d.execute('ALTER TABLE games ADD COLUMN executable_path TEXT');
          await d.execute(
            'ALTER TABLE games ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
          );
        }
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
            "CREATE TABLE diary_entries(id INTEGER PRIMARY KEY AUTOINCREMENT,game_id INTEGER NOT NULL,character_id INTEGER,title TEXT NOT NULL,content TEXT NOT NULL,attachments TEXT NOT NULL DEFAULT '[]',category TEXT NOT NULL DEFAULT 'Событие',created_at TEXT NOT NULL,FOREIGN KEY(game_id) REFERENCES games(id) ON DELETE CASCADE,FOREIGN KEY(character_id) REFERENCES characters(id) ON DELETE SET NULL)",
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
        if (oldVersion < 15) {
          await d.execute(
            'ALTER TABLE achievements ADD COLUMN character_id INTEGER REFERENCES characters(id) ON DELETE SET NULL',
          );
          await d.execute(
            'ALTER TABLE achievements ADD COLUMN diary_entry_id INTEGER REFERENCES diary_entries(id) ON DELETE SET NULL',
          );
          await d.execute(
            'CREATE INDEX idx_achievements_character ON achievements(character_id)',
          );
          await d.execute(
            'CREATE INDEX idx_achievements_diary ON achievements(diary_entry_id)',
          );
        }
      },
    );
    await db!.execute('PRAGMA foreign_keys = ON');
  }

  Future<List<Map<String, Object?>>> collections() async =>
      db!.query('game_collections', orderBy: 'name COLLATE NOCASE');

  Future<int> createCollection(String name) async => db!.insert(
    'game_collections',
    {'name': name.trim(), 'created_at': DateTime.now().toIso8601String()},
  );

  Future<void> deleteCollection(int id) async =>
      db!.delete('game_collections', where: 'id = ?', whereArgs: [id]);

  Future<void> setGameCollection(
    int gameId,
    int collectionId,
    bool included,
  ) async {
    if (included) {
      await db!.insert('game_collection_items', {
        'collection_id': collectionId,
        'game_id': gameId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    } else {
      await db!.delete(
        'game_collection_items',
        where: 'collection_id = ? AND game_id = ?',
        whereArgs: [collectionId, gameId],
      );
    }
  }

  Future<Map<int, Set<int>>> collectionMemberships() async {
    final rows = await db!.query('game_collection_items');
    final result = <int, Set<int>>{};
    for (final row in rows) {
      final gameId = row['game_id'] as int;
      result
          .putIfAbsent(gameId, () => <int>{})
          .add(row['collection_id'] as int);
    }
    return result;
  }

  Future<List<Game>> games({bool includeHidden = false}) async =>
      (await db!.query(
        'games',
        where: includeHidden ? null : 'is_hidden = 0',
        orderBy: 'id DESC',
      )).map(Game.fromMap).toList();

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

  Future<void> updateGame(Game g) async {
    if (g.id == null) throw ArgumentError('Для обновления игры нужен ID');
    await db!.update(
      'games',
      {
        'title': g.title,
        'platform': g.platform,
        'status': g.status,
        'genre': g.genre,
        'icon_url': g.iconUrl,
        'header_url': g.headerUrl,
      },
      where: 'id = ?',
      whereArgs: [g.id],
    );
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

  Future<void> updateFavorite(int id, bool favorite) async {
    await db!.update(
      'games',
      {'is_favorite': favorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> updateHidden(int id, bool hidden) async {
    await db!.update(
      'games',
      {'is_hidden': hidden ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteGame(int id) async {
    await db!.delete('games', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateExecutable(int id, String? path) async {
    await db!.update(
      'games',
      {'executable_path': path},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> syncSteamPlaytime(List<SteamGame> imported) async {
    return db!.transaction((txn) async {
      var updated = 0;
      for (final item in imported) {
        final existing = await txn.query(
          'games',
          columns: ['id'],
          where: 'steam_app_id = ?',
          whereArgs: [item.appId],
          limit: 1,
        );
        if (existing.isEmpty) continue;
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
        updated++;
      }
      return updated;
    });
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

  Future<({int added, int updated, int total})> syncSteamLibrary(
    List<SteamGame> imported,
  ) async {
    return db!.transaction((txn) async {
      var added = 0;
      var updated = 0;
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
          updated++;
        }
      }
      return (added: added, updated: updated, total: imported.length);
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

  Future<void> updatePlaySession(PlaySession session) async {
    await db!.update(
      'play_sessions',
      {
        'game_id': session.gameId,
        'duration_minutes': session.durationMinutes,
        'played_at': session.playedAt.toIso8601String(),
        'note': session.note,
      },
      where: 'id = ?',
      whereArgs: [session.id],
    );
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

  Future<int> addBuild(GameBuild build) async {
    return db!.insert('builds', {
      'game_id': build.gameId,
      'title': build.title,
      'schema_id': build.schemaId,
      'data': build.data,
      'updated_at': build.updatedAt.toIso8601String(),
      'parent_build_id': build.parentBuildId,
    });
  }

  Future<List<GameBuild>> buildVersions(GameBuild build) async {
    final rootId = build.parentBuildId ?? build.id;
    if (rootId == null) return [build];
    final rows = await db!.query(
      'builds',
      where: 'id = ? OR parent_build_id = ?',
      whereArgs: [rootId, rootId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(GameBuild.fromMap).toList();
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
        'parent_build_id': build.parentBuildId,
      },
      where: 'id = ?',
      whereArgs: [build.id],
    );
  }

  Future<int> deleteBuild(int id) async =>
      db!.delete('builds', where: 'id = ?', whereArgs: [id]);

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
      'category': entry.category,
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
      'character_id': item.characterId,
      'diary_entry_id': item.diaryEntryId,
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

  Future<Set<int>> characterIdsForBuild(int buildId) async {
    final rows = await db!.query(
      'character_builds',
      columns: ['character_id'],
      where: 'build_id = ?',
      whereArgs: [buildId],
    );
    return rows.map((row) => row['character_id'] as int).toSet();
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

class _RealmsTitleBar extends StatelessWidget {
  final RealmTheme theme;
  final String language;
  const _RealmsTitleBar({required this.theme, required this.language});

  static const MethodChannel _channel = MethodChannel(
    'lunora_realms/window_icon',
  );

  Future<void> _command(String command) async {
    if (!Platform.isWindows) return;
    try {
      await _channel.invokeMethod<void>(command);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isWindows) return const SizedBox.shrink();
    return Container(
      height: 42,
      decoration: BoxDecoration(
        color: theme.surface,
        border: Border(
          bottom: BorderSide(color: theme.accent.withValues(alpha: .22)),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => _command('startDrag'),
              onDoubleTap: () => _command('toggleMaximize'),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  Icon(Icons.nightlight_round, size: 17, color: theme.accent),
                  const SizedBox(width: 9),
                  Text(
                    'LUNORA REALMS',
                    style: TextStyle(
                      color: theme.text,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          _WindowControl(
            icon: Icons.remove_rounded,
            tooltip: _realmTr('Свернуть', language),
            color: theme.muted,
            onPressed: () => _command('minimize'),
          ),
          _WindowControl(
            icon: Icons.crop_square_rounded,
            tooltip: _realmTr('Развернуть или восстановить', language),
            color: theme.muted,
            onPressed: () => _command('toggleMaximize'),
          ),
          _WindowControl(
            icon: Icons.close_rounded,
            tooltip: _realmTr('Закрыть', language),
            color: theme.muted,
            hoverColor: const Color(0xFFE45B62),
            onPressed: () => _command('close'),
          ),
        ],
      ),
    );
  }
}

class _WindowControl extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color color;
  final Color? hoverColor;
  final VoidCallback onPressed;
  const _WindowControl({
    required this.icon,
    required this.tooltip,
    required this.color,
    required this.onPressed,
    this.hoverColor,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 46,
    height: 42,
    child: Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: (hoverColor ?? color).withValues(alpha: .18),
          onTap: onPressed,
          child: Center(child: Icon(icon, size: 17, color: color)),
        ),
      ),
    ),
  );
}


String _realmTr(String value, String language) {
  if (language != 'en') return value;
  const translations = <String, String>{
    'Steam синхронизирован: новых игр ': 'Steam synced: new games ',
    'Сначала добавь игры в библиотеку.': 'Add games to your library first.',
    'КОЛЛЕКЦИЯ ТРОФЕЕВ': 'ACHIEVEMENT COLLECTION',
    'Собирай игровые награды и отмечай собственные цели.': 'Collect in-game achievements and track your own goals.',
    'ВЫБРАННАЯ ИГРА': 'SELECTED GAME',
    'Подключи Steam в настройках, чтобы импортировать достижения.': 'Connect Steam in Settings to import achievements.',
    'Пока нет достижений': 'No achievements yet',
    'СОБСТВЕННЫЕ ДОСТИЖЕНИЯ': 'CUSTOM ACHIEVEMENTS',
    'ХРОНИКИ ПРИКЛЮЧЕНИЙ': 'ADVENTURE CHRONICLES',
    'События, заметки и воспоминания из игр.': 'Events, notes, and memories from your games.',
    'История пока не началась': 'Your story has not started yet',
    'Добавляй игровые события, заметки и скриншоты.': 'Add game events, notes, and screenshots.',
    'Выбрать персонажа': 'Select a character',
    'Персонажи не найдены': 'No characters found',
    'ВЛОЖЕНИЯ': 'ATTACHMENTS',
    'ЗАПИСЬ': 'ENTRY',
    'Изображение недоступно': 'Image unavailable',
    'В этой записи пока нет содержимого': 'This entry has no content yet',
    'Удалить запись?': 'Delete entry?',
    'ТВОИ ГЕРОИ': 'YOUR CHARACTERS',
    'Истории, характеристики и билды.': 'Stories, attributes, and builds.',
    'ОБРАЗ': 'APPEARANCE',
    'БИОГРАФИЯ': 'BIOGRAPHY',
    'СВЯЗАННЫЕ БИЛДЫ': 'LINKED BUILDS',
    'ХАРАКТЕРИСТИКИ ИЗ БИЛДА': 'BUILD ATTRIBUTES',
    'Пока нет привязанных билдов': 'No builds linked yet',
    'ХРОНИКА ПЕРСОНАЖА': 'CHARACTER CHRONICLE',
    'ЗАМЕТКИ': 'NOTES',
    'Твои миры': 'Your worlds',
    'Всё, что ты играешь, создаёшь и исследуешь.': 'Everything you play, create, and explore.',
    'Здесь начинается твоё приключение': 'Your adventure starts here',
    'Добавь первую игру, чтобы собрать свою игровую коллекцию.': 'Add your first game to start building your collection.',
    'ТВОЙ САМЫЙ ИГРАЕМЫЙ МИР': 'YOUR MOST-PLAYED WORLD',
    'ЕЩЁ В ТВОЕЙ КОЛЛЕКЦИИ': 'MORE IN YOUR COLLECTION',
    'Игровая библиотека, персонажи и истории прохождения.': 'Your game library, characters, and playthrough stories.',
    'Твоя библиотека': 'Your library',
    'Твои подборки': 'Your collections',
    'Собирай игры по настроению, жанру или планам на прохождение.': 'Group games by mood, genre, or your plans for what to play next.',
    'Пока нет подборок': 'No collections yet',
    'Создай первую и добавляй в неё любимые игры.': 'Create your first collection and add your favorite games.',
    'Твоя коллекция пока пуста': 'Your collection is empty',
    'Добавь игру вручную или подключи Steam.': 'Add a game manually or connect Steam.',
    'КОНСТРУКТОР СБОРОК': 'BUILD CREATOR',
    'Твои билды': 'Your builds',
    'Универсальные сборки для разных жанров и игровых систем.': 'Flexible builds for different genres and game systems.',
    'Здесь пока нет билдов': 'No builds yet',
    'Открой игру в библиотеке и создай первую сборку.': 'Open a game in your library and create your first build.',
    'По этим условиям билды не найдены.': 'No builds match these filters.',
    'Текущие данные будут заменены содержимым копии. Перед восстановлением будет создана страховочная копия текущей базы. После восстановления приложение нужно перезапустить.': 'Current data will be replaced with the contents of the backup. A safety copy of the current database will be created before restoration. Restart the app after the restore is complete.',

    'Выбрать игру': 'Select a game',
    'Подключи Groq API для автоматической сборки персонажей': 'Connect the Groq API to generate character builds automatically',

    'Описание скрыто до получения достижения.': 'Description is hidden until the achievement is unlocked.',
    'Описание отсутствует.': 'No description available.',
    'Дневник прохождения': 'Playthrough journal',

    'за всё время': 'All time',
    'Текущая история против такого же отрезка до первой записи': 'Current history compared with the same period before the first entry',
    'Ничего не найдено': 'Nothing found',
    'Создай героя и привяжи его к игре.': 'Create a character and link them to a game.',
    'Настроить': 'Configure',
    'Подключить': 'Connect',

    'Обзор': 'Overview',
    'Библиотека': 'Library',
    'Билды': 'Builds',
    'Персонажи': 'Characters',
    'Дневник': 'Journal',
    'Достижения': 'Achievements',
    'Статистика': 'Statistics',
    'Настройки': 'Settings',
    'ТВОЁ ИГРОВОЕ ПРОСТРАНСТВО': 'YOUR GAMING SPACE',
    'Локальный режим': 'Local mode',
    'Темы': 'Themes',
    'Сборки персонажей и планы прокачки.': 'Character builds and progression plans.',
    'Герои и их игровые истории.': 'Heroes and their stories.',
    'Заметки и хроники прохождения.': 'Notes and playthrough chronicles.',
    'Трофеи из твоих игр.': 'Achievements from your games.',
    'Игровое время и статистика.': 'Playtime and statistics.',
    'Все шаблоны': 'All templates',
    'Добавлены недавно': 'Recently added',
    'Все статусы': 'All statuses',
    'Средний': 'Medium',
    'Компактный': 'Compact',
    'Крупный': 'Large',
    'Все': 'All',
    'Все платформы': 'All platforms',
    'Все подборки': 'All collections',
    'По названию': 'By name',
    'Время в Steam': 'Steam playtime',
    'По статусу': 'By status',
    'По жанру': 'By genre',
    'Нет игр': 'No games',
    'Нет данных для сравнения': 'No data to compare',
    'Новая активность': 'New activity',
    'ТВОЯ ИГРОВАЯ ЛЕТОПИСЬ': 'YOUR GAMING CHRONICLE',
    'Заполнить жанры Steam': 'Fill in Steam genres',
    'Записать сессию': 'Log a session',
    'Обзор библиотеки и твоего игрового времени': 'An overview of your library and playtime',
    'ИГР В БИБЛИОТЕКЕ': 'GAMES IN LIBRARY',
    'ЗАВЕРШЕНО': 'COMPLETED',
    'ВРЕМЯ В STEAM': 'STEAM PLAYTIME',
    'ЗАПИСАНО СЕССИЙ': 'SESSIONS LOGGED',
    'Динамика игрового времени': 'Playtime trends',
    '7 дней': '7 days',
    '30 дней': '30 days',
    'Всё время': 'All time',
    'Сравнение с предыдущим периодом': 'Compared with the previous period',
    'ТЕКУЩИЙ ПЕРИОД': 'CURRENT PERIOD',
    'ПРЕДЫДУЩИЙ': 'PREVIOUS',
    'Статусы': 'Statuses',
    'Жанры': 'Genres',
    'Загрузка жанров': 'Loading genres',
    'Загрузить жанры Steam': 'Load Steam genres',
    'Последние игровые сессии': 'Recent play sessions',
    'Пока нет записей. Добавляй сессии вручную, чтобы отслеживать активность по дням.': 'No sessions yet. Add sessions manually to track your daily activity.',
    'Удалить запись': 'Delete entry',
    'ПЕРСОНАЛИЗАЦИЯ': 'PERSONALIZATION',
    'Свернуть': 'Minimize',
    'Развернуть или восстановить': 'Maximize or restore',
    'Закрыть': 'Close',
    'Все доступные жанры уже заполнены.': 'All available genres are already filled in.',
    'Событие': 'Event',
    'Хронология игры': 'Game timeline',
    'Дневник, достижения, игровые сессии и версии билдов': 'Journal, achievements, play sessions, and build versions',
    'Здесь появятся важные события прохождения.': 'Important playthrough events will appear here.',
    'Steam не подтвердил запуск игры.': 'Steam did not confirm that the game launched.',
    'Играть': 'Play',
    'Страница Steam': 'Steam page',
    'Время игры не синхронизировано': 'Playtime not synced',
    'Записей пока нет.': 'No entries yet.',
    'Игровые сессии пока не записаны.': 'No play sessions have been logged yet.',
    'Сборки игры': 'Game builds',
    'Новый билд': 'New build',
    'Пока нет сборок для этой игры': 'No builds for this game yet',
    'Создай первую и сохрани характеристики, экипировку и тактику.': 'Create your first build and save attributes, equipment, and tactics.',
    'Редактировать билд': 'Edit build',
    'Галерея': 'Gallery',
    'Здесь будут скриншоты и памятные моменты из этой игры.': 'Screenshots and memorable moments from this game will appear here.',
    'Добавить персонажа': 'Add character',
    'В этой игре пока нет персонажей. Создай первого героя, чтобы вести его историю.': 'There are no characters for this game yet. Create your first hero to follow their story.',
    'Добавить своё достижение': 'Add custom achievement',
    'Подключи Steam': 'Connect Steam',
    'Найти достижение…': 'Find an achievement…',
    'Скрытое достижение': 'Hidden achievement',
    'Секретное достижение': 'Secret achievement',
    'Собственное': 'Custom',
    'Ещё не получено': 'Not yet unlocked',
    'Источник: Steam': 'Source: Steam',
    'Собственное достижение': 'Custom achievement',
    'Полное описание': 'Full description',
    'Пока не заполнено': 'Not filled in yet',
    'Прогресс прокачки': 'Progression progress',
    'ПРОФИЛЬ СБОРКИ': 'BUILD PROFILE',
    'Версии': 'Versions',
    'Создать версию': 'Create version',
    'Экспорт': 'Export',
    'Новая версия билда': 'New build version',
    'Название версии': 'Version name',
    'Версии билда': 'Build versions',
    'Удалить ключ': 'Delete key',
    'План от ИИ': 'AI-generated plan',
    'Билд составлен. Проверь детали и сохрани его.': 'Build created. Review the details and save it.',
    'Текущий план': 'Current plan',
    'Начальный этап': 'Starting stage',
    'Редактирование билда': 'Edit build',
    'ОСНОВА СБОРКИ': 'BUILD BASICS',
    'Шаблон билда': 'Build template',
    'УМНЫЙ ПОМОЩНИК': 'SMART ASSISTANT',
    'ПАРАМЕТРЫ БИЛДА': 'BUILD PARAMETERS',
    'Этап завершён': 'Stage completed',
    'Выше': 'Move up',
    'Добавить этап': 'Add stage',
    'Характеристика': 'Attribute',
    'Значение': 'Value',
    'Добавить параметр': 'Add attribute',
    'ОБЯЗАТЕЛЬНО': 'REQUIRED',
    'Обязательное поле': 'Required field',
    'Сохранить билд': 'Save build',
    'Сохранить изменения': 'Save changes',
    'Без названия': 'Untitled',
    'Восстановить Lunora Realms?': 'Restore Lunora Realms?',
    'Восстановить': 'Restore',
    'Это не полная резервная копия Lunora Realms': 'This is not a full Lunora Realms backup',
    'Версия резервной копии не поддерживается': 'Backup version is not supported',
    'Резервная копия содержит повреждённую базу данных': 'The backup contains a corrupted database',
    'Резервные копии': 'Backups',
    'Создать копию': 'Create backup',
    'За выбранный период пока нет записанных сессий.': 'No sessions have been logged for the selected period yet.',
    'Общее время в Steam': 'Total Steam playtime',
    'Steam пока не передал данные о времени.': 'Steam has not provided playtime data yet.',
    'Открыть запись  ›': 'Open entry  ›',
    'Сначала добавь игру в библиотеку.': 'Add a game to your library first.',
    'Запись и её вложения будут удалены из дневника.': 'The entry and its attachments will be deleted from the journal.',
    'Для выбранной игры пока нет билдов.': 'There are no builds for the selected game yet.',
    'От первой сохранённой версии до последней': 'From the first saved version to the latest',
    'В этой версии нет сохранённых характеристик.': 'This version has no saved attributes.',
    'Записей, связанных с этим персонажем, пока нет. ': 'There are no entries linked to this character yet.',
    'Записей, связанных с этим персонажем, пока нет. Назначай героя в дневнике игры, чтобы собирать его историю здесь.': 'There are no entries linked to this character yet. Assign the character in a game journal to build their story here.',
    'Удалить персонажа?': 'Delete character?',
    'Удалить выбранные игры?': 'Delete selected games?',
    'Подборка с таким названием уже существует.': 'A collection with this name already exists.',
    'Подборки игры': 'Game collections',
    'Подборок пока нет. Создай первую, чтобы распределять игры по своим спискам.': 'There are no collections yet. Create one to organize your games into lists.',
    'Удалить игру навсегда?': 'Delete game permanently?',
    'Groq для генерации билдов': 'Groq build generation',
    'Ключ хранится локально. Не отправляй через генератор личные данные. Для публичного релиза понадобится серверный прокси.': 'The key is stored locally. Do not send personal data through the generator. A server proxy will be required for a public release.',
    'ПЕРСОНАЖИ': 'CHARACTERS',
    'Свяжи билд с персонажами этой игры. Один билд можно назначить нескольким персонажам.': 'Link this build to characters in the game. One build can be assigned to multiple characters.',
    'Для этой игры пока нет персонажей.': 'There are no characters for this game yet.',
    'Разбей развитие билда на понятные шаги. Этапы можно переставлять и дополнять.': 'Break build progression into clear steps. You can reorder and expand stages.',
    'Добавляй только те параметры, которые действительно есть в этой игре.': 'Only add attributes that actually exist in this game.',
    'Данные восстановлены. Перезапустите Lunora Realms, чтобы обновить все разделы.': 'Data restored. Restart Lunora Realms to refresh all sections.',
    'Полная копия библиотеки, персонажей, билдов, дневника, достижений, вложений и настроек. Данные Steam для входа не включаются.': 'A full backup of your library, characters, builds, journal, achievements, attachments, and settings. Steam sign-in data is not included.',
  };
  const extraTranslations = <String, String>{
    'Новая игровая сессия': 'New play session',
    'Игра': 'Game',
    'Длительность, минут': 'Duration, minutes',
    'Заметка (необязательно)': 'Note (optional)',
    'Поиск по названию': 'Search by title',
    'Название': 'Name',
    'Укажи название': 'Enter a name',
    'Запись дневника': 'Journal entry',
    'Заголовок': 'Title',
    'Укажи заголовок': 'Enter a title',
    'Поиск по имени, роли или описанию': 'Search by name, role, or description',
    'Очистить поиск': 'Clear search',
    'Имя': 'Name',
    'Связанная игра': 'Linked game',
    'ПОРТРЕТ ПЕРСОНАЖА': 'CHARACTER PORTRAIT',
    'Изображение ещё не выбрано': 'No image selected yet',
    'ПРИВЯЗАННЫЕ БИЛДЫ': 'LINKED BUILDS',
    'Внешность / описание образа': 'Appearance / character description',
    'Биография и история': 'Biography and story',
    'Заметки': 'Notes',
    'Управление подборкой': 'Manage collection',
    'Сортировка': 'Sort by',
    'Статус': 'Status',
    'Размер карточек': 'Card size',
    'Новая подборка': 'New collection',
    'Название подборки': 'Collection name',
    'Например, Сейчас прохожу': 'e.g. Currently playing',
    'Удалить подборку?': 'Delete collection?',
    'Новая': 'New',
    'Подборки игры': 'Game collections',
    'Удалить игру навсегда?': 'Delete game permanently?',
    'Редактировать игру': 'Edit game',
    'Добавить игру': 'Add game',
    'Не начато': 'Not started',
    'Играю': 'Playing',
    'Пройдена': 'Completed',
    'На паузе': 'On hold',
    'Заброшена': 'Abandoned',
    'Игровая активность': 'Gameplay activity',
    'Сохранена версия билда': 'Build version saved',
    'Ключ API Groq': 'Groq API key',
    'обновлено': 'updated',
    'всего получено': 'total received',
    'Время ожидания авторизации истекло. Попробуй подключить Steam ещё раз.': 'Steam sign-in timed out. Please try connecting again.',
    'Не удалось открыть страницу авторизации Steam.': 'Could not open the Steam sign-in page.',
    'Steam подключён, но профиль не загрузился.': 'Steam is connected, but the profile could not be loaded.',
    'Steam вернул пустую библиотеку. Проверь настройки приватности раздела «Сведения об играх» и повтори синхронизацию.': 'Steam returned an empty library. Check the privacy settings for Game Details and sync again.',
    'Steam не подтвердил запуск игры.': 'Steam did not confirm that the game launched.',
    'Не удалось прочитать файл': 'Could not read the file.',
    'Неподдерживаемый формат билда': 'Unsupported build format.',
    'Отсутствует название билда': 'The build has no title.',
    'Groq не вернул ответ модели. Попробуй ещё раз.': 'Groq did not return a model response. Please try again.',
    'ИИ не вернул содержимое билда. Попробуй ещё раз.': 'The AI did not return build content. Please try again.',
    'ИИ вернул ответ в неожиданном формате.': 'The AI returned an unexpected response format.',
    'ЗАКРЫТЬ': 'CLOSE',
    'Повторить проверку': 'Retry connection',
    'Ключ уже сохранён. Введи новый, чтобы заменить его.': 'A key is already saved. Enter a new one to replace it.',
    'Добавь свой API-ключ Groq. Он будет храниться в защищённом хранилище устройства.': 'Add your Groq API key. It will be stored in the device secure storage.',
    'Ключ хранится локально. Не отправляй через генератор личные данные. Для публичного релиза понадобится серверный прокси.': 'The key is stored locally. Do not send personal data through the generator. A server proxy will be required for a public release.',
    'Не удалось запустить игру: ': 'Could not launch the game: ',
    'Не удалось составить билд: ': 'Could not generate the build: ',
    'Не удалось связаться с Steam backend: ': 'Could not connect to the Steam backend: ',
    'Поиск игровых источников вернул HTTP ': 'Game source search returned HTTP ',
    'Ошибка Groq API (': 'Groq API error (',
    'Новая версия билда': 'New build version',
    'Версии билда': 'Build versions',
  };
  const remainingTranslations = <String, String>{
    'Темы': 'Themes',
    'Удалить запись': 'Delete entry',
    'Новая': 'New',
    'Получено достижение': 'Achievement unlocked',
    'Игровая активность': 'Gameplay activity',
    'Сохранена версия билда': 'Build version saved',
    'Скриншот': 'Screenshot',
    'Название этапа, например: Раннее развитие': 'Stage name, e.g. Early game',
    'Удалить этап': 'Delete stage',
    'Уровни, характеристики, навыки, предметы и цели этого этапа': 'Levels, attributes, skills, items, and goals for this stage',
    'Удалить характеристику': 'Delete attribute',
    'Без названия': 'Untitled',
    'Сохранить резервную копию Lunora Realms': 'Save Lunora Realms backup',
    'Данные восстановлены. Перезапустите Lunora Realms, чтобы обновить все разделы.': 'Data restored. Restart Lunora Realms to refresh all sections.',
    'Отмена': 'Cancel',
    'Сохранить': 'Save',
    'Своё достижение': 'Custom achievement',
    'Изменить': 'Edit',
    'Удалить': 'Delete',
    'Описание': 'Description',
    'Связанный персонаж': 'Linked character',
    'Без персонажа': 'No character',
    'Без записи дневника': 'No journal entry',
    'Уже получено': 'Already unlocked',
    'Новая запись': 'New entry',
    'Поиск по имени или роли': 'Search by name or role',
    'Персонаж (необязательно)': 'Character (optional)',
    'Тип записи': 'Entry type',
    'Дата события': 'Event date',
    'Что произошло?': 'What happened?',
    'Скриншоты': 'Screenshots',
    'Файлы': 'Files',
    'Ссылка': 'Link',
    'Добавить ссылку': 'Add link',
    'Редактировать': 'Edit',
    'Готово': 'Done',
    'Добавить': 'Add',
    'Укажи имя': 'Enter a name',
    'Класс / роль / происхождение': 'Class / role / background',
    'Выбрать изображение': 'Choose image',
    'Убрать изображение': 'Remove image',
    'Выбрать версию': 'Select version',
    'Отвязать билд': 'Unlink build',
    'Привязать билд': 'Link build',
    'Открыть игру': 'Open game',
    'Привязать': 'Link',
    'Открыть мир': 'Open world',
    'Игры': 'Games',
    'Подборки': 'Collections',
    'Выбрать все': 'Select all',
    'В избранное': 'Add to favorites',
    'Убрать из избранного': 'Remove from favorites',
    'Только избранное': 'Favorites only',
    'Удалить подборку': 'Delete collection',
    'Сбросить фильтры': 'Reset filters',
    'Создать': 'Create',
    'Создать подборку': 'Create collection',
    'Синхронизировать': 'Sync',
    'Управление игрой': 'Manage game',
    'Добавить в подборки': 'Add to collections',
    'Убрать в архив': 'Move to archive',
    'Вернуть в библиотеку': 'Return to library',
    'Удалить навсегда': 'Delete permanently',
    'Настроить запуск игры': 'Configure game launch',
    'Убрать EXE-файл': 'Remove EXE file',
    'Запустить игру': 'Launch game',
    'Название игры': 'Game title',
    'Жанр': 'Genre',
    'Обложка не выбрана': 'No cover selected',
    'Обложка Steam': 'Steam cover',
    'Выбрать': 'Choose',
    'Сбросить обложку': 'Reset cover',
    'Магазин / платформа': 'Store / platform',
    'Поиск по билду или игре': 'Search builds or games',
    'Тип сборки': 'Build type',
    'Перейти в библиотеку': 'Go to library',
    'Универсальный': 'Universal',
    'Подходит для любой игры': 'Suitable for any game',
    'Название билда': 'Build name',
    'Например, Странник': 'e.g. Wanderer',
    'Роль / архетип': 'Role / archetype',
    'Танк, маг, скрытный стиль, поддержка…': 'Tank, mage, stealth, support…',
    'Уровень / прогрессия': 'Level / progression',
    'Уровень, этап игры, порядок развития…': 'Level, game stage, progression order…',
    'Характеристики': 'Attributes',
    'Добавь нужные характеристики и их значения': 'Add the relevant attributes and their values',
    'Снаряжение / комплект': 'Equipment / loadout',
    'Оружие, броня, предметы, модификации…': 'Weapons, armor, items, modifications…',
    'Навыки / способности': 'Skills / abilities',
    'Умения, перки, таланты, заклинания…': 'Skills, perks, talents, spells…',
    'Стиль игры / тактика': 'Playstyle / tactics',
    'Ротация, тактика боя, сильные стороны…': 'Rotation, combat tactics, strengths…',
    'Дополнительные детали и ссылки…': 'Additional details and links…',
    'Класс, характеристики, навыки, экипировка и спутники': 'Class, attributes, skills, equipment, and companions',
    'Название сборки': 'Build title',
    'Класс / происхождение': 'Class / origin',
    'Класс, раса, происхождение': 'Class, race, origin',
    'Роль и специализация': 'Role and specialization',
    'Урон, танк, поддержка, гибрид': 'Damage, tank, support, hybrid',
    'Навыки и таланты': 'Skills and talents',
    'Навыки, перки, заклинания': 'Skills, perks, spells',
    'Экипировка': 'Equipment',
    'Оружие, броня, аксессуары': 'Weapons, armor, accessories',
    'Спутники': 'Companions',
    'Группа, роли спутников и их снаряжение': 'Party, companion roles, and their equipment',
    'Прокачка по этапам': 'Progression by stages',
    'Порядок развития персонажа': 'Character progression order',
    'Квесты, альтернативы, ссылки': 'Quests, alternatives, links',
    'Статы, оружие, скейлинг, талисманы и тактика боссов': 'Stats, weapons, scaling, talismans, and boss tactics',
    'Уровень и лимит': 'Level and cap',
    'Текущий уровень и целевой лимит': 'Current level and target cap',
    'Оружие и скейлинг': 'Weapons and scaling',
    'Основное и дополнительное оружие, улучшение': 'Primary and secondary weapons, upgrades',
    'Броня и нагрузка': 'Armor and equip load',
    'Комплект брони, вес и порог переката': 'Armor set, weight, and roll threshold',
    'Талисманы / кольца': 'Talismans / rings',
    'Пассивные бонусы и альтернативы': 'Passive bonuses and alternatives',
    'Магия и способности': 'Magic and abilities',
    'Заклинания, пепел войны, умения': 'Spells, Ashes of War, abilities',
    'Тактика и боссы': 'Tactics and bosses',
    'Стиль боя, уязвимости и сложные противники': 'Combat style, weaknesses, and challenging enemies',
    'Маршрут получения предметов и прочее': 'Item acquisition route and other notes',
    'Шутер': 'Shooter',
    'Оружие, модули, перки, класс и тактика': 'Weapons, attachments, perks, class, and tactics',
    'Класс / оператор': 'Class / operator',
    'Персонаж или роль': 'Character or role',
    'Основное оружие': 'Primary weapon',
    'Модель, обвесы и модификации': 'Model, attachments, and modifications',
    'Дополнительное оружие': 'Secondary weapon',
    'Пистолет, вторичное оружие, гаджеты': 'Pistol, secondary weapon, gadgets',
    'Снаряжение': 'Gear',
    'Гранаты, броня, гаджеты': 'Grenades, armor, gadgets',
    'Перки и навыки': 'Perks and skills',
    'Пассивные бонусы и способности': 'Passive bonuses and abilities',
    'Тактика': 'Tactics',
    'Дистанция, позиционирование, роль в команде': 'Range, positioning, team role',
    'Карты, режимы, альтернативы': 'Maps, modes, alternatives',
    'Стратегия': 'Strategy',
    'Фракция, экономика, развитие и военная тактика': 'Faction, economy, development, and military tactics',
    'Название стратегии': 'Strategy name',
    'Название плана': 'Plan name',
    'Фракция / цивилизация': 'Faction / civilization',
    'Выбранная сторона': 'Selected side',
    'Режим и условия': 'Mode and conditions',
    'Карта, сложность, правила': 'Map, difficulty, rules',
    'Стартовый порядок': 'Opening order',
    'Первые ходы и приоритеты': 'Opening moves and priorities',
    'Экономика': 'Economy',
    'Ресурсы, производство, торговля': 'Resources, production, trade',
    'Исследования и развитие': 'Research and development',
    'Технологии, постройки, апгрейды': 'Technology, buildings, upgrades',
    'Армия и состав': 'Army and composition',
    'Юниты, состав войск и улучшения': 'Units, army composition, and upgrades',
    'Тактика и условия победы': 'Tactics and victory conditions',
    'План действий и ключевые цели': 'Action plan and key objectives',
    'Контрмеры, альтернативные планы': 'Countermeasures, alternative plans',
    'Выживание': 'Survival',
    'Инструменты, ресурсы, база, крафт и исследование': 'Tools, resources, base, crafting, and exploration',
    'Персонаж / особенности': 'Character / traits',
    'Класс, навыки, стартовые бонусы': 'Class, skills, starting bonuses',
    'Инструменты и оружие': 'Tools and weapons',
    'Основные инструменты и средства защиты': 'Essential tools and protection',
    'Ресурсы и припасы': 'Resources and supplies',
    'Еда, вода, материалы, медикаменты': 'Food, water, materials, medicine',
    'База и производство': 'Base and production',
    'Место, планировка, станции крафта': 'Location, layout, crafting stations',
    'Крафт и улучшения': 'Crafting and upgrades',
    'Рецепты и приоритеты': 'Recipes and priorities',
    'Исследование мира': 'World exploration',
    'Маршруты, биомы, опасности': 'Routes, biomes, dangers',
    'План развития': 'Progression plan',
    'Цели на раннем, среднем и позднем этапах': 'Goals for early, mid, and late game',
    'Координаты, рецепты, полезные ссылки': 'Coordinates, recipes, useful links',
    'Русский': 'Russian',
    "КОЛЛЕКЦИЯ ТРОФЕЕВ": "ACHIEVEMENT COLLECTION",
    "Собирай игровые награды и отмечай собственные цели.": "Collect in-game rewards and track your own goals.",
    "ВЫБРАННАЯ ИГРА": "SELECTED GAME",
    "Подключи Steam в настройках, чтобы импортировать достижения.": "Connect Steam in Settings to import achievements.",
    "Пока нет достижений": "No achievements yet",
    "СОБСТВЕННЫЕ ДОСТИЖЕНИЯ": "CUSTOM ACHIEVEMENTS",
    "ХРОНИКИ ПРИКЛЮЧЕНИЙ": "ADVENTURE CHRONICLES",
    "Дневник прохождения": "Playthrough journal",
    "События, заметки и воспоминания из игр.": "Events, notes, and memories from your games.",
    "История пока не началась": "Your story has not started yet",
    "Добавляй игровые события, заметки и скриншоты.": "Add game events, notes, and screenshots.",
    "Выбрать персонажа": "Select character",
    "Персонажи не найдены": "No characters found",
    "ВЛОЖЕНИЯ": "ATTACHMENTS",
    "ЗАПИСЬ": "ENTRY",
    "Изображение недоступно": "Image unavailable",
    "В этой записи пока нет содержимого": "This entry is empty for now",
    "Удалить запись?": "Delete entry?",
    "Запись и её вложения будут удалены из дневника.": "The entry and its attachments will be deleted from the journal.",
    "ТВОИ ГЕРОИ": "YOUR CHARACTERS",
    "Истории, характеристики и билды.": "Stories, attributes, and builds.",
    "ОБРАЗ": "APPEARANCE",
    "БИОГРАФИЯ": "BIOGRAPHY",
    "СВЯЗАННЫЕ БИЛДЫ": "LINKED BUILDS",
    "ХАРАКТЕРИСТИКИ ИЗ БИЛДА": "BUILD ATTRIBUTES",
    "Пока нет привязанных билдов": "No linked builds yet",
    "ХРОНИКА ПЕРСОНАЖА": "CHARACTER CHRONICLE",
    "ЗАМЕТКИ": "NOTES",
    "Твои миры": "YOUR WORLDS",
    "Всё, что ты играешь, создаёшь и исследуешь.": "Everything you play, create, and explore.",
    "Здесь начинается твоё приключение": "Your adventure starts here",
    "Добавь первую игру, чтобы собрать свою игровую коллекцию.": "Add your first game to start building your collection.",
    "ТВОЙ САМЫЙ ИГРАЕМЫЙ МИР": "YOUR MOST-PLAYED WORLD",
    "ЕЩЁ В ТВОЕЙ КОЛЛЕКЦИИ": "MORE IN YOUR COLLECTION",
    "Игровая библиотека, персонажи и истории прохождения.": "Your game library, characters, and playthrough stories.",
    "Твоя библиотека": "Your library",
    "Твои подборки": "Your collections",
    "Собирай игры по настроению, жанру или планам на прохождение.": "Group games by mood, genre, or playthrough plans.",
    "Пока нет подборок": "No collections yet",
    "Создай первую и добавляй в неё любимые игры.": "Create your first collection and add your favorite games.",
    "Твоя коллекция пока пуста": "Your collection is empty",
    "Добавь игру вручную или подключи Steam.": "Add a game manually or connect Steam.",
    "КОНСТРУКТОР СБОРОК": "BUILD BUILDER",
    "Твои билды": "Your builds",
    "Универсальные сборки для разных жанров и игровых систем.": "Versatile builds for different genres and game systems.",
    "Здесь пока нет билдов": "No builds yet",
    "Открой игру в библиотеке и создай первую сборку.": "Open a game in your library and create your first build.",
    "По этим условиям билды не найдены.": "No builds match these filters.",
    "Хронология игры": "Game timeline",
    "Дневник, достижения, игровые сессии и версии билдов": "Journal, achievements, play sessions, and build versions",
    "Здесь появятся важные события прохождения.": "Important playthrough events will appear here.",
    "Сборки игры": "Game builds",
    "Пока нет сборок для этой игры": "No builds for this game yet",
    "Создай первую и сохрани характеристики, экипировку и тактику.": "Create your first build and save attributes, equipment, and tactics.",
    "Галерея": "Gallery",
    "Здесь будут скриншоты и памятные моменты из этой игры.": "Screenshots and memorable moments from this game will appear here.",
    "Полное описание": "Full description",
    "Прогресс прокачки": "Progression progress",
    "ОСНОВА СБОРКИ": "BUILD BASICS",
    "УМНЫЙ ПОМОЩНИК": "SMART ASSISTANT",
    "ПАРАМЕТРЫ БИЛДА": "BUILD PARAMETERS",
    "Этап завершён": "Stage completed",
    "Выше": "Move up",
    "Добавить этап": "Add stage",
    "Добавляй только те параметры, которые действительно есть в этой игре.": "Only add attributes that actually exist in this game.",
    "Добавить параметр": "Add attribute",
    "ОБЯЗАТЕЛЬНО": "REQUIRED",
    "Резервные копии": "Backups",
    "Выбрать игру": "Select game",
    "Ничего не найдено": "Nothing found",
    "Сначала добавь игры в библиотеку.": "Add games to your library first.",
    "Текущие данные будут заменены содержимым копии. Перед восстановлением будет создана страховочная копия текущей базы. После восстановления приложение нужно перезапустить.": "Current data will be replaced with the backup contents. A safety backup of the current database will be created first. Restart the app after restoring.",

    'Новый этап': 'New stage',
    'Выбрать резервную копию Lunora Realms': 'Select a Lunora Realms backup',
    'Версия': 'Version',
    'Без статуса': 'No status',
    'Без жанра': 'No genre',
    'за всё время': 'all time',
    'Пн': 'Mon', 'Вт': 'Tue', 'Ср': 'Wed', 'Чт': 'Thu', 'Пт': 'Fri', 'Сб': 'Sat', 'Вс': 'Sun',
    'Удалённая игра': 'Deleted game',
    'Получено': 'Unlocked',
    'Не получено': 'Not unlocked',
    'Новое достижение': 'New achievement',
    'Изменить достижение': 'Edit achievement',
    'Без роли': 'No role',
    'Здесь пока нет персонажей': 'No characters yet',
    'Создай героя и привяжи его к игре.': 'Create a character and link it to a game.',
    'Измени поисковый запрос.': 'Try changing your search query.',
    'Игра не привязана': 'No game linked',
    'Новый персонаж': 'New character',
    'Редактировать персонажа': 'Edit character',
    'Нет привязанных билдов': 'No linked builds',
    'Архив пока пуст': 'The archive is empty',
    'Скрытые игры появятся здесь.': 'Hidden games will appear here.',
    'Попробуй изменить поисковый запрос.': 'Try changing your search query.',
    'Отменить выбор': 'Cancel selection',
    'Выбрать игры': 'Select games',
    'В библиотеку': 'To library',
    'В архив': 'To archive',
    'Архив': 'Archive',
    'Основная библиотека': 'Main library',
    'Скрыть фильтры': 'Hide filters',
    'Фильтры': 'Filters',
    'По возрастанию': 'Ascending',
    'По убыванию': 'Descending',
    'Выбрать EXE-файл': 'Select EXE file',
    'Изменить EXE-файл': 'Change EXE file',
    'ПЕРСОНАЖИ': 'CHARACTERS',
    'ДОСТИЖЕНИЯ': 'ACHIEVEMENTS',
    'ЗАПИСИ ДНЕВНИКА': 'JOURNAL ENTRIES',
    'СЕССИИ': 'SESSIONS',
    'ВРЕМЯ В СЕССИЯХ': 'SESSION PLAYTIME',
    'Записей пока нет.': 'No entries yet.',
    'Последние игровые сессии': 'Recent play sessions',
    'Игровые сессии пока не записаны.': 'No play sessions have been logged yet.',
    'Добавь собственные достижения для этой игры.': 'Add custom achievements for this game.',
    'Синхронизируй Steam или добавь собственные цели.': 'Sync Steam or add your own goals.',
    'Скрытое достижение': 'Hidden achievement',
    'Секретное достижение': 'Secret achievement',
    'Собственное': 'Custom',
    'Описание отсутствует.': 'No description.',
    'Источник: Steam': 'Source: Steam',
    'Собственное достижение': 'Custom achievement',
    'Пока не заполнено': 'Not filled in yet',
    'Текущий план': 'Current plan',
    'Начальный этап': 'Starting stage',
    'Новый билд': 'New build',
    'Редактирование билда': 'Edit build',
    'Сохранить билд': 'Save build',
    'Сохранить изменения': 'Save changes',
    'Обязательное поле': 'Required field',
    'База данных не открыта': 'The database is not open',
    'Язык приложения': 'App language',
    'Темы оформления': 'Appearance themes',
    'Данные игр хранятся локально на этом ПК. Облачной синхронизации нет.': 'Game data is stored locally on this PC. Cloud sync is not available.',
    'Загрузка жанров': 'Loading genres',
    'Загрузить жанры Steam': 'Load Steam genres',
    'Нет данных для сравнения': 'No data to compare',
    'Новая активность': 'New activity',
    'Время игры не синхронизировано': 'Playtime not synced',
    'Игра удалена': 'Game deleted',
    'В избранном': 'In favorites',
    'Избранное': 'Favorites',
    'Загрузка игры…': 'Loading game…',
    'Редактировать запись': 'Edit entry',
    'Укажи заголовок': 'Enter a title',
    'Событие': 'Event',
    'Задание': 'Quest',
    'Открытие': 'Discovery',
    'Битва': 'Battle',
    'Персонаж': 'Character',
    'Заметка': 'Note',
    'Вложение': 'Attachment',
    'Файл': 'File',
    'Файл прикреплён': 'File attached',
    'Файл недоступен': 'File unavailable',
    'Другой PC': 'Other PC',
    'Не начато': 'Not started',
    'Играю': 'Playing',
    'Пройдена': 'Completed',
    'На паузе': 'On hold',
    'Заброшена': 'Abandoned',
    'Добавлены недавно': 'Recently added',
    'По названию': 'By name',
    'Время в Steam': 'Steam playtime',
    'По статусу': 'By status',
    'По жанру': 'By genre',
    'Все статусы': 'All statuses',
    'Все платформы': 'All platforms',
    'Компактный': 'Compact',
    'Средний': 'Medium',
    'Крупный': 'Large',
    'Все шаблоны': 'All templates',
    'ИГР В БИБЛИОТЕКЕ': 'GAMES IN LIBRARY',
    'ЗАВЕРШЕНО': 'COMPLETED',
    'ВРЕМЯ В STEAM': 'STEAM PLAYTIME',
    'ЗАПИСАНО СЕССИЙ': 'SESSIONS LOGGED',
    'ИГР В КОЛЛЕКЦИИ': 'GAMES IN COLLECTION',
    'ЧАСОВ В ИГРЕ': 'HOURS PLAYED',
    'В ИЗБРАННОМ': 'FAVORITES',
    'ИГРОВЫЕ ЧАСЫ': 'PLAYTIME',
    'АКТИВНЫХ ДНЕЙ': 'ACTIVE DAYS',
    'СРЕДНЯЯ СЕССИЯ': 'AVERAGE SESSION',
    'ЗАПИСАНО': 'LOGGED',
    'Steam не подтвердил запуск игры.': 'Steam did not confirm that the game launched.',
    'Платформа': 'Platform',
    'Другой PC': 'Other PC',
    'Не привязывать': 'Do not link',
    'Все': 'All',
    'Полученные': 'Unlocked',
    'Не полученные': 'Not unlocked',
    'Скрытые': 'Hidden',
    'Свои': 'Custom',
    'ИГРЫ': 'GAMES',
    'БИЛДЫ': 'BUILDS',
    'ИГРОВЫЕ ЧАСЫ': 'PLAYTIME',
    'ИГР В КОЛЛЕКЦИИ': 'GAMES IN COLLECTION',
    'ЧАСОВ В ИГРЕ': 'HOURS PLAYED',
    'В ИЗБРАННОМ': 'FAVORITES',
    'Дневник прохождения': 'Playthrough journal',
    'Последние игровые сессии': 'Recent play sessions',
    'Поиск по названию, жанру или платформе': 'Search by title, genre, or platform',
    'КОЛЛЕКЦИЯ': 'COLLECTION',
    'ТВОИ МИРЫ, ТВОИ ПРАВИЛА': 'YOUR WORLDS, YOUR RULES',
    'Моя библиотека': 'My library',
    'Добро пожаловать в Realms': 'Welcome to Realms',
    'Найти в Steam': 'Find on Steam',
    'Подключи аккаунт Steam, чтобы импортировать библиотеку и игровое время.': 'Connect your Steam account to import your library and playtime.',
    'Изменить статус игры': 'Change game status',
    'Введите хотя бы два символа.': 'Enter at least two characters.',
    'Поиск игр в Steam': 'Search Steam games',
    'Найти': 'Search',
    'Введи название игры для поиска в каталоге Steam.': 'Enter a game title to search the Steam catalog.',
    'В библиотеке': 'In library',
    'Открыть': 'Open',
    'Сравнить билды': 'Compare builds',
    'Импортировать билд': 'Import build',
    'Удалить билд?': 'Delete build?',
    'Билд удалён': 'Build deleted',
    'Билд не найден': 'Build not found',
    'Экспорт JSON': 'Export JSON',
    'Не удалось загрузить сведения Steam. Локальная библиотека и билды доступны.': 'Could not load Steam details. Your local library and builds are still available.',
    'Повторить': 'Retry',
    'ОБ ИГРЕ': 'ABOUT THE GAME',
    'ЖАНРЫ': 'GENRES',
    'ОСОБЕННОСТИ': 'FEATURES',
    'Разработчик': 'Developer',
    'Издатель': 'Publisher',
    'Дата выхода': 'Release date',
    'Платформы': 'Platforms',
    'Цена в Steam': 'Steam price',
    'Сайт': 'Website',
    'Открыть страницу в Steam': 'Open Steam page',
    'Папка для экспорта билда': 'Folder for build export',
    'Импортированный билд': 'Imported build',
    'Билд импортирован': 'Build imported',
    'Сравнение билдов': 'Compare builds',
    'Для сравнения выбери билды одного шаблона.': 'Choose builds that use the same template to compare them.',
    'Составляем полный билд...': 'Generating full build...',
    'Составить полный билд с ИИ': 'Generate full build with AI',
    'Билд "': 'Build "',
    'Подключить заново': 'Reconnect',
    'Подключить Steam': 'Connect Steam',
    'Отключить Steam': 'Disconnect Steam',
    'ИГР В БИБЛИОТЕКЕ': 'GAMES IN LIBRARY',
    'ЗАВЕРШЕНО': 'COMPLETED',
    'ВРЕМЯ В STEAM': 'STEAM PLAYTIME',
    'ЗАПИСАНО СЕССИЙ': 'SESSIONS LOGGED',
    'АКТИВНЫХ ДНЕЙ': 'ACTIVE DAYS',
    'СРЕДНЯЯ СЕССИЯ': 'AVERAGE SESSION',
    'ЗАПИСАНО': 'LOGGED',
    'ИГРЫ': 'GAMES',
    'БИЛДЫ': 'BUILDS',
    'ИГРОВЫЕ ЧАСЫ': 'PLAYTIME',
  };
  if (value.startsWith('«') && value.endsWith('» будет удалена из библиотеки. Также будут удалены её билды, записи дневника, достижения и игровые сессии. Персонажи сохранятся, но отвяжутся от игры. Это действие нельзя отменить.')) {
    final title = value.substring(1, value.indexOf('»'));
    return '“$title” will be removed from your library. Its builds, journal entries, achievements, and play sessions will also be deleted. Characters will be kept but unlinked from the game. This action cannot be undone.';
  }
  if (value.startsWith('Игра «') && value.endsWith('» удалена.')) {
    final title = value.substring('Игра «'.length, value.length - '» удалена.'.length);
    return 'Game “$title” has been deleted.';
  }
  if (value.startsWith('Создана отдельная версия «') && value.endsWith('»')) {
    final title = value.substring('Создана отдельная версия «'.length, value.length - '»'.length);
    return 'A separate version “$title” has been created.';
  }
  if (value.startsWith('Не удалось связаться с Steam backend: ')) {
    return "Could not connect to the Steam backend: ${value.substring('Не удалось связаться с Steam backend: '.length)}";
  }
  if (value.startsWith('Не удалось запустить игру: ')) {
    return "Could not launch the game: ${value.substring('Не удалось запустить игру: '.length)}";
  }
  if (value.startsWith('Не удалось составить билд: ')) {
    return "Could not generate the build: ${value.substring('Не удалось составить билд: '.length)}";
  }
  if (value.startsWith('Ошибка Groq API (')) {
    return "Groq API error (${value.substring('Ошибка Groq API ('.length)}";
  }
  if (value.startsWith('Поиск игровых источников вернул HTTP ')) {
    return "Game source search returned HTTP ${value.substring('Поиск игровых источников вернул HTTP '.length)}";
  }
  return translations[value] ?? extraTranslations[value] ?? remainingTranslations[value] ?? _realmDynamicTr(value) ?? value;
}

String? _realmDynamicTr(String value) {
  if (value.startsWith('Подключён аккаунт ')) return 'Connected account ${value.substring('Подключён аккаунт '.length)}';
  if (value.startsWith('Новых игр добавлено: ')) return 'New games added: ${value.substring('Новых игр добавлено: '.length)}';
  if (value.startsWith('Билд экспортирован: ')) return 'Build exported: ${value.substring('Билд экспортирован: '.length)}';
  if (value.startsWith('Ошибка импорта: ')) return 'Import error: ${value.substring('Ошибка импорта: '.length)}';
  if (value.startsWith('Билд "') && value.endsWith('" будет удалён без возможности восстановления.')) {
    final title = value.substring('Билд "'.length, value.length - '" будет удалён без возможности восстановления.'.length);
    return 'Build "$title" will be permanently deleted.';
  }
  final hoursOnly = RegExp(r'^(\d+) ч$').firstMatch(value);
  if (hoursOnly != null) return '${hoursOnly[1]} h';
  final abbreviatedTime = RegExp(r'^(\d+) ч (\d+) м$').firstMatch(value);
  if (abbreviatedTime != null) return '${abbreviatedTime[1]} h ${abbreviatedTime[2]} min';
  final statPeriod = RegExp(r'^(АКТИВНЫХ ДНЕЙ|СРЕДНЯЯ СЕССИЯ|ЗАПИСАНО) · (.+)$').firstMatch(value);
  if (statPeriod != null) {
    const labels = {'АКТИВНЫХ ДНЕЙ': 'ACTIVE DAYS', 'СРЕДНЯЯ СЕССИЯ': 'AVERAGE SESSION', 'ЗАПИСАНО': 'LOGGED'};
    return '${labels[statPeriod[1]]} · ${statPeriod[2]}';
  }
  final unlockedCount = RegExp(r'^Получено (\d+) из (\d+)$').firstMatch(value);
  if (unlockedCount != null) return 'Unlocked ${unlockedCount[1]} of ${unlockedCount[2]}';
  final genreSync = RegExp(r'^Жанры добавлены: (\d+)\. Без жанров в Steam: (\d+)\. Ошибок после повтора: (\d+)\.$').firstMatch(value);
  if (genreSync != null) return 'Genres added: ${genreSync[1]}. Missing from Steam: ${genreSync[2]}. Errors after retry: ${genreSync[3]}.';
  final loggedPeriod = RegExp(r'^(\d+) ч (\d+) мин записано за выбранный период$').firstMatch(value);
  if (loggedPeriod != null) return '${loggedPeriod[1]} h ${loggedPeriod[2]} min logged in the selected period';
  if (value.startsWith('Игры по записанным сессиям · ')) return 'Games by logged sessions · ${value.substring('Игры по записанным сессиям · '.length)}';
  final achievementSync = RegExp(r'^Синхронизировано достижений: (\d+)$').firstMatch(value);
  if (achievementSync != null) return 'Achievements synced: ${achievementSync[1]}';
  final attachmentHeading = RegExp(r'^(СКРИНШОТЫ И ИЗОБРАЖЕНИЯ|ССЫЛКИ|ФАЙЛЫ) · (\d+)$').firstMatch(value);
  if (attachmentHeading != null) {
    const labels = {'СКРИНШОТЫ И ИЗОБРАЖЕНИЯ': 'SCREENSHOTS & IMAGES', 'ССЫЛКИ': 'LINKS', 'ФАЙЛЫ': 'FILES'};
    return '${labels[attachmentHeading[1]]} · ${attachmentHeading[2]}';
  }
  final foundRange = RegExp(r'^Найдено: (\d+) из (\d+)$').firstMatch(value);
  if (foundRange != null) return 'Found: ${foundRange[1]} of ${foundRange[2]}';
  final progressHistory = RegExp(r'^История развития · (\d+) версий$').firstMatch(value);
  if (progressHistory != null) return 'Progress history · ${progressHistory[1]} versions';
  final moreChanges = RegExp(r'^И ещё (\d+) изменений$').firstMatch(value);
  if (moreChanges != null) return 'And ${moreChanges[1]} more changes';
  final recentHistory = RegExp(r'^Показаны последние (\d+) из (\d+)$').firstMatch(value);
  if (recentHistory != null) return 'Showing the latest ${recentHistory[1]} of ${recentHistory[2]}';
  final platformHours = RegExp(r'^(.+)  ·  (\d+) ч$').firstMatch(value);
  if (platformHours != null) return '${platformHours[1]}  ·  ${platformHours[2]} h';
  final moreGames = RegExp(r'^Показать ещё \((\d+)\)$').firstMatch(value);
  if (moreGames != null) return 'Show more (${moreGames[1]})';
  final itemCount = RegExp(r'^(\d+) шт\.$').firstMatch(value);
  if (itemCount != null) return '${itemCount[1]} items';
  final selectedCount = RegExp(r'^(\d+) выбрано$').firstMatch(value);
  if (selectedCount != null) return '${selectedCount[1]} selected';
  final completedRange = RegExp(r'^(\d+) из (\d+)$').firstMatch(value);
  if (completedRange != null) return '${completedRange[1]} of ${completedRange[2]}';
  final time = RegExp(r'^(\d+) ч (\d+) мин$').firstMatch(value);
  if (time != null) return '${time[1]} h ${time[2]} min';
  final mins = RegExp(r'^(\d+) мин$').firstMatch(value);
  if (mins != null) return '${mins[1]} min';
  final games = RegExp(r'^(\d+) игр$').firstMatch(value);
  if (games != null) return '${games[1]} games';
  final stages = RegExp(r'^(\d+) этапа$').firstMatch(value);
  if (stages != null) return '${stages[1]} stages';
  final unlocked = RegExp(r'^(\d+) из (\d+) получено$').firstMatch(value);
  if (unlocked != null) return '${unlocked[1]} of ${unlocked[2]} unlocked';
  final percent = RegExp(r'^(\d+)% завершено$').firstMatch(value);
  if (percent != null) return '${percent[1]}% completed';
  if (value.startsWith('Редкость ')) return 'Rarity ${value.substring('Редкость '.length)}';
  if (value.startsWith('Редкость: ')) return 'Rarity: ${value.substring('Редкость: '.length)}';
  if (value.startsWith('Дата события: ')) return 'Event date: ${value.substring('Дата события: '.length)}';
  if (value.startsWith('Дата получения: ')) return 'Unlocked: ${value.substring('Дата получения: '.length)}';
  if (value.startsWith('Персонаж: ')) return 'Character: ${value.substring('Персонаж: '.length)}';
  if (value.startsWith('Дневник: ')) return 'Journal: ${value.substring('Дневник: '.length)}';
  if (value.startsWith('Обновлено: ')) return 'Updated: ${value.substring('Обновлено: '.length)}';
  if (value.startsWith('Изменён: ')) return 'Modified: ${value.substring('Изменён: '.length)}';
  if (value.startsWith('Сохранено ')) return 'Saved ${value.substring('Сохранено '.length)}';
  if (value.startsWith('Показано: ')) return 'Showing: ${value.substring('Показано: '.length)}';
  if (value.startsWith('Показаны последние ')) return 'Showing the latest ${value.substring('Показаны последние '.length)}';
  if (value.startsWith('Найдено: ')) return 'Found: ${value.substring('Найдено: '.length)}';
  if (value.startsWith('Выбрано: ')) return 'Selected: ${value.substring('Выбрано: '.length)}';
  final records = RegExp(r'^(\d+) записей$').firstMatch(value);
  if (records != null) return '${records[1]} entries';
  final events = RegExp(r'^(\d+) событий$').firstMatch(value);
  if (events != null) return '${events[1]} events';
  final builds = RegExp(r'^(\d+) билд(а|ов)$').firstMatch(value);
  if (builds != null) return '${builds[1]} builds';
  final sessions = RegExp(r'^(\d+) сессий$').firstMatch(value);
  if (sessions != null) return '${sessions[1]} sessions';
  final hoursInSteam = RegExp(r'^В Steam: (\d+) ч (\d+) мин$').firstMatch(value);
  if (hoursInSteam != null) return 'On Steam: ${hoursInSteam[1]} h ${hoursInSteam[2]} min';
  final hoursPlayed = RegExp(r'^(\d+) ч в игре$').firstMatch(value);
  if (hoursPlayed != null) return '${hoursPlayed[1]} h played';
  final dayCount = RegExp(r'^за (\d+) дней$').firstMatch(value);
  if (dayCount != null) return 'over ${dayCount[1]} days';
  final selectedBuildCount = RegExp(r'^(\d+) билд(а|ов)$').firstMatch(value);
  if (selectedBuildCount != null) return '${selectedBuildCount[1]} builds';
  final savedSessions = RegExp(r'^(\d+) сессий$').firstMatch(value);
  if (savedSessions != null) return '${savedSessions[1]} sessions';
  if (value.startsWith('Получено ')) return 'Unlocked ${value.substring('Получено '.length)}';
  if (value.startsWith('Удалено игр: ')) return 'Games deleted: ${value.substring('Удалено игр: '.length)}';
  if (value.startsWith('Добавлено в избранное: ')) return 'Added to favorites: ${value.substring('Добавлено в избранное: '.length)}';
  if (value.startsWith('Убрано из избранного: ')) return 'Removed from favorites: ${value.substring('Убрано из избранного: '.length)}';
  if (value.startsWith('Перемещено в архив: ')) return 'Moved to archive: ${value.substring('Перемещено в архив: '.length)}';
  if (value.startsWith('Возвращено в библиотеку: ')) return 'Returned to library: ${value.substring('Возвращено в библиотеку: '.length)}';
  if (value.startsWith('В Steam: ')) return 'On Steam: ${value.substring('В Steam: '.length).replaceAll(' ч ', ' h ').replaceAll(' мин', ' min')}';
  return null;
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
  String language = 'ru';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('realm_theme');
    final savedLanguage = prefs.getString('realm_language') ?? 'ru';
    if (mounted) {
      setState(() {
        language = savedLanguage == 'en' ? 'en' : 'ru';
        theme = RealmTheme.all.firstWhere(
          (x) => x.id == id,
          orElse: () => RealmTheme.all[3],
        );
      });
      await _updateWindowIcon(theme);
    }
  }

  Future<void> _changeLanguage(String value) async {
    setState(() => language = value == 'en' ? 'en' : 'ru');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('realm_language', language);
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
    locale: Locale(language, language == 'ru' ? 'RU' : 'US'),
    supportedLocales: const [Locale('ru', 'RU'), Locale('en', 'US')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],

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
    home: Column(
      children: [
        _RealmsTitleBar(theme: theme, language: language),
        Expanded(
          child: Shell(theme: theme, onTheme: _change, language: language, onLanguage: _changeLanguage),
        ),
      ],
    ),
  );
}

class Shell extends StatefulWidget {
  final RealmTheme theme;
  final ValueChanged<RealmTheme> onTheme;
  final String language;
  final ValueChanged<String> onLanguage;
  const Shell({super.key, required this.theme, required this.onTheme, required this.language, required this.onLanguage});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int page = 0, refresh = 0;
  int _statisticsPeriodDays = 7;
  String _gameQuery = '';
  String _characterQuery = '';
  String _buildQuery = '';
  String _buildSchemaFilter = 'Все шаблоны';
  bool _favoritesOnly = false;
  bool _showArchivedGames = false;
  bool _selectionMode = false;
  final Set<int> _selectedGameIds = <int>{};
  String _librarySort = 'Добавлены недавно';
  bool _libraryAscending = false;
  String _libraryStatus = 'Все статусы';
  String _libraryPlatform =
      '\u0412\u0441\u0435 \u043f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u044b';
  String _libraryCardSize = 'Средний';
  int _libraryVisibleLimit = 36;
  bool _showLibraryFilters = false;
  bool _showCollectionsPage = false;
  List<Map<String, Object?>> _collections = [];
  Map<int, Set<int>> _gameCollectionMemberships = {};
  int? _libraryCollectionId;
  SteamProfile? _steamProfile;
  bool _steamBusy = false;
  bool _buildAiBusy = false;
  bool _steamNeedsReconnect = false;
  bool _steamBackendUnavailable = false;
  String? _steamError;
  String _gameAchievementFilter = 'Все';
  bool _genreSyncBusy = false;
  int _genreSyncDone = 0, _genreSyncTotal = 0;
  int? _steamImported;
  int? _achievementGameId;
  bool _achievementSyncing = false;
  List<({String icon, String title})> get nav => widget.language == 'en'
      ? [
          (icon: 'home', title: 'Overview'),
          (icon: 'games', title: 'Library'),
          (icon: 'tasks', title: 'Builds'),
          (icon: 'diary', title: 'Characters'),
          (icon: 'books', title: 'Journal'),
          (icon: 'success', title: 'Achievements'),
          (icon: 'study', title: 'Statistics'),
          (icon: 'settings', title: 'Settings'),
        ]
      : [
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
    _restoreLibraryPreferences();
    _loadCollections();
  }

  Future<void> _loadCollections() async {
    final collections = await GameStore.instance.collections();
    final memberships = await GameStore.instance.collectionMemberships();
    if (mounted)
      setState(() {
        _collections = collections;
        _gameCollectionMemberships = memberships;
      });
  }

  Future<void> _restoreLibraryPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSize = prefs.getString('realms_library_card_size');
    if (mounted &&
        savedSize != null &&
        ['Компактный', 'Средний', 'Крупный'].contains(savedSize)) {
      setState(() => _libraryCardSize = savedSize);
    }
  }

  Future<void> _setLibraryCardSize(String size) async {
    setState(() => _libraryCardSize = size);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('realms_library_card_size', size);
  }

  Future<void> _restoreSteam() async {
    try {
      final profile = await SteamService.instance.profile();
      final hasSession = await SteamService.instance.hasSavedSession();
      if (mounted)
        setState(() {
          _steamProfile = profile;
          _steamNeedsReconnect = profile == null && hasSession;
          _steamBackendUnavailable = false;
          _steamError = null;
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _steamProfile = null;
          _steamBackendUnavailable = true;
          _steamError =
              '\u041d\u0435 \u0443\u0434\u0430\u043b\u043e\u0441\u044c \u0441\u0432\u044f\u0437\u0430\u0442\u044c\u0441\u044f \u0441 Steam backend: ${error.toString().replaceFirst('Exception: ', '')}';
        });
    }
  }

  Future<void> _connectSteam(RealmTheme t) async {
    setState(() {
      _steamBusy = true;
      _steamError = null;
    });
    try {
      final profile = await SteamService.instance.connect();
      if (mounted)
        setState(() {
          _steamProfile = profile;
          _steamNeedsReconnect = false;
          _steamBackendUnavailable = false;
        });
    } catch (error) {
      if (mounted)
        setState(
          () => _steamError = _realmTr(error.toString().replaceFirst('Exception: ', ''), widget.language),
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
          SnackBar(content: Text(_realmTr('Все доступные жанры уже заполнены.', widget.language))),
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
          _realmTr('Жанры добавлены: $updated. Без жанров в Steam: $unavailable. Ошибок после повтора: $errors.', widget.language),
        ),
      ),
    );
  }

  Future<void> _syncSteamLibrary(RealmTheme t) async {
    if (_steamBusy) return;
    setState(() {
      _steamBusy = true;
      _steamError = null;
    });
    try {
      final imported = await SteamService.instance.games();
      if (imported.isEmpty) {
        throw Exception(
          'Steam вернул пустую библиотеку. Проверь настройки приватности раздела «Сведения об играх» и повтори синхронизацию.',
        );
      }
      final result = await GameStore.instance.syncSteamLibrary(imported);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'steam_last_sync',
        DateTime.now().toIso8601String(),
      );
      if (mounted) {
        final added = result.added;
        final updated = result.updated;
        final total = result.total;
        setState(() {
          refresh++;
          _steamImported = added;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(
              _realmTr('Steam синхронизирован: новых игр ', widget.language) + '$added, ' + _realmTr('обновлено', widget.language) + ' $updated, ' + _realmTr('всего получено', widget.language) + ' $total.',
            ),
          ),
        );
      }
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
                    Positioned.fill(child: ThemeOrnaments(theme: t)),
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
            _realmTr('ТВОЁ ИГРОВОЕ ПРОСТРАНСТВО', widget.language),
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
                _realmTr('Локальный режим', widget.language),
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
                Text(_realmTr('Темы', widget.language), style: TextStyle(color: t.text, fontSize: 12)),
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
    if (page == 0) return _overviewHome(t, compact);
    if (page == 1) return _libraryHome(t, compact, showAll: true);
    if (page == 2) return _buildLibrary(t, compact);
    if (page == 3) return _charactersPage(t, compact);
    if (page == 4) return _diaryPage(t, compact);
    if (page == 5) return _achievementsPage(t, compact);
    if (page == 6) return _statisticsPage(t, compact);
    if (page == 7) return _settings(t);
    final title = nav[page].title;
    final subtitle = switch (page) {
      2 => _realmTr('Сборки персонажей и планы прокачки.', widget.language),
      3 => _realmTr('Герои и их игровые истории.', widget.language),
      4 => _realmTr('Заметки и хроники прохождения.', widget.language),
      5 => _realmTr('Трофеи из твоих игр.', widget.language),
      _ => _realmTr('Игровое время и статистика.', widget.language),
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
            statusCounts[game.status.isEmpty ? _realmTr('Без статуса', widget.language) : game.status] =
                (statusCounts[game.status.isEmpty
                        ? _realmTr('Без статуса', widget.language)
                        : game.status] ??
                    0) +
                1;
            final genre = game.genre.trim().isEmpty
                ? _realmTr('Без жанра', widget.language)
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
          final today = DateTime(now.year, now.month, now.day);
          final periodStart = _statisticsPeriodDays == 0
              ? DateTime(2000)
              : today.subtract(Duration(days: _statisticsPeriodDays - 1));
          final periodSessions = sessions
              .where((s) => !s.playedAt.isBefore(periodStart))
              .toList();
          final periodLabel = _statisticsPeriodDays == 0
              ? _realmTr('за всё время', widget.language)
              : _realmTr('за $_statisticsPeriodDays дней', widget.language);
          final firstRecordedDay = sessions.isEmpty
              ? today
              : sessions
                    .map(
                      (s) => DateTime(
                        s.playedAt.year,
                        s.playedAt.month,
                        s.playedAt.day,
                      ),
                    )
                    .reduce((a, b) => a.isBefore(b) ? a : b);
          final comparisonDays = _statisticsPeriodDays == 0
              ? today.difference(firstRecordedDay).inDays + 1
              : _statisticsPeriodDays;
          final previousStart = _statisticsPeriodDays == 0
              ? firstRecordedDay.subtract(Duration(days: comparisonDays))
              : periodStart.subtract(Duration(days: comparisonDays));
          final previousEnd = _statisticsPeriodDays == 0
              ? firstRecordedDay
              : periodStart;
          final previousSessions = sessions.where((s) {
            final day = DateTime(
              s.playedAt.year,
              s.playedAt.month,
              s.playedAt.day,
            );
            return !day.isBefore(previousStart) && day.isBefore(previousEnd);
          }).toList();
          final previousMinutes = previousSessions.fold<int>(
            0,
            (sum, s) => sum + s.durationMinutes,
          );
          final activityValues = <int>[];
          final activityLabels = <String>[];
          if (_statisticsPeriodDays == 0) {
            final firstSession = sessions.isEmpty
                ? DateTime(now.year, now.month)
                : sessions
                      .map((s) => DateTime(s.playedAt.year, s.playedAt.month))
                      .reduce((a, b) => a.isBefore(b) ? a : b);
            var cursor = firstSession;
            while (!cursor.isAfter(DateTime(now.year, now.month))) {
              final month = cursor;
              activityValues.add(
                sessions
                    .where(
                      (s) =>
                          s.playedAt.year == month.year &&
                          s.playedAt.month == month.month,
                    )
                    .fold<int>(0, (sum, s) => sum + s.durationMinutes),
              );
              activityLabels.add(
                month.month.toString() +
                    '.' +
                    (month.year % 100).toString().padLeft(2, '0'),
              );
              cursor = DateTime(cursor.year, cursor.month + 1);
            }
          } else {
            for (var i = 0; i < _statisticsPeriodDays; i++) {
              final day = today.subtract(
                Duration(days: _statisticsPeriodDays - 1 - i),
              );
              activityValues.add(
                periodSessions
                    .where(
                      (s) =>
                          s.playedAt.year == day.year &&
                          s.playedAt.month == day.month &&
                          s.playedAt.day == day.day,
                    )
                    .fold<int>(0, (sum, s) => sum + s.durationMinutes),
              );
              activityLabels.add(
                _statisticsPeriodDays == 7
                    ? (widget.language == 'en'
                        ? const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.weekday - 1]
                        : const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'][day.weekday - 1])
                    : '${day.day}.${day.month}',
              );
            }
          }
          final maxDay = activityValues.fold<int>(0, (a, b) => a > b ? a : b);
          final monthSessions = periodSessions;
          final activeDays = monthSessions
              .map(
                (s) =>
                    '${s.playedAt.year}-${s.playedAt.month}-${s.playedAt.day}',
              )
              .toSet()
              .length;
          final monthMinutes = monthSessions.fold<int>(
            0,
            (sum, s) => sum + s.durationMinutes,
          );
          final comparisonPercent = previousMinutes == 0
              ? null
              : ((monthMinutes - previousMinutes) / previousMinutes * 100)
                    .round();
          final comparisonText = previousMinutes == 0
              ? (monthMinutes == 0
                    ? _realmTr('Нет данных для сравнения', widget.language)
                    : _realmTr('Новая активность', widget.language))
              : '${comparisonPercent! >= 0 ? '+' : ''}$comparisonPercent%';
          final averageSession = monthSessions.isEmpty
              ? 0
              : monthMinutes ~/ monthSessions.length;
          final sessionMinutesByGame = <int, int>{};
          for (final session in monthSessions) {
            sessionMinutesByGame[session.gameId] =
                (sessionMinutesByGame[session.gameId] ?? 0) +
                session.durationMinutes;
          }
          final topSessionGames = sessionMinutesByGame.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value));
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 16 : 30),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _realmTr('ТВОЯ ИГРОВАЯ ЛЕТОПИСЬ', widget.language),
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 10,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Opacity(
                      opacity: .72,
                      child: SvgPicture.asset(
                        _themeExtraAsset(t),
                        width: 22,
                        height: 22,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _realmTr('Статистика', widget.language),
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
                      label: Text(_realmTr('Заполнить жанры Steam', widget.language)),
                    ),
                    FilledButton.icon(
                      onPressed: games.isEmpty
                          ? null
                          : () => _addPlaySession(t, games),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(_realmTr('Записать сессию', widget.language)),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                Text(
                  _realmTr('Обзор библиотеки и твоего игрового времени', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 7),
                SizedBox(
                  width: 300,
                  child: _themeDivider(
                    t,
                    height: 24,
                    opacity: .8,
                    horizontalPadding: 0,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _stat(t, 'ИГР В БИБЛИОТЕКЕ', '${games.length}', 'games'),
                    _stat(t, 'ЗАВЕРШЕНО', '$completed', 'success'),
                    _stat(
                      t,
                      'ВРЕМЯ В STEAM',
                      _realmTr('${steamMinutes ~/ 60} ч', widget.language),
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
                          _realmTr('Динамика игрового времени', widget.language),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 7,
                          children: [
                            for (final option in [
                              (7, '7 дней'),
                              (30, '30 дней'),
                              (0, 'Всё время'),
                            ])
                              ChoiceChip(
                                label: Text(_realmTr(option.$2, widget.language)), 
                                selected: _statisticsPeriodDays == option.$1,
                                onSelected: (_) => setState(
                                  () => _statisticsPeriodDays = option.$1,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _realmTr('${monthMinutes ~/ 60} ч ${monthMinutes % 60} мин записано за выбранный период', widget.language),
                          style: TextStyle(color: t.muted, fontSize: 11),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 128,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: activityValues.length * 44.0 < 300
                                  ? 300
                                  : activityValues.length * 44.0,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: List.generate(activityValues.length, (
                                  i,
                                ) {
                                  final value = activityValues[i];
                                  final height = maxDay == 0
                                      ? 4.0
                                      : (value / maxDay * 88).clamp(4.0, 88.0);
                                  return Expanded(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 3,
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Text(
                                            value == 0 ? '' : (widget.language == 'en' ? '${value} min' : '${value}м'),
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 8,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Container(
                                            height: height,
                                            decoration: BoxDecoration(
                                              color: t.accent.withValues(
                                                alpha: value == 0 ? .18 : .85,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(7),
                                            ),
                                          ),
                                          const SizedBox(height: 7),
                                          Text(
                                            activityLabels[i],
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 9,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                }),
                              ),
                            ),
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
                          _realmTr('Сравнение с предыдущим периодом', widget.language),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _statisticsPeriodDays == 0
                              ? _realmTr('Текущая история против такого же отрезка до первой записи', widget.language)
                              : _realmTr('Текущие $_statisticsPeriodDays дней против предыдущих $_statisticsPeriodDays дней', widget.language),
                          style: TextStyle(color: t.muted, fontSize: 11),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _realmTr('ТЕКУЩИЙ ПЕРИОД', widget.language),
                                    style: TextStyle(
                                      color: t.muted,
                                      fontSize: 9,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _realmTr(_realmTr('${monthMinutes ~/ 60} ч ${monthMinutes % 60} мин', widget.language), widget.language),
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _realmTr('ПРЕДЫДУЩИЙ', widget.language),
                                    style: TextStyle(
                                      color: t.muted,
                                      fontSize: 9,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _realmTr(_realmTr('${previousMinutes ~/ 60} ч ${previousMinutes % 60} мин', widget.language), widget.language),
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Icon(
                                  comparisonPercent == null ||
                                          comparisonPercent == 0
                                      ? Icons.remove_circle_outline
                                      : comparisonPercent > 0
                                      ? Icons.trending_up
                                      : Icons.trending_down,
                                  color: t.accent,
                                  size: 22,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  comparisonText,
                                  style: TextStyle(
                                    color: t.accent,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _stat(
                      t,
                      'АКТИВНЫХ ДНЕЙ · ${periodLabel.toUpperCase()}',
                      '$activeDays',
                      'calendar',
                    ),
                    _stat(
                      t,
                      'СРЕДНЯЯ СЕССИЯ · ${periodLabel.toUpperCase()}',
                      _realmTr('${averageSession ~/ 60} ч ${averageSession % 60} мин', widget.language),
                      'clock',
                    ),
                    _stat(
                      t,
                      'ЗАПИСАНО · ${periodLabel.toUpperCase()}',
                      '${monthMinutes ~/ 60} ч ${monthMinutes % 60} мин',
                      'diary',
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
                          _realmTr('Игры по записанным сессиям · $periodLabel', widget.language),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (topSessionGames.isEmpty)
                          Text(
                            _realmTr('За выбранный период пока нет записанных сессий.', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 12),
                          )
                        else
                          ...topSessionGames.take(6).map((entry) {
                            final game = games
                                .where((g) => g.id == entry.key)
                                .firstOrNull;
                            final maxMinutes = topSessionGames.first.value;
                            final minutes = entry.value;
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          game?.title ?? _realmTr('Удалённая игра', widget.language),
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        _realmTr('${minutes ~/ 60} ч ${minutes % 60} мин', widget.language),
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
                          _realmTr('Общее время в Steam', widget.language),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (topGames.every(
                          (g) => (g.playtimeMinutes ?? 0) <= 0,
                        ))
                          Text(
                            _realmTr('Steam пока не передал данные о времени.', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 12),
                          )
                        else
                          ...topGames
                              .where((g) => (g.playtimeMinutes ?? 0) > 0)
                              .take(5)
                              .map((game) {
                                final minutes = game.playtimeMinutes ?? 0;
                                final maximum =
                                    topGames.first.playtimeMinutes ?? 1;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              game.title,
                                              style: TextStyle(
                                                color: t.text,
                                                fontSize: 12,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                          Text(
                                            _realmTr('${minutes ~/ 60} ч ${minutes % 60} мин', widget.language),
                                            style: TextStyle(
                                              color: t.muted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(5),
                                        child: LinearProgressIndicator(
                                          value: maximum <= 0
                                              ? 0
                                              : minutes / maximum,
                                          minHeight: 6,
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
                                _realmTr('Статусы', widget.language),
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (statusCounts.isEmpty)
                                Text(
                                  _realmTr('Нет игр', widget.language),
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
                                      _realmTr('Жанры', widget.language),
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _genreSyncBusy
                                        ? _realmTr('Загрузка жанров', widget.language)
                                        : _realmTr('Загрузить жанры Steam', widget.language),
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints.tightFor(
                                      width: 30,
                                      height: 30,
                                    ),
                                    padding: EdgeInsets.zero,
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
                                        : const Icon(Icons.sync, size: 17),
                                  ),
                                ],
                              ),
                              if (_genreSyncBusy)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: LinearProgressIndicator(
                                    value: _genreSyncTotal == 0
                                        ? null
                                        : _genreSyncDone / _genreSyncTotal,
                                    minHeight: 3,
                                  ),
                                ),
                              if (genreCounts.isEmpty)
                                Text(
                                  _realmTr('Нет игр', widget.language),
                                  style: TextStyle(color: t.muted),
                                )
                              else
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: sortedGenres.map((e) {
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: t.panel,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 125,
                                            ),
                                            child: Text(
                                              e.key,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: t.muted,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            '${e.value}',
                                            style: TextStyle(
                                              color: t.text,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _realmTr(_realmTr('Последние игровые сессии', widget.language), widget.language),
                          style: TextStyle(
                            color: t.text,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (sessions.isEmpty)
                          Text(
                            _realmTr('Пока нет записей. Добавляй сессии вручную, чтобы отслеживать активность по дням.', widget.language),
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
                              onTap: () => _addPlaySession(t, games, s),
                              title: Text(
                                game?.title ?? _realmTr('Удалённая игра', widget.language),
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
                                    _realmTr('${s.durationMinutes} мин', widget.language),
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 11,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: _realmTr('Удалить запись', widget.language),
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

  Future<void> _addPlaySession(
    RealmTheme t,
    List<Game> games, [
    PlaySession? existing,
  ]) async {
    if (games.isEmpty) return;
    int? gameId = existing?.gameId ?? games.first.id;
    DateTime playedAt = existing?.playedAt ?? DateTime.now();
    final duration = TextEditingController(
      text: '${existing?.durationMinutes ?? 60}',
    );
    final note = TextEditingController(text: existing?.note ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(_realmTr('Новая игровая сессия', widget.language), style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: gameId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: _realmTr('Игра', widget.language)), 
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
                  decoration: InputDecoration(
                    labelText: _realmTr('Длительность, минут', widget.language),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: note,
                  decoration: InputDecoration(
                    labelText: _realmTr('Заметка (необязательно)', widget.language),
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () {
                final mins = int.tryParse(duration.text.trim());
                if (gameId != null && mins != null && mins > 0)
                  Navigator.pop(dialogContext, true);
              },
              child: Text(_realmTr('Сохранить', widget.language)),
            ),
          ],
        ),
      ),
    );
    if (saved == true && gameId != null) {
      final mins = int.parse(duration.text.trim());
      final session = PlaySession(
        id: existing?.id,
        gameId: gameId!,
        durationMinutes: mins,
        playedAt: playedAt,
        note: note.text.trim(),
      );
      if (existing == null) {
        await GameStore.instance.addPlaySession(session);
      } else {
        await GameStore.instance.updatePlaySession(session);
      }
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
                  _realmTr('Выбрать игру', widget.language),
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
                        decoration: InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: _realmTr('Поиск по названию', widget.language),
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
                                  _realmTr(noneLabel, widget.language),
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
                                  '${_realmTr(g.platform, widget.language)} · ${_realmTr(g.status, widget.language)}',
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
                                  _realmTr('Ничего не найдено', widget.language),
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
                    child: Text(_realmTr('Отмена', widget.language)),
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
          labelText: _realmTr(label, widget.language),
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
                selected?.title ?? (allowNone ? noneLabel : _realmTr('Выбрать игру', widget.language)),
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
            _realmTr('Сначала добавь игры в библиотеку.', widget.language),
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
                  _realmTr('КОЛЛЕКЦИЯ ТРОФЕЕВ', widget.language),
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 10,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  _realmTr('Достижения', widget.language),
                  style: TextStyle(color: t.text, fontSize: 29),
                ),
                Text(
                  _realmTr('Собирай игровые награды и отмечай собственные цели.', widget.language),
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
                          _realmTr('ВЫБРАННАЯ ИГРА', widget.language),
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
                                    _realmTr('${unlocked} из ${items.length} получено', widget.language),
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
                                      ? (widget.language == 'en' ? 'Syncing…' : 'Синхронизация…')
                                      : (widget.language == 'en' ? 'Sync Steam' : 'Синхронизировать Steam'),
                                ),
                              ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  _editCustomAchievement(t, game, null),
                              icon: const Icon(Icons.add, size: 17),
                              label: Text(_realmTr('Своё достижение', widget.language)),
                            ),
                          ],
                        ),
                        if (game.steamAppId != null && _steamProfile == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              _realmTr('Подключи Steam в настройках, чтобы импортировать достижения.', widget.language),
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
                              _realmTr('Пока нет достижений', widget.language),
                              style: TextStyle(color: t.text, fontSize: 16),
                            ),
                            Text(
                              game.steamAppId == null
                                  ? _realmTr('Добавь собственные достижения для этой игры.', widget.language)
                                  : _realmTr('Синхронизируй Steam или добавь собственные цели.', widget.language),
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
                    _realmTr('СОБСТВЕННЫЕ ДОСТИЖЕНИЯ', widget.language),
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
                        item.achieved ? _realmTr('Получено', widget.language) : _realmTr('Не получено', widget.language),
                        style: TextStyle(
                          color: item.achieved ? t.accent : t.muted,
                          fontSize: 10,
                        ),
                      ),
                      if (item.source == 'steam' && item.rarity != null)
                        Text(
                          _realmTr('Редкость ${item.rarity!.toStringAsFixed(1)}%', widget.language),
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
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(_realmTr('Изменить', widget.language))),
                  PopupMenuItem(value: 'delete', child: Text(_realmTr('Удалить', widget.language))),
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
    return _realmTr('Получено ${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}', widget.language);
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
              _realmTr('Синхронизировано достижений: ${result.achievements.length}', widget.language),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_realmTr(error.toString().replaceFirst('Exception: ', ''), widget.language)),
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
    final characters = await GameStore.instance.characters();
    final diaryEntries = await GameStore.instance.diaryEntries();
    if (games.isEmpty) return;
    final title = TextEditingController(text: existing?.title ?? '');
    final description = TextEditingController(
      text: existing?.description ?? '',
    );
    int gameId = existing?.gameId ?? game?.id ?? games.first.id!;
    bool achieved = existing?.achieved ?? false;
    int? characterId = existing?.characterId;
    int? diaryEntryId = existing?.diaryEntryId;
    final form = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            existing == null ? _realmTr('Новое достижение', widget.language) : _realmTr('Изменить достижение', widget.language),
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
                      decoration: InputDecoration(labelText: _realmTr('Название', widget.language)), 
                      validator: (v) => v == null || v.trim().isEmpty
                          ? _realmTr('Укажи название', widget.language)
                          : null,
                    ),
                    TextFormField(
                      controller: description,
                      maxLines: 3,
                      decoration: InputDecoration(labelText: _realmTr('Описание', widget.language)),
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
                        onChanged: (v) => update(() {
                          gameId = v!;
                          if (!characters.any(
                            (c) => c.id == characterId && c.gameId == gameId,
                          ))
                            characterId = null;
                          if (!diaryEntries.any(
                            (e) => e.id == diaryEntryId && e.gameId == gameId,
                          ))
                            diaryEntryId = null;
                        }),
                        decoration: InputDecoration(labelText: _realmTr('Игра', widget.language)), 
                      ),
                    DropdownButtonFormField<int?>(
                      value: characterId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _realmTr('Связанный персонаж', widget.language),
                      ),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(_realmTr('Без персонажа', widget.language)),
                        ),
                        ...characters
                            .where((c) => c.gameId == gameId)
                            .map(
                              (c) => DropdownMenuItem<int?>(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            ),
                      ],
                      onChanged: (v) => update(() => characterId = v),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int?>(
                      value: diaryEntryId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: _realmTr('Запись дневника', widget.language),
                      ),
                      items: [
                        DropdownMenuItem<int?>(
                          value: null,
                          child: Text(_realmTr('Без записи дневника', widget.language)),
                        ),
                        ...diaryEntries
                            .where((e) => e.gameId == gameId)
                            .map(
                              (e) => DropdownMenuItem<int?>(
                                value: e.id,
                                child: Text(
                                  e.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                      ],
                      onChanged: (v) => update(() => diaryEntryId = v),
                    ),
                    CheckboxListTile(
                      value: achieved,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_realmTr('Уже получено', widget.language)),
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(_realmTr('Сохранить', widget.language)),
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
          characterId: characterId,
          diaryEntryId: diaryEntryId,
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
                        _realmTr('ХРОНИКИ ПРИКЛЮЧЕНИЙ', widget.language),
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _realmTr(_realmTr('Дневник прохождения', widget.language), widget.language),
                        style: TextStyle(color: t.text, fontSize: 29),
                      ),
                      Text(
                        _realmTr('События, заметки и воспоминания из игр.', widget.language),
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _editDiaryEntry(t, null),
                  icon: const Icon(Icons.add),
                  label: Text(_realmTr('Новая запись', widget.language)),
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
                          _realmTr('История пока не началась', widget.language),
                          style: TextStyle(color: t.text, fontSize: 17),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _realmTr('Добавляй игровые события, заметки и скриншоты.', widget.language),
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
                            Wrap(
                              spacing: 7,
                              runSpacing: 5,
                              children: [_detailChip(t, entry.category)],
                            ),
                            const SizedBox(height: 6),
                            FutureBuilder<Game?>(
                              future: GameStore.instance.game(entry.gameId),
                              builder: (context, s) => Text(
                                s.data?.title ?? _realmTr('Загрузка игры…', widget.language),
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
                              _realmTr('Открыть запись  ›', widget.language),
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
          SnackBar(content: Text(_realmTr('Сначала добавь игру в библиотеку.', widget.language))),
        );
      return;
    }
    final title = TextEditingController(text: entry?.title ?? '');
    final content = TextEditingController(text: entry?.content ?? '');
    final link = TextEditingController();
    int gameId = entry?.gameId ?? games.first.id!;
    int? characterId = entry?.characterId;
    String category = _realmTr(entry?.category ?? 'Событие', widget.language);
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
            entry == null ? _realmTr('Новая запись', widget.language) : _realmTr('Редактировать запись', widget.language),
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
                      decoration: InputDecoration(labelText: _realmTr('Заголовок', widget.language)), 
                      validator: (v) => v == null || v.trim().isEmpty
                          ? _realmTr('Укажи заголовок', widget.language)
                          : null,
                    ),
                    _gamePicker(
                      theme: t,
                      games: games,
                      selectedId: gameId,
                      label: _realmTr('Игра', widget.language),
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
                                  _realmTr('Выбрать персонажа', widget.language),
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
                                        decoration: InputDecoration(
                                          prefixIcon: Icon(Icons.search),
                                          hintText: _realmTr('Поиск по имени или роли', widget.language),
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
                                                _realmTr('Без персонажа', widget.language),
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
                                                      ? _realmTr('Без роли', widget.language)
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
                                                  _realmTr('Персонажи не найдены', widget.language),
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
                                    child: Text(_realmTr('Отмена', widget.language)),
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
                          labelText: _realmTr('Персонаж (необязательно)', widget.language),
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
                                    _realmTr('Без персонажа', widget.language),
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
                    DropdownButtonFormField<String>(
                      initialValue: category,
                      decoration: InputDecoration(
                        labelText: _realmTr('Тип записи', widget.language),
                      ),
                      items:
                          const [
                                'Событие',
                                'Задание',
                                'Открытие',
                                'Битва',
                                'Персонаж',
                                'Скриншот',
                                'Заметка',
                              ]
                              .map(
                                (value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(_realmTr(value, widget.language)),
                                ),
                              )
                              .toList(),
                      onChanged: (value) => update(() {
                        if (value != null) category = value;
                      }),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: ctx,
                            initialDate: createdAt,
                            firstDate: DateTime(2000),
                            lastDate: DateTime(2100),
                            helpText: _realmTr('Дата события', widget.language),
                          );
                          if (picked != null) {
                            update(() {
                              createdAt = DateTime(
                                picked.year,
                                picked.month,
                                picked.day,
                                createdAt.hour,
                                createdAt.minute,
                              );
                            });
                          }
                        },
                        icon: Icon(
                          Icons.calendar_today_outlined,
                          color: t.accent,
                        ),
                        label: Text(
                          _realmTr('Дата события: ${_diaryDate(createdAt)}', widget.language),
                          style: TextStyle(color: t.text),
                        ),
                      ),
                    ),
                    TextFormField(
                      controller: content,
                      maxLines: 6,
                      decoration: InputDecoration(
                        labelText: _realmTr('Что произошло?', widget.language),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _realmTr('ВЛОЖЕНИЯ', widget.language),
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
                          label: Text(_realmTr('Скриншоты', widget.language)),
                        ),
                        TextButton.icon(
                          onPressed: () => addFiles(update, imagesOnly: false),
                          icon: const Icon(Icons.attach_file),
                          label: Text(_realmTr('Файлы', widget.language)),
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
                          e.value['name'] ?? _realmTr('Вложение', widget.language),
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
                            decoration: InputDecoration(
                              labelText: _realmTr('Ссылка', widget.language),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _realmTr('Добавить ссылку', widget.language),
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(_realmTr('Сохранить', widget.language)),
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
          category: category,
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
    final game = await GameStore.instance.game(entry.gameId);
    final characters = entry.characterId == null
        ? <RealmCharacter>[]
        : await GameStore.instance.characters();
    final character = characters
        .where((item) => item.id == entry.characterId)
        .firstOrNull;
    if (!mounted) return;

    final images = attachments
        .where((item) => item['kind'] == 'image')
        .toList();
    final links = attachments.where((item) => item['kind'] == 'link').toList();
    final files = attachments
        .where((item) => item['kind'] != 'image' && item['kind'] != 'link')
        .toList();

    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .58),
      builder: (ctx) => Dialog(
        backgroundColor: t.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: t.accent.withValues(alpha: .22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: 760,
          height: MediaQuery.of(ctx).size.height * .82,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(28, 24, 22, 22),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [t.panel, t.surface],
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: t.accent.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                        entry.category == 'Битва'
                            ? Icons.shield_outlined
                            : entry.category == 'Открытие'
                            ? Icons.auto_awesome
                            : entry.category == 'Задание'
                            ? Icons.flag_outlined
                            : entry.category == 'Персонаж'
                            ? Icons.person_outline
                            : entry.category == 'Скриншот'
                            ? Icons.photo_camera_back_outlined
                            : entry.category == 'Заметка'
                            ? Icons.edit_note
                            : Icons.bookmark_outline,
                        color: t.accent,
                        size: 25,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.category.toUpperCase(),
                            style: TextStyle(
                              color: t.accent,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 2,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            entry.title,
                            style: TextStyle(
                              color: t.text,
                              fontSize: 23,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _detailChip(t, _diaryDate(entry.createdAt)),
                              if (game != null) _detailChip(t, game.title),
                              if (character != null)
                                _detailChip(t, character.name),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: _realmTr('Закрыть', widget.language),
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close, color: t.muted),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: t.accent.withValues(alpha: .16)),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (entry.content.trim().isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.notes_rounded,
                              color: t.accent,
                              size: 18,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              _realmTr('ЗАПИСЬ', widget.language),
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.8,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: t.panel.withValues(alpha: .72),
                            borderRadius: BorderRadius.circular(17),
                            border: Border.all(
                              color: t.accent.withValues(alpha: .12),
                            ),
                          ),
                          child: SelectableText(
                            entry.content,
                            style: TextStyle(
                              color: t.text,
                              fontSize: 14,
                              height: 1.75,
                            ),
                          ),
                        ),
                        const SizedBox(height: 26),
                      ],
                      if (images.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.photo_library_outlined,
                              color: t.accent,
                              size: 18,
                            ),
                            const SizedBox(width: 9),
                            Text(
                              _realmTr('СКРИНШОТЫ И ИЗОБРАЖЕНИЯ · ${images.length}', widget.language),
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: images.map<Widget>((a) {
                            final path = a['path'] as String? ?? '';
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Container(
                                width: 320,
                                height: 210,
                                color: t.panel,
                                child: File(path).existsSync()
                                    ? Image.file(
                                        File(path),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Center(
                                          child: Icon(
                                            Icons.broken_image_outlined,
                                            color: t.muted,
                                            size: 32,
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          _realmTr('Изображение недоступно', widget.language),
                                          style: TextStyle(color: t.muted),
                                        ),
                                      ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 26),
                      ],
                      if (links.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(Icons.link, color: t.accent, size: 18),
                            const SizedBox(width: 9),
                            Text(
                              _realmTr('ССЫЛКИ · ${links.length}', widget.language),
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...links.map((a) {
                          final url = a['url'] as String? ?? '';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: t.panel.withValues(alpha: .72),
                              borderRadius: BorderRadius.circular(12),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                leading: Icon(
                                  Icons.open_in_new,
                                  color: t.accent,
                                ),
                                title: Text(
                                  url,
                                  style: TextStyle(color: t.text),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => launchUrl(
                                  Uri.parse(url),
                                  mode: LaunchMode.externalApplication,
                                ),
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 18),
                      ],
                      if (files.isNotEmpty) ...[
                        Row(
                          children: [
                            Icon(Icons.attach_file, color: t.accent, size: 18),
                            const SizedBox(width: 9),
                            Text(
                              _realmTr('ФАЙЛЫ · ${files.length}', widget.language),
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...files.map((a) {
                          final path = a['path'] as String? ?? '';
                          final exists =
                              path.isNotEmpty && File(path).existsSync();
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: t.panel.withValues(alpha: .72),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: ListTile(
                              leading: Icon(
                                exists
                                    ? Icons.insert_drive_file_outlined
                                    : Icons.warning_amber_rounded,
                                color: t.accent,
                              ),
                              title: Text(
                                a['name'] as String? ?? _realmTr('Файл', widget.language),
                                style: TextStyle(color: t.text),
                              ),
                              subtitle: Text(
                                exists ? _realmTr('Файл прикреплён', widget.language) : _realmTr('Файл недоступен', widget.language),
                                style: TextStyle(color: t.muted, fontSize: 11),
                              ),
                            ),
                          );
                        }),
                      ],
                      if (entry.content.trim().isEmpty &&
                          images.isEmpty &&
                          links.isEmpty &&
                          files.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(30),
                            child: Text(
                              _realmTr('В этой записи пока нет содержимого', widget.language),
                              style: TextStyle(color: t.muted),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: t.accent.withValues(alpha: .16)),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 14),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        Navigator.pop(ctx);
                        await _editDiaryEntry(t, entry);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: Text(_realmTr('Редактировать', widget.language)),
                      style: TextButton.styleFrom(foregroundColor: t.accent),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final confirmed = await showDialog<bool>(
                          context: ctx,
                          builder: (confirmContext) => AlertDialog(
                            backgroundColor: t.surface,
                            title: Text(
                              _realmTr('Удалить запись?', widget.language),
                              style: TextStyle(color: t.text),
                            ),
                            content: Text(
                              _realmTr('Запись и её вложения будут удалены из дневника.', widget.language),
                              style: TextStyle(color: t.muted),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(confirmContext, false),
                                child: Text(_realmTr('Отмена', widget.language)),
                              ),
                              TextButton(
                                onPressed: () =>
                                    Navigator.pop(confirmContext, true),
                                child: Text(_realmTr('Удалить', widget.language)),
                              ),
                            ],
                          ),
                        );
                        if (confirmed != true) return;
                        await GameStore.instance.deleteDiaryEntry(entry.id!);
                        if (mounted) setState(() => refresh++);
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Text(_realmTr('Удалить', widget.language)),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.accent,
                        foregroundColor: t.dark ? Colors.black : Colors.white,
                      ),
                      child: Text(_realmTr('Готово', widget.language)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _charactersPage(
    RealmTheme t,
    bool compact,
  ) => FutureBuilder<List<RealmCharacter>>(
    key: ValueKey(refresh),
    future: GameStore.instance.characters(),
    builder: (context, snapshot) {
      final allItems = snapshot.data ?? [];
      final query = _characterQuery.trim().toLowerCase();
      final items = allItems
          .where(
            (c) =>
                query.isEmpty ||
                c.name.toLowerCase().contains(query) ||
                c.role.toLowerCase().contains(query) ||
                c.biography.toLowerCase().contains(query) ||
                c.appearance.toLowerCase().contains(query) ||
                c.notes.toLowerCase().contains(query),
          )
          .toList();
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
                        _realmTr('ТВОИ ГЕРОИ', widget.language),
                        style: TextStyle(
                          color: t.accent,
                          fontSize: 10,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _realmTr('Персонажи', widget.language),
                        style: TextStyle(color: t.text, fontSize: 29),
                      ),
                      Text(
                        _realmTr('Истории, характеристики и билды.', widget.language),
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: () => _editCharacter(t, null),
                  icon: const Icon(Icons.add),
                  label: Text(_realmTr('Добавить', widget.language)),
                ),
              ],
            ),
            const SizedBox(height: 22),
            TextField(
              onChanged: (value) => setState(() => _characterQuery = value),
              style: TextStyle(color: t.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: _realmTr('Поиск по имени, роли или описанию', widget.language),
                hintStyle: TextStyle(color: t.muted, fontSize: 12),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _characterQuery.isEmpty
                    ? null
                    : IconButton(
                        tooltip: _realmTr('Очистить поиск', widget.language),
                        onPressed: () => setState(() => _characterQuery = ''),
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: t.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide(color: t.accent.withValues(alpha: .2)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _realmTr('Найдено: ${items.length} из ${allItems.length}', widget.language),
              style: TextStyle(color: t.muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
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
                          allItems.isEmpty
                              ? _realmTr('Здесь пока нет персонажей', widget.language)
                              : _realmTr('Ничего не найдено', widget.language),
                          style: TextStyle(color: t.text, fontSize: 17),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          allItems.isEmpty
                              ? _realmTr('Создай героя и привяжи его к игре.', widget.language)
                              : _realmTr('Измени поисковый запрос.', widget.language),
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
                                          c.role.isEmpty ? _realmTr('Без роли', widget.language) : c.role,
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
                                  s.data?.title ?? _realmTr('Игра не привязана', widget.language),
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
                              const SizedBox(height: 8),
                              FutureBuilder<List<GameBuild>>(
                                future: GameStore.instance.characterBuilds(
                                  c.id!,
                                ),
                                builder: (context, buildsSnapshot) {
                                  final builds = buildsSnapshot.data ?? [];
                                  final stats = _characterStats(c, builds);
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 6,
                                        children: [
                                          _detailChip(
                                            t,
                                            widget.language == 'en' ? '${builds.length} ${builds.length == 1 ? 'build' : 'builds'}' : '${builds.length} ${builds.length == 1 ? 'билд' : 'билдов'}',
                                          ),
                                          if (stats.isNotEmpty)
                                            ...stats
                                                .take(3)
                                                .map(
                                                  (stat) => _detailChip(
                                                    t,
                                                    '${stat.key}: ${stat.value}',
                                                  ),
                                                ),
                                        ],
                                      ),
                                      if (c.notes.isNotEmpty) ...[
                                        const SizedBox(height: 7),
                                        Text(
                                          c.notes,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: t.muted.withValues(
                                              alpha: .8,
                                            ),
                                            fontSize: 10,
                                          ),
                                        ),
                                      ],
                                    ],
                                  );
                                },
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
            character == null ? _realmTr('Новый персонаж', widget.language) : _realmTr('Редактировать персонажа', widget.language),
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
                      decoration: InputDecoration(labelText: _realmTr('Имя', widget.language)), 
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? _realmTr('Укажи имя', widget.language) : null,
                    ),
                    _gamePicker(
                      theme: t,
                      games: games,
                      selectedId: gameId,
                      allowNone: true,
                      label: _realmTr('Связанная игра', widget.language),
                      onChanged: (v) => update(() {
                        gameId = v;
                      }),
                    ),
                    TextFormField(
                      controller: role,
                      decoration: InputDecoration(
                        labelText: _realmTr('Класс / роль / происхождение', widget.language),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _realmTr('ПОРТРЕТ ПЕРСОНАЖА', widget.language),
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
                                    _realmTr('Изображение ещё не выбрано', widget.language),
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
                          label: Text(_realmTr('Выбрать изображение', widget.language)),
                        ),
                        if (imagePath.isNotEmpty)
                          IconButton(
                            tooltip: _realmTr('Убрать изображение', widget.language),
                            onPressed: () => update(() => imagePath = ''),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _realmTr('ПРИВЯЗАННЫЕ БИЛДЫ', widget.language),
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
                          _realmTr('Для выбранной игры пока нет билдов.', widget.language),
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
                                _realmTr(BuildEngine.byId(b.schemaId).name, widget.language),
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
                      decoration: InputDecoration(
                        labelText: _realmTr('Внешность / описание образа', widget.language),
                      ),
                    ),
                    TextFormField(
                      controller: biography,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: _realmTr('Биография и история', widget.language),
                      ),
                    ),
                    TextFormField(
                      controller: notes,
                      maxLines: 3,
                      decoration: InputDecoration(labelText: _realmTr('Заметки', widget.language)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(_realmTr('Сохранить', widget.language)),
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

  List<GameBuild> _characterBuildRoots(List<GameBuild> builds) {
    final families = <int, List<GameBuild>>{};
    for (final build in builds) {
      final rootId = build.parentBuildId ?? build.id;
      if (rootId == null) continue;
      families.putIfAbsent(rootId, () => []).add(build);
    }
    return families.values.map((versions) {
      return versions.firstWhere(
        (version) => version.id == (version.parentBuildId ?? version.id),
        orElse: () => versions.first,
      );
    }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }

  Future<void> _openCharacterBuild(GameBuild build, RealmTheme t) async {
    final games = await GameStore.instance.games();
    Game? game;
    for (final item in games) {
      if (item.id == build.gameId) {
        game = item;
        break;
      }
    }
    if (mounted) await _viewBuild(build, game, t);
  }

  Widget _characterProgression(
    RealmTheme t,
    RealmCharacter character,
    List<GameBuild> versions,
  ) {
    final ordered = [...versions]
      ..sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    return Theme(
      data: Theme.of(context).copyWith(
        dividerColor: t.accent.withValues(alpha: .14),
        splashColor: t.accent.withValues(alpha: .08),
        highlightColor: t.accent.withValues(alpha: .05),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.only(left: 4, right: 8),
        childrenPadding: const EdgeInsets.only(left: 12, right: 4, bottom: 8),
        leading: Icon(Icons.timeline_rounded, color: t.accent, size: 19),
        title: Text(
          _realmTr('История развития · ${ordered.length} версий', widget.language),
          style: TextStyle(
            color: t.accent,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          _realmTr('От первой сохранённой версии до последней', widget.language),
          style: TextStyle(color: t.muted, fontSize: 10),
        ),
        children: [
          for (var index = 0; index < ordered.length; index++)
            Builder(
              builder: (context) {
                final version = ordered[index];
                final current = _characterStats(character, [version]);
                final previous = index == 0
                    ? <MapEntry<String, String>>[]
                    : _characterStats(character, [ordered[index - 1]]);
                final previousValues = {
                  for (final item in previous) item.key: item.value,
                };
                final changed = current
                    .where((item) => previousValues[item.key] != item.value)
                    .toList();
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: t.panel.withValues(alpha: .48),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: t.accent.withValues(alpha: .13)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: t.accent.withValues(alpha: .16),
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                color: t.accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              version.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            _diaryDate(version.updatedAt),
                            style: TextStyle(color: t.muted, fontSize: 9),
                          ),
                        ],
                      ),
                      if (current.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: changed.take(10).map((item) {
                            final oldValue = previousValues[item.key];
                            return _detailChip(
                              t,
                              oldValue == null
                                  ? '${item.key}: ${item.value}'
                                  : '${item.key}: $oldValue → ${item.value}',
                            );
                          }).toList(),
                        ),
                        if (changed.length > 10)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              _realmTr('И ещё ${changed.length - 10} изменений', widget.language),
                              style: TextStyle(color: t.muted, fontSize: 9),
                            ),
                          ),
                      ] else
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            _realmTr('В этой версии нет сохранённых характеристик.', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 10),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Future<void> _showCharacter(RealmTheme t, RealmCharacter c) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(c.name, style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 760,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (c.role.isNotEmpty) _detailChip(t, c.role),
                      if (c.gameId != null)
                        FutureBuilder<Game?>(
                          future: GameStore.instance.game(c.gameId!),
                          builder: (context, s) => s.data == null
                              ? const SizedBox.shrink()
                              : _detailChip(t, s.data!.title),
                        ),
                    ],
                  ),
                  if (c.imagePath.isNotEmpty &&
                      File(c.imagePath).existsSync()) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      height: 330,
                      decoration: BoxDecoration(
                        color: t.panel,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .22),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.file(
                        File(c.imagePath),
                        width: double.infinity,
                        height: 330,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ],
                  if (c.appearance.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      _realmTr('ОБРАЗ', widget.language),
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
                      _realmTr('БИОГРАФИЯ', widget.language),
                      style: TextStyle(color: t.accent, fontSize: 10),
                    ),
                    Text(c.biography, style: TextStyle(color: t.text)),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    _realmTr('СВЯЗАННЫЕ БИЛДЫ', widget.language),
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
                              _realmTr('ХАРАКТЕРИСТИКИ ИЗ БИЛДА', widget.language),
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
                              _realmTr('Пока нет привязанных билдов', widget.language),
                              style: TextStyle(color: t.muted),
                            ),
                          ..._characterBuildRoots(list).map((b) {
                            return FutureBuilder<List<GameBuild>>(
                              future: GameStore.instance.buildVersions(b),
                              builder: (context, versionSnapshot) {
                                final versionCount =
                                    versionSnapshot.data?.length ?? 1;
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      onTap: () => _openCharacterBuild(b, t),
                                      leading: Icon(
                                        Icons.auto_awesome_mosaic_outlined,
                                        color: t.accent,
                                      ),
                                      title: Text(
                                        b.title,
                                        style: TextStyle(
                                          color: t.text,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        _realmTr('${_realmTr(BuildEngine.byId(b.schemaId).name, widget.language)} · $versionCount ${versionCount == 1 ? 'версия' : 'версии'}', widget.language),
                                        style: TextStyle(
                                          color: t.muted,
                                          fontSize: 11,
                                        ),
                                      ),
                                      trailing: Wrap(
                                        spacing: 0,
                                        children: [
                                          if (versionCount > 1)
                                            IconButton(
                                              tooltip: _realmTr('Выбрать версию', widget.language),
                                              icon: Icon(
                                                Icons.history_rounded,
                                                color: t.accent,
                                              ),
                                              onPressed: () =>
                                                  _showBuildVersions(b, t),
                                            ),
                                          IconButton(
                                            tooltip: _realmTr('Отвязать билд', widget.language),
                                            icon: Icon(
                                              Icons.link_off,
                                              color: t.muted,
                                            ),
                                            onPressed: () async {
                                              final versions = await GameStore
                                                  .instance
                                                  .buildVersions(b);
                                              for (final version in versions) {
                                                if (version.id != null) {
                                                  await GameStore.instance
                                                      .detachBuild(
                                                        c.id!,
                                                        version.id!,
                                                      );
                                                }
                                              }
                                              update(() => refresh++);
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (versionCount > 1)
                                      _characterProgression(
                                        t,
                                        c,
                                        versionSnapshot.data ?? [b],
                                      ),
                                  ],
                                );
                              },
                            );
                          }),
                          TextButton.icon(
                            onPressed: () async {
                              await _attachCharacterBuild(t, c);
                              update(() => refresh++);
                            },
                            icon: const Icon(Icons.add_link),
                            label: Text(_realmTr('Привязать билд', widget.language)),
                          ),
                        ],
                      );
                    },
                  ),
                  if (c.gameId != null) ...[
                    const SizedBox(height: 18),
                    Divider(color: t.accent.withValues(alpha: .18)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.auto_stories_outlined,
                          color: t.accent,
                          size: 17,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _realmTr('ХРОНИКА ПЕРСОНАЖА', widget.language),
                          style: TextStyle(
                            color: t.accent,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    FutureBuilder<List<DiaryEntry>>(
                      key: ValueKey('character-history-${c.id}-$refresh'),
                      future: GameStore.instance.diaryEntries(gameId: c.gameId),
                      builder: (context, historySnapshot) {
                        final history =
                            (historySnapshot.data ?? [])
                                .where((entry) => entry.characterId == c.id)
                                .toList()
                              ..sort(
                                (a, b) => b.createdAt.compareTo(a.createdAt),
                              );
                        if (historySnapshot.connectionState ==
                            ConnectionState.waiting) {
                          return Padding(
                            padding: const EdgeInsets.all(12),
                            child: Center(
                              child: SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: t.accent,
                                ),
                              ),
                            ),
                          );
                        }
                        if (history.isEmpty) {
                          return Text(
                            _realmTr('Записей, связанных с этим персонажем, пока нет. Назначай героя в дневнике игры, чтобы собирать его историю здесь.', widget.language),
                            style: TextStyle(
                              color: t.muted,
                              fontSize: 12,
                              height: 1.5,
                            ),
                          );
                        }
                        final categories = <String, int>{};
                        for (final entry in history) {
                          categories.update(
                            entry.category,
                            (count) => count + 1,
                            ifAbsent: () => 1,
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _detailChip(t, _realmTr('${history.length} записей', widget.language)),
                                ...categories.entries
                                    .take(4)
                                    .map(
                                      (item) => _detailChip(
                                        t,
                                        '${item.key}: ${item.value}',
                                      ),
                                    ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...history
                                .take(6)
                                .map(
                                  (entry) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    visualDensity: const VisualDensity(
                                      vertical: -2,
                                    ),
                                    leading: Icon(
                                      entry.category == 'Битва'
                                          ? Icons.shield_outlined
                                          : entry.category == 'Открытие'
                                          ? Icons.auto_awesome
                                          : entry.category == 'Задание'
                                          ? Icons.flag_outlined
                                          : Icons.bookmark_outline,
                                      color: t.accent,
                                      size: 18,
                                    ),
                                    title: Text(
                                      entry.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${entry.category} · ${_diaryDate(entry.createdAt)}',
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 10,
                                      ),
                                    ),
                                    trailing: Icon(
                                      Icons.chevron_right,
                                      color: t.muted,
                                      size: 18,
                                    ),
                                    onTap: () => _showDiaryEntry(t, entry),
                                  ),
                                ),
                            if (history.length > 6)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  _realmTr('Показаны последние 6 из ${history.length}', widget.language),
                                  style: TextStyle(
                                    color: t.muted,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                  if (c.notes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _realmTr('ЗАМЕТКИ', widget.language),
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
              child: Text(_realmTr('Редактировать', widget.language)),
            ),
            if (c.gameId != null)
              OutlinedButton.icon(
                onPressed: () async {
                  final game = await GameStore.instance.game(c.gameId!);
                  if (game != null && ctx.mounted) _openGame(game, t);
                },
                icon: const Icon(Icons.videogame_asset_outlined),
                label: Text(_realmTr('Открыть игру', widget.language)),
              ),
            TextButton(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: ctx,
                  builder: (confirmContext) => AlertDialog(
                    backgroundColor: t.surface,
                    title: Text(
                      _realmTr('Удалить персонажа?', widget.language),
                      style: TextStyle(color: t.text),
                    ),
                    content: Text(
                      _realmTr('«${c.name}» будет удалён без возможности восстановления из приложения. Связанные билды и записи игры останутся. Продолжить?', widget.language),
                      style: TextStyle(color: t.muted),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(confirmContext, false),
                        child: Text(_realmTr('Отмена', widget.language)),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red.shade700,
                        ),
                        onPressed: () => Navigator.pop(confirmContext, true),
                        child: Text(_realmTr('Удалить', widget.language)),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
                await GameStore.instance.deleteCharacter(c.id!);
                if (mounted) setState(() => refresh++);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(_realmTr('Удалить', widget.language)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(_realmTr('Закрыть', widget.language)),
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
          SnackBar(content: Text(_realmTr('Для выбранной игры пока нет билдов.', widget.language))),
        );
      return;
    }
    int? selected = builds.first.id;
    final id = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(_realmTr('Привязать билд', widget.language)),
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, selected),
              child: Text(_realmTr('Привязать', widget.language)),
            ),
          ],
        ),
      ),
    );
    if (id != null) await GameStore.instance.attachBuild(c.id!, id);
  }

  Widget _overviewHome(RealmTheme t, bool compact) => FutureBuilder<List<Game>>(
    key: ValueKey('overview-redesign-$refresh'),
    future: GameStore.instance.games(),
    builder: (context, snapshot) {
      final games =
          (snapshot.data ?? <Game>[]).where((game) => !game.isHidden).toList()
            ..sort(
              (a, b) =>
                  (b.playtimeMinutes ?? 0).compareTo(a.playtimeMinutes ?? 0),
            );
      final featured = games.isEmpty ? null : games.first;
      final otherGames = games.skip(1).take(6).toList();
      final totalMinutes = games.fold<int>(
        0,
        (total, game) => total + (game.playtimeMinutes ?? 0),
      );
      final favorites = games.where((game) => game.isFavorite).length;

      Widget metric(String value, String label, String icon) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ThemeIcon(theme: t, name: icon, size: 16, opacity: .8),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: TextStyle(
                  color: t.text,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                _realmTr(label, widget.language),
                style: TextStyle(
                  color: t.muted,
                  fontSize: 9,
                  letterSpacing: .7,
                ),
              ),
            ],
          ),
        ],
      );

      Widget gameCard(Game game) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openGame(game, t),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.accent.withValues(alpha: .16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (game.headerUrl != null && game.headerUrl!.isNotEmpty)
                      Image.network(
                        game.headerUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => ColoredBox(
                          color: t.accent.withValues(alpha: .12),
                          child: Center(
                            child: ThemeIcon(
                              theme: t,
                              name: 'games',
                              size: 30,
                              opacity: .65,
                            ),
                          ),
                        ),
                      )
                    else
                      ColoredBox(
                        color: t.accent.withValues(alpha: .12),
                        child: Center(
                          child: ThemeIcon(
                            theme: t,
                            name: 'games',
                            size: 30,
                            opacity: .65,
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              t.bg.withValues(alpha: .55),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (game.isFavorite)
                      Positioned(
                        right: 10,
                        top: 10,
                        child: ThemeIcon(theme: t, name: 'favorite', size: 17),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      game.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _realmTr('${game.platform}  ·  ${(game.playtimeMinutes ?? 0) ~/ 60} ч', widget.language),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          compact ? 16 : 30,
          25,
          compact ? 16 : 30,
          32,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _realmTr('ТВОЁ ИГРОВОЕ ПРОСТРАНСТВО', widget.language),
              style: TextStyle(
                color: t.accent,
                fontSize: 10,
                letterSpacing: 2.1,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              _realmTr('Твои миры', widget.language),
              style: TextStyle(
                color: t.text,
                fontSize: compact ? 27 : 32,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              _realmTr('Всё, что ты играешь, создаёшь и исследуешь.', widget.language),
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 22),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (featured == null)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(compact ? 22 : 32),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color: t.surface,
                  border: Border.all(color: t.accent.withValues(alpha: .2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ThemeIcon(theme: t, name: 'wishes', size: 38, opacity: .8),
                    const SizedBox(height: 16),
                    Text(
                      _realmTr('Здесь начинается твоё приключение', widget.language),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      _realmTr('Добавь первую игру, чтобы собрать свою игровую коллекцию.', widget.language),
                      style: TextStyle(color: t.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: () => _addGame(t),
                      icon: ThemeIcon(theme: t, name: 'add', size: 17),
                      label: Text(_realmTr('Добавить игру', widget.language)),
                      style: FilledButton.styleFrom(
                        backgroundColor: t.accent,
                        foregroundColor: t.bg,
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                height: compact ? 260 : 300,
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  color: t.surface,
                  border: Border.all(color: t.accent.withValues(alpha: .25)),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (featured.headerUrl != null &&
                        featured.headerUrl!.isNotEmpty)
                      Image.network(
                        featured.headerUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            t.bg.withValues(alpha: .96),
                            t.bg.withValues(alpha: .78),
                            t.bg.withValues(alpha: .18),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.all(compact ? 20 : 30),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: compact ? 320 : 500,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _realmTr('ТВОЙ САМЫЙ ИГРАЕМЫЙ МИР', widget.language),
                                style: TextStyle(
                                  color: t.accent,
                                  fontSize: 10,
                                  letterSpacing: 1.8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                featured.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: compact ? 25 : 34,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                [
                                  if (featured.genre.isNotEmpty) featured.genre,
                                  featured.platform,
                                  _realmTr(_realmTr('${(featured.playtimeMinutes ?? 0) ~/ 60} ч в игре', widget.language), widget.language),
                                ].join('  ·  '),
                                maxLines: 2,
                                style: TextStyle(
                                  color: t.text.withValues(alpha: .82),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 20),
                              FilledButton.icon(
                                onPressed: () => _openGame(featured, t),
                                icon: ThemeIcon(
                                  theme: t,
                                  name: 'games',
                                  size: 17,
                                ),
                                label: Text(_realmTr('Открыть мир', widget.language)),
                                style: FilledButton.styleFrom(
                                  backgroundColor: t.accent,
                                  foregroundColor: t.bg,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                    vertical: 13,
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
              ),

            if (games.isNotEmpty) ...[
              const SizedBox(height: 18),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 14 : 22,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  color: t.surface.withValues(alpha: .72),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.accent.withValues(alpha: .13)),
                ),
                child: Wrap(
                  spacing: compact ? 20 : 34,
                  runSpacing: 14,
                  children: [
                    metric('${games.length}', 'ИГР В КОЛЛЕКЦИИ', 'games'),
                    metric('${totalMinutes ~/ 60}', 'ЧАСОВ В ИГРЕ', 'calendar'),
                    metric('$favorites', 'В ИЗБРАННОМ', 'favorite'),
                  ],
                ),
              ),
            ],

            if (otherGames.isNotEmpty) ...[
              const SizedBox(height: 28),
              Text(
                _realmTr('ЕЩЁ В ТВОЕЙ КОЛЛЕКЦИИ', widget.language),
                style: TextStyle(
                  color: t.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .7,
                ),
              ),
              const SizedBox(height: 13),
              GridView.count(
                crossAxisCount: compact ? 1 : 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: compact ? 2.7 : 1.55,
                children: otherGames.map(gameCard).toList(),
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _libraryHome(
    RealmTheme t,
    bool compact, {
    required bool showAll,
  }) => FutureBuilder<List<Game>>(
    key: ValueKey(refresh),
    future: GameStore.instance.games(includeHidden: true),
    builder: (context, s) {
      final games = s.data ?? [];
      final query = _gameQuery.trim().toLowerCase();
      final platforms =
          games
              .where((g) => g.isHidden == _showArchivedGames)
              .map((g) => g.platform.trim())
              .where((v) => v.isNotEmpty)
              .toSet()
              .toList()
            ..sort();
      final filteredGames = games.where((g) {
        final matchesQuery =
            query.isEmpty ||
            g.title.toLowerCase().contains(query) ||
            g.genre.toLowerCase().contains(query) ||
            g.platform.toLowerCase().contains(query) ||
            g.status.toLowerCase().contains(query);
        return matchesQuery &&
            (g.isHidden == _showArchivedGames) &&
            (_libraryStatus == 'Все статусы' || g.status == _libraryStatus) &&
            (_libraryPlatform ==
                    '\u0412\u0441\u0435 \u043f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u044b' ||
                g.platform == _libraryPlatform) &&
            (!_favoritesOnly || g.isFavorite) &&
            (_libraryCollectionId == null ||
                (g.id != null &&
                    (_gameCollectionMemberships[g.id!] ?? {}).contains(
                      _libraryCollectionId,
                    )));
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
      final displayedGames = filteredGames.take(_libraryVisibleLimit).toList();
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
              _realmTr('Игровая библиотека, персонажи и истории прохождения.', widget.language),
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
                _realmTr('Твоя библиотека', widget.language),
                style: TextStyle(color: t.text, fontSize: 20),
              ),
            if (!showAll) const SizedBox(height: 12),
            if (showAll) ...[
              const SizedBox(height: 18),
              TextField(
                onChanged: (value) => setState(() => _gameQuery = value),
                style: TextStyle(color: t.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: _realmTr('Поиск по названию, жанру или платформе', widget.language),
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
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(_realmTr('Игры', widget.language)),
                    icon: Icon(Icons.grid_view_rounded),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(_realmTr('Подборки', widget.language)),
                    icon: Icon(Icons.collections_bookmark_outlined),
                  ),
                ],
                selected: {_showCollectionsPage},
                onSelectionChanged: (value) => setState(() {
                  _showCollectionsPage = value.first;
                  _libraryCollectionId = null;
                }),
                showSelectedIcon: false,
              ),
              const SizedBox(height: 12),
              if (!_showCollectionsPage) ...[
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _selectionMode = !_selectionMode;
                        _selectedGameIds.clear();
                      }),
                      icon: Icon(
                        _selectionMode ? Icons.close : Icons.checklist,
                        size: 17,
                      ),
                      label: Text(
                        _selectionMode ? _realmTr('Отменить выбор', widget.language) : _realmTr('Выбрать игры', widget.language),
                      ),
                    ),
                    if (_selectionMode) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => setState(() {
                          _selectedGameIds
                            ..clear()
                            ..addAll(
                              filteredGames
                                  .where((g) => g.id != null)
                                  .map((g) => g.id!),
                            );
                        }),
                        child: Text(_realmTr('Выбрать все', widget.language)),
                      ),
                    ],
                  ],
                ),
                if (_selectionMode && _selectedGameIds.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _realmTr('Выбрано: ${_selectedGameIds.length}', widget.language),
                            style: TextStyle(
                              color: t.text,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _applyBulkGameAction(
                              games,
                              _showArchivedGames ? 'restore' : 'archive',
                              t,
                            ),
                            icon: Icon(
                              _showArchivedGames
                                  ? Icons.unarchive_outlined
                                  : Icons.archive_outlined,
                              size: 16,
                            ),
                            label: Text(
                              _showArchivedGames ? _realmTr('В библиотеку', widget.language) : _realmTr('В архив', widget.language),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _applyBulkGameAction(games, 'favorite', t),
                            icon: const Icon(Icons.star_outline, size: 16),
                            label: Text(_realmTr('В избранное', widget.language)),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                _applyBulkGameAction(games, 'unfavorite', t),
                            icon: const Icon(Icons.star_border, size: 16),
                            label: Text(_realmTr('Убрать из избранного', widget.language)),
                          ),
                          TextButton.icon(
                            onPressed: () =>
                                _applyBulkGameAction(games, 'delete', t),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: Text(_realmTr('Удалить', widget.language)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      selected: _showArchivedGames,
                      avatar: Icon(
                        _showArchivedGames
                            ? Icons.inventory_2
                            : Icons.videogame_asset_outlined,
                        size: 17,
                      ),
                      label: Text(
                        _showArchivedGames ? _realmTr('Архив', widget.language) : _realmTr('Основная библиотека', widget.language),
                      ),
                      onSelected: (value) => setState(() {
                        _showArchivedGames = value;
                        _favoritesOnly = false;
                      }),
                    ),
                    if (!_showArchivedGames)
                      FilterChip(
                        selected: _favoritesOnly,
                        avatar: Icon(
                          _favoritesOnly ? Icons.star : Icons.star_border,
                          size: 17,
                        ),
                        label: Text(_realmTr('Только избранное', widget.language)),
                        onSelected: (value) =>
                            setState(() => _favoritesOnly = value),
                      ),
                  ],
                ),
                if (_collections.isNotEmpty || showAll) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilterChip(
                        label: Text(_realmTr('Все подборки', widget.language)),
                        selected: _libraryCollectionId == null,
                        onSelected: (_) =>
                            setState(() => _libraryCollectionId = null),
                      ),
                      for (final collection in _collections)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FilterChip(
                              label: Text(collection['name'] as String),
                              selected:
                                  _libraryCollectionId == collection['id'],
                              onSelected: (_) => setState(
                                () => _libraryCollectionId =
                                    collection['id'] as int,
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: _realmTr('Управление подборкой', widget.language),
                              onSelected: (value) {
                                if (value == 'delete')
                                  _deleteGameCollection(
                                    collection['id'] as int,
                                    collection['name'] as String,
                                  );
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(_realmTr('Удалить подборку', widget.language)),
                                ),
                              ],
                              icon: const Icon(Icons.more_vert, size: 16),
                            ),
                          ],
                        ),
                      ActionChip(
                        avatar: const Icon(Icons.add, size: 16),
                        label: Text(_realmTr('Новая подборка', widget.language)),
                        onPressed: () => _createGameCollection(t),
                      ),
                    ],
                  ),
                ],
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => setState(
                        () => _showLibraryFilters = !_showLibraryFilters,
                      ),
                      icon: const Icon(Icons.tune, size: 17),
                      label: Text(
                        _showLibraryFilters ? _realmTr('Скрыть фильтры', widget.language) : _realmTr('Фильтры', widget.language),
                      ),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _realmTr('${filteredGames.length} игр', widget.language),
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                  ],
                ),
                if (_showLibraryFilters) ...[
                  const SizedBox(height: 10),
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
                          decoration: InputDecoration(
                            labelText: _realmTr('Сортировка', widget.language),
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
                                        _realmTr(v, widget.language),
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
                            ? _realmTr('По возрастанию', widget.language)
                            : _realmTr('По убыванию', widget.language),
                        onPressed: () => setState(
                          () => _libraryAscending = !_libraryAscending,
                        ),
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
                          decoration: InputDecoration(
                            labelText: _realmTr('Статус', widget.language),
                            prefixIcon: Icon(Icons.filter_list),
                          ),
                          items:
                              [
                                    'Все статусы',
                                    'Не начато',
                                    'Играю',
                                    'Пройдена',
                                    'На паузе',
                                    'Заброшена',
                                  ]
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(
                                        _realmTr(v, widget.language),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) => setState(
                            () => _libraryStatus = v ?? _libraryStatus,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 190,
                        child: DropdownButtonFormField<String>(
                          initialValue: platforms.contains(_libraryPlatform)
                              ? _libraryPlatform
                              : '\u0412\u0441\u0435 \u043f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u044b',
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _realmTr('Платформа', widget.language),
                            prefixIcon: Icon(Icons.devices),
                          ),
                          items:
                              [
                                    '\u0412\u0441\u0435 \u043f\u043b\u0430\u0442\u0444\u043e\u0440\u043c\u044b',
                                    ...platforms,
                                  ]
                                  .map(
                                    (v) => DropdownMenuItem(
                                      value: v,
                                      child: Text(
                                        _realmTr(v, widget.language),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) => setState(
                            () => _libraryPlatform = v ?? _libraryPlatform,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 170,
                        child: DropdownButtonFormField<String>(
                          initialValue: _libraryCardSize,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: _realmTr('Размер карточек', widget.language),
                            prefixIcon: Icon(Icons.grid_view),
                          ),
                          items: ['Компактный', 'Средний', 'Крупный']
                              .map(
                                (v) => DropdownMenuItem(
                                  value: v,
                                  child: Text(
                                    _realmTr(v, widget.language),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) _setLibraryCardSize(v);
                          },
                        ),
                      ),
                      if (_gameQuery.isNotEmpty ||
                          _libraryStatus != 'Все статусы' ||
                          _libraryPlatform != 'Все платформы' ||
                          _favoritesOnly)
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _gameQuery = '';
                            _libraryStatus = 'Все статусы';
                            _libraryPlatform = 'Все платформы';
                            _favoritesOnly = false;
                          }),
                          icon: const Icon(Icons.filter_alt_off, size: 16),
                          label: Text(_realmTr('Сбросить фильтры', widget.language)),
                        ),
                      Text(
                        _realmTr('${filteredGames.length} из ${games.where((g) => g.isHidden == _showArchivedGames).length}', widget.language),
                        style: TextStyle(color: t.muted, fontSize: 11),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                ],
              ],
              if (!_showCollectionsPage) ...[
                if (games.isEmpty && !_showArchivedGames)
                  _empty(t)
                else if (filteredGames.isEmpty)
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 28),
                      child: Center(
                        child: Column(
                          children: [
                            ThemeIcon(
                              theme: t,
                              name: _showArchivedGames ? 'inventory' : 'search',
                              size: 32,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _showArchivedGames
                                  ? _realmTr('Архив пока пуст', widget.language)
                                  : _realmTr('Ничего не найдено', widget.language),
                              style: TextStyle(color: t.text, fontSize: 16),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              _showArchivedGames
                                  ? _realmTr('Скрытые игры появятся здесь.', widget.language)
                                  : _realmTr('Попробуй изменить поисковый запрос.', widget.language),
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
                    showAll ? displayedGames : games.take(4).toList(),
                    compact,
                  ),
              ],
              if (showAll &&
                  filteredGames.length > displayedGames.length &&
                  !_showCollectionsPage) ...[
                const SizedBox(height: 18),
                Center(
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _libraryVisibleLimit += 36),
                    icon: const Icon(Icons.expand_more),
                    label: Text(
                      _realmTr('Показать ещё (${filteredGames.length - displayedGames.length})', widget.language),
                    ),
                  ),
                ),
              ],
            ],
            if (_showCollectionsPage) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _realmTr('Твои подборки', widget.language),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () => _createGameCollection(t),
                    icon: const Icon(Icons.add, size: 17),
                    label: Text(_realmTr('Создать', widget.language)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _realmTr('Собирай игры по настроению, жанру или планам на прохождение.', widget.language),
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
              const SizedBox(height: 16),
              if (_collections.isEmpty)
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 30,
                      horizontal: 18,
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.collections_bookmark_outlined,
                            size: 34,
                            color: t.accent,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _realmTr('Пока нет подборок', widget.language),
                            style: TextStyle(color: t.text, fontSize: 16),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _realmTr('Создай первую и добавляй в неё любимые игры.', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => _createGameCollection(t),
                            icon: const Icon(Icons.add),
                            label: Text(_realmTr('Создать подборку', widget.language)),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = (constraints.maxWidth / 260).floor().clamp(
                      1,
                      4,
                    );
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _collections.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        mainAxisExtent: 150,
                      ),
                      itemBuilder: (context, index) {
                        final collection = _collections[index];
                        final id = collection['id'] as int;
                        final name = collection['name'] as String;
                        final count = _gameCollectionMemberships.values
                            .where((ids) => ids.contains(id))
                            .length;
                        return InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => setState(() {
                            _showCollectionsPage = false;
                            _libraryCollectionId = id;
                          }),
                          child: _card(
                            t,
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.collections_bookmark_outlined,
                                        color: t.accent,
                                        size: 23,
                                      ),
                                      const Spacer(),
                                      PopupMenuButton<String>(
                                        onSelected: (value) {
                                          if (value == 'delete')
                                            _deleteGameCollection(id, name);
                                        },
                                        itemBuilder: (_) => [
                                          PopupMenuItem(
                                            value: 'delete',
                                            child: Text(_realmTr('Удалить', widget.language)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const Spacer(),
                                  Text(
                                    name,
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _realmTr('$count игр', widget.language),
                                    style: TextStyle(
                                      color: t.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
            ],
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
            onPressed: _steamBackendUnavailable
                ? _restoreSteam
                : () => _connectSteam(t),
            child: Text(
              _steamBackendUnavailable
                  ? _realmTr('Повторить проверку', widget.language)
                  : (_steamNeedsReconnect
                        ? '\u041f\u043e\u0434\u043a\u043b\u044e\u0447\u0438\u0442\u044c \u0437\u0430\u043d\u043e\u0432\u043e'
                        : '\u041f\u043e\u0434\u043a\u043b\u044e\u0447\u0438\u0442\u044c Steam'),
              style: TextStyle(color: t.accent, fontSize: 11),
            ),
          )
        else
          Wrap(
            spacing: 6,
            children: [
              FilledButton.icon(
                onPressed: _steamBusy ? null : () => _syncSteamLibrary(t),
                icon: const Icon(Icons.sync, size: 16),
                label: Text(_realmTr('Синхронизировать', widget.language)),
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
      SizedBox(
        width: 170,
        child: _paperSurface(
          t,
          padding: const EdgeInsets.all(15),
          radius: 15,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ThemeIcon(theme: t, name: icon, size: 24),
              const SizedBox(height: 12),
              Text(_realmTr(value, widget.language), style: TextStyle(color: t.text, fontSize: 22)),
              Text(
                _realmTr(label, widget.language),
                style: TextStyle(color: t.muted, fontSize: 9, letterSpacing: 1),
              ),
            ],
          ),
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
              _realmTr('Твоя коллекция пока пуста', widget.language),
              style: TextStyle(color: t.text, fontSize: 17),
            ),
            const SizedBox(height: 6),
            Text(
              _realmTr('Добавь игру вручную или подключи Steam.', widget.language),
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
            const SizedBox(height: 15),
            FilledButton.icon(
              onPressed: () => _addGame(t),
              icon: ThemeIcon(theme: t, name: 'add', size: 24),
              label: Text(_realmTr('Добавить игру', widget.language)),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _gameGrid(RealmTheme t, List<Game> games, bool compact) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardScale = switch (_libraryCardSize) {
          'Компактный' => 0.88,
          'Крупный' => 1.16,
          _ => 1.0,
        };
        final targetWidth = (compact ? 205 : 245) * cardScale;
        final columns = (constraints.maxWidth / targetWidth).floor().clamp(
          1,
          5,
        );
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: games.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: (compact ? 350 : 365) * cardScale,
          ),
          itemBuilder: (context, index) {
            final g = games[index];
            return InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: () =>
                  _selectionMode ? _toggleGameSelection(g) : _openGame(g, t),
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: t.accent.withValues(alpha: .17)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: SizedBox(
                        height: 132 * cardScale,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (g.headerUrl != null &&
                                File(g.headerUrl!).existsSync())
                              Image.file(
                                File(g.headerUrl!),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: t.panel,
                                  child: Center(
                                    child: ThemeIcon(
                                      theme: t,
                                      name: 'games',
                                      size: 34,
                                    ),
                                  ),
                                ),
                              )
                            else if (g.headerUrl != null)
                              Image.network(
                                g.headerUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: t.panel,
                                  child: Center(
                                    child: ThemeIcon(
                                      theme: t,
                                      name: 'games',
                                      size: 34,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Container(
                                color: t.panel,
                                child: Center(
                                  child: ThemeIcon(
                                    theme: t,
                                    name: 'games',
                                    size: 34,
                                  ),
                                ),
                              ),
                            if (_selectionMode)
                              Positioned(
                                top: 7,
                                left: 7,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: t.bg.withValues(alpha: .88),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _selectedGameIds.contains(g.id)
                                        ? Icons.check_circle
                                        : Icons.circle_outlined,
                                    color: _selectedGameIds.contains(g.id)
                                        ? t.accent
                                        : t.text,
                                    size: 24,
                                  ),
                                ),
                              ),
                            if (g.isFavorite)
                              Positioned(
                                top: 7,
                                right: 7,
                                child: Container(
                                  padding: const EdgeInsets.all(5),
                                  decoration: BoxDecoration(
                                    color: t.bg.withValues(alpha: .82),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.star,
                                    color: t.accent,
                                    size: 15,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 11),
                    Text(
                      g.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: t.text,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(
                          Icons.videogame_asset_outlined,
                          size: 13,
                          color: t.muted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            g.platform,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: t.muted, fontSize: 10),
                          ),
                        ),
                      ],
                    ),
                    if (g.genre.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        g.genre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.muted, fontSize: 10),
                      ),
                    ],
                    if (g.playtimeMinutes != null) ...[
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: t.accent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            g.playtimeMinutes! >= 60
                                ? (widget.language == 'en' ? '${g.playtimeMinutes! ~/ 60} h ${g.playtimeMinutes! % 60} min' : '${g.playtimeMinutes! ~/ 60} ч ${g.playtimeMinutes! % 60} мин')
                                : (widget.language == 'en' ? '${g.playtimeMinutes} min' : '${g.playtimeMinutes} мин'),
                            style: TextStyle(color: t.muted, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.isFavorite ? _realmTr('В избранном', widget.language) : ' ',
                            style: TextStyle(color: t.accent, fontSize: 10),
                          ),
                        ),
                        IconButton(
                          tooltip: _realmTr('Редактировать игру', widget.language),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _editGame(g, t),
                          icon: Icon(
                            Icons.edit_outlined,
                            color: t.muted,
                            size: 18,
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: _realmTr('Управление игрой', widget.language),
                          onSelected: (value) async {
                            if (g.id == null) return;
                            if (value == 'collections') {
                              await _manageGameCollections(g, t);
                            } else if (value == 'archive') {
                              await GameStore.instance.updateHidden(
                                g.id!,
                                true,
                              );
                              if (mounted) setState(() => refresh++);
                            } else if (value == 'restore') {
                              await GameStore.instance.updateHidden(
                                g.id!,
                                false,
                              );
                              if (mounted) setState(() => refresh++);
                            } else if (value == 'delete') {
                              await _deleteGameWithConfirmation(g, t);
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'collections',
                              child: Text(_realmTr('Добавить в подборки', widget.language)),
                            ),
                            if (!g.isHidden)
                              PopupMenuItem(
                                value: 'archive',
                                child: Text(_realmTr('Убрать в архив', widget.language)),
                              ),
                            if (g.isHidden)
                              PopupMenuItem(
                                value: 'restore',
                                child: Text(_realmTr('Вернуть в библиотеку', widget.language)),
                              ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text(_realmTr('Удалить навсегда', widget.language)),
                            ),
                          ],
                          icon: Icon(Icons.more_vert, color: t.muted, size: 19),
                        ),
                        IconButton(
                          tooltip: g.isFavorite
                              ? _realmTr('Убрать из избранного', widget.language)
                              : _realmTr('В избранное', widget.language),
                          visualDensity: VisualDensity.compact,
                          onPressed: g.id == null
                              ? null
                              : () async {
                                  await GameStore.instance.updateFavorite(
                                    g.id!,
                                    !g.isFavorite,
                                  );
                                  if (mounted) setState(() => refresh++);
                                },
                          icon: Icon(
                            g.isFavorite ? Icons.star : Icons.star_border,
                            color: g.isFavorite ? t.accent : t.muted,
                            size: 19,
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: _realmTr('Настроить запуск игры', widget.language),
                          onSelected: (value) async {
                            if (g.id == null) return;
                            if (value == 'set') {
                              final picked = await FilePicker.pickFiles(
                                type: FileType.custom,
                                allowedExtensions: ['exe'],
                              );
                              final path = picked.isEmpty
                                  ? null
                                  : picked.first.path;
                              if (path != null)
                                await GameStore.instance.updateExecutable(
                                  g.id!,
                                  path,
                                );
                            } else if (value == 'remove') {
                              await GameStore.instance.updateExecutable(
                                g.id!,
                                null,
                              );
                            }
                            if (mounted) setState(() => refresh++);
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(
                              value: 'set',
                              child: Text(
                                g.executablePath == null
                                    ? _realmTr('Выбрать EXE-файл', widget.language)
                                    : _realmTr('Изменить EXE-файл', widget.language),
                              ),
                            ),
                            if (g.executablePath != null)
                              PopupMenuItem(
                                value: 'remove',
                                child: Text(_realmTr('Убрать EXE-файл', widget.language)),
                              ),
                          ],
                          icon: Icon(Icons.settings, color: t.muted, size: 18),
                        ),
                        if (g.executablePath != null || g.steamAppId != null)
                          IconButton(
                            tooltip: _realmTr('Запустить игру', widget.language),
                            visualDensity: VisualDensity.compact,
                            onPressed: () async {
                              try {
                                if (g.steamAppId != null) {
                                  final launched = await launchUrl(
                                    Uri.parse('steam://run/${g.steamAppId}'),
                                    mode: LaunchMode.externalApplication,
                                  );
                                  if (!launched) {
                                    throw Exception(
                                      _realmTr('Steam не подтвердил запуск игры.', widget.language),
                                    );
                                  }
                                } else if (g.executablePath != null) {
                                  await Process.start(
                                    g.executablePath!,
                                    [],
                                    mode: ProcessStartMode.detached,
                                  );
                                }
                              } catch (error) {
                                if (mounted)
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        _realmTr('Не удалось запустить игру: ', widget.language) + error.toString().replaceFirst('Exception: ', ''),
                                      ),
                                    ),
                                  );
                              }
                            },
                            icon: Icon(
                              Icons.play_arrow_rounded,
                              color: t.accent,
                              size: 21,
                            ),
                          ),
                      ],
                    ),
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
                                        Icon(
                                          Icons.check,
                                          size: 16,
                                          color: t.accent,
                                        )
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
          },
        );
      },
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
                                                  : ' · ' + item.price!),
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

  void _toggleGameSelection(Game game) {
    if (game.id == null) return;
    setState(() {
      if (!_selectedGameIds.add(game.id!)) _selectedGameIds.remove(game.id!);
    });
  }

  Future<void> _applyBulkGameAction(
    List<Game> games,
    String action,
    RealmTheme t,
  ) async {
    final selected = games
        .where((g) => g.id != null && _selectedGameIds.contains(g.id))
        .toList();
    if (selected.isEmpty) return;
    if (action == 'delete') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(
            _realmTr('Удалить выбранные игры?', widget.language),
            style: TextStyle(color: t.text),
          ),
          content: Text(
            _realmTr('Будет удалено игр: ${selected.length}. Вместе с ними удалятся билды, записи дневника, достижения и игровые сессии. Персонажи сохранятся, но отвяжутся от игр. Это действие нельзя отменить.', widget.language),
            style: TextStyle(color: t.muted),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton.tonal(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_realmTr('Удалить', widget.language)),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      for (final game in selected) {
        await GameStore.instance.deleteGame(game.id!);
      }
    } else {
      for (final game in selected) {
        if (action == 'favorite')
          await GameStore.instance.updateFavorite(game.id!, true);
        if (action == 'unfavorite')
          await GameStore.instance.updateFavorite(game.id!, false);
        if (action == 'archive')
          await GameStore.instance.updateHidden(game.id!, true);
        if (action == 'restore')
          await GameStore.instance.updateHidden(game.id!, false);
      }
    }
    if (!mounted) return;
    setState(() {
      _selectedGameIds.clear();
      _selectionMode = false;
      refresh++;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_realmTr(switch (action) {
          'delete' => 'Удалено игр: ${selected.length}',
          'favorite' => 'Добавлено в избранное: ${selected.length}',
          'unfavorite' => 'Убрано из избранного: ${selected.length}',
          'archive' => 'Перемещено в архив: ${selected.length}',
          _ => 'Возвращено в библиотеку: ${selected.length}',
        }, widget.language)), 
      ),
    );
  }

  Future<void> _createGameCollection(RealmTheme t) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(_realmTr('Новая подборка', widget.language), style: TextStyle(color: t.text)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 32,
          decoration: InputDecoration(
            labelText: _realmTr('Название подборки', widget.language),
            hintText: _realmTr('Например, Сейчас прохожу', widget.language),
          ),
          onSubmitted: (_) =>
              Navigator.pop(dialogContext, controller.text.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(_realmTr('Создать', widget.language)),
          ),
        ],
      ),
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) {
      controller.dispose();
      return;
    }
    try {
      await GameStore.instance.createCollection(trimmed);
      await _loadCollections();
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(widget.language == 'en' ? 'Collection “$trimmed” created.' : 'Подборка «$trimmed» создана.')));
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_realmTr('Подборка с таким названием уже существует.', widget.language)),
          ),
        );
    }
    controller.dispose();
  }

  Future<void> _deleteGameCollection(int id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_realmTr('Удалить подборку?', widget.language)), 
        content: Text(
          _realmTr('Подборка «$name» будет удалена. Сами игры останутся в библиотеке.', widget.language),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_realmTr('Удалить', widget.language)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await GameStore.instance.deleteCollection(id);
    if (_libraryCollectionId == id) _libraryCollectionId = null;
    await _loadCollections();
    if (mounted) setState(() => refresh++);
  }

  Future<void> _manageGameCollections(Game game, RealmTheme t) async {
    if (game.id == null) return;
    final collections = await GameStore.instance.collections();
    final memberships = await GameStore.instance.collectionMemberships();
    final selected = Set<int>.from(memberships[game.id!] ?? {});
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(_realmTr('Подборки игры', widget.language), style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 360,
            child: collections.isEmpty
                ? Text(
                    _realmTr('Подборок пока нет. Создай первую, чтобы распределять игры по своим спискам.', widget.language),
                    style: TextStyle(color: t.muted),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: collections.map((collection) {
                      final id = collection['id'] as int;
                      return CheckboxListTile(
                        value: selected.contains(id),
                        title: Text(collection['name'] as String),
                        activeColor: t.accent,
                        onChanged: (value) => updateDialog(() {
                          if (value == true) {
                            selected.add(id);
                          } else {
                            selected.remove(id);
                          }
                        }),
                      );
                    }).toList(),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(_realmTr('Закрыть', widget.language)),
            ),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(dialogContext);
                await _createGameCollection(t);
                if (mounted) await _manageGameCollections(game, t);
              },
              icon: const Icon(Icons.add, size: 16),
              label: Text(_realmTr('Новая', widget.language)), 
            ),
            FilledButton(
              onPressed: () async {
                for (final collection in collections) {
                  final id = collection['id'] as int;
                  await GameStore.instance.setGameCollection(
                    game.id!,
                    id,
                    selected.contains(id),
                  );
                }
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                await _loadCollections();
                if (mounted) setState(() => refresh++);
              },
              child: Text(_realmTr('Сохранить', widget.language)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteGameWithConfirmation(Game game, RealmTheme t) async {
    if (game.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(_realmTr('Удалить игру навсегда?', widget.language), style: TextStyle(color: t.text)),
        content: Text(
          _realmTr('«${game.title}» будет удалена из библиотеки. Также будут удалены её билды, записи дневника, достижения и игровые сессии. Персонажи сохранятся, но отвяжутся от игры. Это действие нельзя отменить.', widget.language),
          style: TextStyle(color: t.muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_realmTr('Удалить навсегда', widget.language)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await GameStore.instance.deleteGame(game.id!);
      if (mounted) {
        setState(() => refresh++);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_realmTr('Игра «${game.title}» удалена.', widget.language))),
        );
      }
    }
  }

  Future<void> _editGame(Game game, RealmTheme t) async {
    final title = TextEditingController(text: game.title);
    final genre = TextEditingController(text: game.genre);
    String platform = game.platform;
    String status = game.status;
    String? coverPath = game.headerUrl;
    final platforms = <String>{
      'Steam',
      'GOG',
      'Epic Games',
      'Microsoft Store',
      'Другой PC',
      game.platform,
    }.toList();
    const statuses = [
      'Не начато',
      'Играю',
      'Пройдена',
      'На паузе',
      'Заброшена',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(_realmTr('Редактировать игру', widget.language), style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 380,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: title,
                    decoration: InputDecoration(
                      labelText: _realmTr('Название игры', widget.language),
                    ),
                  ),
                  TextField(
                    controller: genre,
                    decoration: InputDecoration(labelText: _realmTr('Жанр', widget.language)),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      if (coverPath != null && File(coverPath!).existsSync())
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(coverPath!),
                            width: 76,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        )
                      else if (coverPath != null)
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            coverPath!,
                            width: 76,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.image_outlined,
                              color: t.muted,
                              size: 28,
                            ),
                          ),
                        )
                      else
                        Icon(Icons.image_outlined, color: t.muted, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          coverPath == null
                              ? _realmTr('Обложка не выбрана', widget.language)
                              : (File(coverPath!).existsSync()
                                    ? p.basename(coverPath!)
                                     : _realmTr('Обложка Steam', widget.language)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: t.muted, fontSize: 11),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          final picked = await FilePicker.pickFiles(
                            type: FileType.image,
                          );
                          if (picked.isNotEmpty && picked.first.path != null)
                            setDialogState(() => coverPath = picked.first.path);
                        },
                        icon: const Icon(
                          Icons.photo_library_outlined,
                          size: 16,
                        ),
                        label: Text(_realmTr('Выбрать', widget.language)),
                      ),
                      if (coverPath != null)
                        IconButton(
                          tooltip: _realmTr('Сбросить обложку', widget.language),
                          onPressed: () =>
                              setDialogState(() => coverPath = null),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: platform,
                    decoration: InputDecoration(
                      labelText: _realmTr('Магазин / платформа', widget.language),
                    ),
                    items: platforms
                        .map((v) => DropdownMenuItem(value: v, child: Text(_realmTr(v, widget.language))))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => platform = v ?? platform),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: statuses.contains(status)
                        ? status
                        : statuses.first,
                    decoration: InputDecoration(labelText: _realmTr('Статус', widget.language)),
                    items: statuses
                        .map((v) => DropdownMenuItem(value: v, child: Text(_realmTr(v, widget.language))))
                        .toList(),
                    onChanged: (v) =>
                        setDialogState(() => status = v ?? status),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(_realmTr('Сохранить', widget.language)),
            ),
          ],
        ),
      ),
    );
    if (ok == true && title.text.trim().isNotEmpty && game.id != null) {
      await GameStore.instance.updateGame(
        Game(
          id: game.id,
          title: title.text.trim(),
          platform: platform,
          status: status,
          genre: genre.text.trim(),
          steamAppId: game.steamAppId,
          playtimeMinutes: game.playtimeMinutes,
          iconUrl: coverPath,
          headerUrl: coverPath,
          executablePath: game.executablePath,
          isFavorite: game.isFavorite,
        ),
      );
      if (mounted) setState(() => refresh++);
    }
    title.dispose();
    genre.dispose();
  }

  Future<void> _addGame(RealmTheme t) async {
    final title = TextEditingController(), genre = TextEditingController();
    String platform = 'Steam', status = 'Не начато';
    String? coverPath;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          backgroundColor: t.surface,
          title: Text(_realmTr('Добавить игру', widget.language), style: TextStyle(color: t.text)),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: title,
                  decoration: InputDecoration(labelText: _realmTr('Название игры', widget.language)),
                ),
                TextField(
                  controller: genre,
                  decoration: InputDecoration(labelText: _realmTr('Жанр', widget.language)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (coverPath != null && File(coverPath!).existsSync())
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          File(coverPath!),
                          width: 76,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      )
                    else
                      Icon(Icons.image_outlined, color: t.muted, size: 28),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        coverPath == null
                            ? _realmTr('Обложка не выбрана', widget.language)
                            : p.basename(coverPath!),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.muted, fontSize: 11),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final picked = await FilePicker.pickFiles(
                          type: FileType.image,
                        );
                        if (picked.isNotEmpty && picked.first.path != null)
                          setD(() => coverPath = picked.first.path);
                      },
                      icon: const Icon(Icons.photo_library_outlined, size: 16),
                      label: Text(_realmTr('Выбрать', widget.language)),
                    ),
                    if (coverPath != null)
                      IconButton(
                        onPressed: () => setD(() => coverPath = null),
                        icon: const Icon(Icons.close, size: 16),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField(
                  initialValue: platform,
                  decoration: InputDecoration(
                    labelText: _realmTr('Магазин / платформа', widget.language),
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
                            (x) => DropdownMenuItem(value: x, child: Text(_realmTr(x, widget.language))),
                          )
                          .toList(),
                  onChanged: (v) => setD(() => platform = v ?? platform),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField(
                  initialValue: status,
                  decoration: InputDecoration(labelText: _realmTr('Статус', widget.language)),
                  items:
                      [
                            'Не начато',
                            'Играю',
                            'Пройдена',
                            'На паузе',
                            'Заброшена',
                          ]
                          .map(
                            (x) => DropdownMenuItem(value: x, child: Text(_realmTr(x, widget.language))),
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(_realmTr('Сохранить', widget.language)),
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
          iconUrl: coverPath,
          headerUrl: coverPath,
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
          final query = _buildQuery.trim().toLowerCase();
          final filteredBuilds = builds.where((build) {
            final game = games.where((g) => g.id == build.gameId).firstOrNull;
            final matchesQuery =
                query.isEmpty ||
                build.title.toLowerCase().contains(query) ||
                (game?.title.toLowerCase().contains(query) ?? false);
            final matchesSchema =
                _buildSchemaFilter == _realmTr('Все шаблоны', widget.language) ||
                _realmTr(BuildEngine.byId(build.schemaId).name, widget.language) == _buildSchemaFilter;
            return matchesQuery && matchesSchema;
          }).toList()..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
          final schemaFilters = [
            _realmTr('Все шаблоны', widget.language),
            ...BuildEngine.all.map((schema) => _realmTr(schema.name, widget.language)),
          ];
          return SingleChildScrollView(
            padding: EdgeInsets.all(compact ? 18 : 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _realmTr('КОНСТРУКТОР СБОРОК', widget.language),
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 10,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _realmTr('Твои билды', widget.language),
                  style: TextStyle(color: t.text, fontSize: 29),
                ),
                const SizedBox(height: 8),
                Text(
                  _realmTr('Универсальные сборки для разных жанров и игровых систем.', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                const SizedBox(height: 22),
                _card(
                  t,
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      children: [
                        TextField(
                          onChanged: (value) =>
                              setState(() => _buildQuery = value),
                          decoration: InputDecoration(
                            prefixIcon: const Icon(Icons.search),
                            hintText: _realmTr('Поиск по билду или игре', widget.language),
                            suffixIcon: _buildQuery.isEmpty
                                ? null
                                : IconButton(
                                    onPressed: () =>
                                        setState(() => _buildQuery = ''),
                                    icon: const Icon(Icons.close),
                                  ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          initialValue:
                              schemaFilters.contains(_buildSchemaFilter)
                              ? _buildSchemaFilter
                              : _realmTr('Все шаблоны', widget.language),
                          decoration: InputDecoration(
                            labelText: _realmTr('Тип сборки', widget.language),
                          ),
                          items: schemaFilters
                              .map(
                                (name) => DropdownMenuItem(
                                  value: name,
                                  child: Text(name),
                                ),
                              )
                              .toList(),
                          onChanged: (value) => setState(
                            () => _buildSchemaFilter = value ?? _realmTr('Все шаблоны', widget.language),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            _realmTr('Показано: ${filteredBuilds.length} из ${builds.length}', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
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
                            _realmTr('Здесь пока нет билдов', widget.language),
                            style: TextStyle(color: t.text, fontSize: 17),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            _realmTr('Открой игру в библиотеке и создай первую сборку.', widget.language),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: t.muted, fontSize: 12),
                          ),
                          const SizedBox(height: 15),
                          OutlinedButton(
                            onPressed: () => setState(() => page = 1),
                            child: Text(_realmTr('Перейти в библиотеку', widget.language)),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (filteredBuilds.isEmpty)
                  _card(
                    t,
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          _realmTr('По этим условиям билды не найдены.', widget.language),
                          style: TextStyle(color: t.muted),
                        ),
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: filteredBuilds.map((build) {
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
                              game?.title ?? _realmTr('Игра удалена', widget.language),
                              style: TextStyle(color: t.muted, fontSize: 11),
                            ),
                            const SizedBox(height: 7),
                            _detailChip(
                              t,
                              BuildEngine.byId(build.schemaId).name,
                            ),
                            const SizedBox(height: 8),
                            ..._characterStats(
                                  RealmCharacter(
                                    id: -1,
                                    gameId: build.gameId,
                                    name: '',
                                    role: '',
                                    imagePath: '',
                                    biography: '',
                                    notes: '',
                                    appearance: '',
                                    attributes: '[]',
                                  ),
                                  [build],
                                )
                                .take(3)
                                .map(
                                  (stat) => Padding(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: Text(
                                      '${stat.key}: ${stat.value}',
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                            Text(
                              _realmTr('Изменён: ${build.updatedAt.toLocal().toString().substring(0, 16)}', widget.language),
                              style: TextStyle(color: t.muted, fontSize: 10),
                            ),
                            Wrap(
                              spacing: 4,
                              children: [
                                TextButton(
                                  onPressed: () => _viewBuild(build, game, t),
                                  child: const Text(
                                    '\u041e\u0442\u043a\u0440\u044b\u0442\u044c',
                                  ),
                                ),
                                TextButton(
                                  onPressed: game == null
                                      ? null
                                      : () => _editBuild(game, t, build),
                                  child: const Text(
                                    '\u0418\u0437\u043c\u0435\u043d\u0438\u0442\u044c',
                                  ),
                                ),
                              ],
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

  Widget _gameTimeline(
    RealmTheme t,
    List<DiaryEntry> diary,
    List<RealmAchievement> achievements,
    List<PlaySession> sessions,
    List<GameBuild> builds,
  ) {
    final events =
        <
          ({
            DateTime date,
            String title,
            String subtitle,
            IconData icon,
            VoidCallback? onTap,
          })
        >[];
    for (final entry in diary) {
      events.add((
        date: entry.createdAt,
        title: entry.title,
        subtitle: widget.language == 'en' ? 'Journal · ${_realmTr(entry.category, widget.language)}' : 'Дневник · ${_realmTr(entry.category, widget.language)}',
        icon: Icons.menu_book_outlined,
        onTap: () => _showDiaryEntry(t, entry),
      ));
    }
    for (final achievement in achievements.where((item) => item.achieved)) {
      if (achievement.unlockTime <= 0) continue;
      final date = DateTime.fromMillisecondsSinceEpoch(
        achievement.unlockTime * 1000,
      );
      events.add((
        date: date,
        title: achievement.title,
        subtitle: _realmTr('Получено достижение', widget.language),
        icon: Icons.emoji_events_outlined,
        onTap: () => _showAchievementDetails(t, achievement),
      ));
    }
    for (final session in sessions) {
      events.add((
        date: session.playedAt,
        title: widget.language == 'en' ? 'Play session · ${session.durationMinutes} min' : 'Игровая сессия · ${session.durationMinutes} мин',
        subtitle: session.note.isEmpty ? _realmTr('Игровая активность', widget.language) : session.note,
        icon: Icons.sports_esports_outlined,
        onTap: null,
      ));
    }
    for (final build in builds) {
      events.add((
        date: build.updatedAt,
        title: build.title,
        subtitle: _realmTr('Сохранена версия билда', widget.language),
        icon: Icons.auto_awesome_mosaic_outlined,
        onTap: () => _openCharacterBuild(build, t),
      ));
    }
    events.sort((a, b) => b.date.compareTo(a.date));
    final visible = events.take(12).toList();
    return _card(
      t,
      Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.timeline_rounded, color: t.accent, size: 19),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _realmTr('Хронология игры', widget.language),
                    style: TextStyle(
                      color: t.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                _detailChip(t, _realmTr('${events.length} событий', widget.language)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _realmTr('Дневник, достижения, игровые сессии и версии билдов', widget.language),
              style: TextStyle(color: t.muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              Text(
                _realmTr('Здесь появятся важные события прохождения.', widget.language),
                style: TextStyle(color: t.muted, fontSize: 12),
              )
            else
              ...visible.asMap().entries.map((item) {
                final event = item.value;
                return Column(
                  children: [
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: const VisualDensity(vertical: -2),
                      leading: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: t.accent.withValues(alpha: .12),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(event.icon, color: t.accent, size: 17),
                      ),
                      title: Text(
                        event.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.text,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${event.subtitle} · ${_diaryDate(event.date)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.muted, fontSize: 10),
                      ),
                      trailing: event.onTap == null
                          ? null
                          : Icon(Icons.chevron_right, color: t.muted, size: 18),
                      onTap: event.onTap,
                    ),
                    if (item.key != visible.length - 1)
                      Divider(
                        height: 1,
                        thickness: .5,
                        color: t.accent.withValues(alpha: .12),
                      ),
                  ],
                );
              }),
            if (events.length > visible.length)
              Padding(
                padding: const EdgeInsets.only(top: 7),
                child: Text(
                  _realmTr('Показаны последние ${visible.length} из ${events.length}', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 10),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _openGame(Game game, RealmTheme t) async {
    final sectionKeys = <String, GlobalKey>{
      'Персонажи': GlobalKey(),
      'Дневник': GlobalKey(),
      'Достижения': GlobalKey(),
      'Галерея': GlobalKey(),
      'Сессии': GlobalKey(),
      'Билды': GlobalKey(),
    };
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
              Positioned.fill(
                child: IgnorePointer(child: ThemeOrnaments(theme: t)),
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
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: t.accent.withValues(alpha: .22),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 245,
                                width: double.infinity,
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (game.headerUrl != null &&
                                        File(game.headerUrl!).existsSync())
                                      Image.file(
                                        File(game.headerUrl!),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: t.panel,
                                          child: Center(
                                            child: ThemeIcon(
                                              theme: t,
                                              name: 'games',
                                              size: 52,
                                            ),
                                          ),
                                        ),
                                      )
                                    else if (game.headerUrl != null)
                                      Image.network(
                                        game.headerUrl!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => Container(
                                          color: t.panel,
                                          child: Center(
                                            child: ThemeIcon(
                                              theme: t,
                                              name: 'games',
                                              size: 52,
                                            ),
                                          ),
                                        ),
                                      )
                                    else
                                      Container(
                                        color: t.panel,
                                        child: Center(
                                          child: ThemeIcon(
                                            theme: t,
                                            name: 'games',
                                            size: 52,
                                          ),
                                        ),
                                      ),
                                    Positioned.fill(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              t.bg.withValues(alpha: .92),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      left: 22,
                                      right: 22,
                                      bottom: 18,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            game.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 27,
                                              fontWeight: FontWeight.w700,
                                              shadows: const [
                                                Shadow(
                                                  blurRadius: 8,
                                                  color: Colors.black54,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 7,
                                            children: [
                                              _detailChip(t, game.platform),
                                              _detailChip(t, game.status),
                                              if (game.genre.isNotEmpty)
                                                _detailChip(t, game.genre),
                                              if (game.isFavorite)
                                                _detailChip(t, _realmTr('Избранное', widget.language)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  14,
                                  18,
                                  18,
                                ),
                                child: Wrap(
                                  spacing: 9,
                                  runSpacing: 9,
                                  children: [
                                    if (game.steamAppId != null ||
                                        game.executablePath != null)
                                      FilledButton.icon(
                                        onPressed: () async {
                                          try {
                                            if (game.steamAppId != null) {
                                              final launched = await launchUrl(
                                                Uri.parse(
                                                  'steam://run/${game.steamAppId}',
                                                ),
                                                mode: LaunchMode
                                                    .externalApplication,
                                              );
                                              if (!launched)
                                                throw Exception(
                                                  'Steam не подтвердил запуск игры.',
                                                );
                                            } else if (game.executablePath !=
                                                null) {
                                              await Process.start(
                                                game.executablePath!,
                                                [],
                                                mode: ProcessStartMode.detached,
                                              );
                                            }
                                          } catch (error) {
                                            if (mounted)
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    _realmTr('Не удалось запустить игру: ', widget.language) + error.toString().replaceFirst('Exception: ', ''),
                                                  ),
                                                ),
                                              );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.play_arrow_rounded,
                                        ),
                                        label: Text(_realmTr('Играть', widget.language)),
                                      ),
                                    OutlinedButton.icon(
                                      onPressed: game.id == null
                                          ? null
                                          : () async {
                                              await GameStore.instance
                                                  .updateFavorite(
                                                    game.id!,
                                                    !game.isFavorite,
                                                  );
                                              if (mounted)
                                                setState(() => refresh++);
                                              Navigator.pop(context);
                                              _openGame(
                                                Game(
                                                  id: game.id,
                                                  title: game.title,
                                                  platform: game.platform,
                                                  status: game.status,
                                                  genre: game.genre,
                                                  steamAppId: game.steamAppId,
                                                  playtimeMinutes:
                                                      game.playtimeMinutes,
                                                  iconUrl: game.iconUrl,
                                                  headerUrl: game.headerUrl,
                                                  executablePath:
                                                      game.executablePath,
                                                  isFavorite: !game.isFavorite,
                                                  isHidden: game.isHidden,
                                                ),
                                                t,
                                              );
                                            },
                                      icon: Icon(
                                        game.isFavorite
                                            ? Icons.star
                                            : Icons.star_border,
                                      ),
                                      label: Text(
                                        game.isFavorite
                                            ? _realmTr('Убрать из избранного', widget.language)
                                            : _realmTr('В избранное', widget.language),
                                      ),
                                    ),
                                    if (game.steamAppId != null)
                                      OutlinedButton.icon(
                                        onPressed: () => launchUrl(
                                          Uri.parse(
                                            'https://store.steampowered.com/app/${game.steamAppId}/',
                                          ),
                                          mode: LaunchMode.externalApplication,
                                        ),
                                        icon: const Icon(
                                          Icons.open_in_new,
                                          size: 17,
                                        ),
                                        label: Text(_realmTr('Страница Steam', widget.language)),
                                      ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  0,
                                  20,
                                  18,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      color: t.accent,
                                      size: 17,
                                    ),
                                    const SizedBox(width: 7),
                                    Text(
                                      game.playtimeMinutes == null
                                          ? _realmTr('Время игры не синхронизировано', widget.language)
                                          : (widget.language == 'en' ? 'On Steam: ${game.playtimeMinutes! ~/ 60} h ${game.playtimeMinutes! % 60} min' : 'В Steam: ${game.playtimeMinutes! ~/ 60} ч ${game.playtimeMinutes! % 60} мин'),
                                      style: TextStyle(
                                        color: t.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: sectionKeys.entries.map((entry) {
                            return ActionChip(
                              label: Text(_realmTr(entry.key, widget.language)),
                              backgroundColor: t.panel,
                              side: BorderSide(
                                color: t.accent.withValues(alpha: .22),
                              ),
                              labelStyle: TextStyle(
                                color: t.text,
                                fontSize: 11,
                              ),
                              onPressed: () {
                                final target = entry.value.currentContext;
                                if (target != null) {
                                  Scrollable.ensureVisible(
                                    target,
                                    duration: const Duration(milliseconds: 420),
                                    curve: Curves.easeOutCubic,
                                    alignment: .06,
                                  );
                                }
                              },
                            );
                          }).toList(),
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
                              _realmTr('${sessionMinutes ~/ 60} ч ${sessionMinutes % 60} м', widget.language),
                              'calendar',
                            ),
                          ],
                        ),
                        if (game.steamAppId != null) ...[
                          const SizedBox(height: 20),
                          _steamDetails(t, game.steamAppId!),
                        ],
                        const SizedBox(height: 12),
                        _gameTimeline(t, diary, achievements, sessions, builds),
                        const SizedBox(height: 12),
                        KeyedSubtree(
                          key: sectionKeys['Персонажи'],
                          child: _gameCharactersSection(
                            t,
                            game,
                            characters,
                            diary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        KeyedSubtree(
                          key: sectionKeys['Дневник'],
                          child: _gameSection(
                            t,
                            _realmTr('Дневник прохождения', widget.language),
                            diary.isEmpty
                                ? _realmTr('Записей пока нет.', widget.language)
                                : diary
                                      .take(4)
                                      .map(
                                        (entry) =>
                                            '${entry.title} · ${entry.createdAt.toLocal().toString().substring(0, 10)}',
                                      )
                                      .join('  •  '),
                          ),
                        ),
                        const SizedBox(height: 12),
                        KeyedSubtree(
                          key: sectionKeys['Достижения'],
                          child: _gameAchievementSection(
                            t,
                            game,
                            achievements,
                            unlocked,
                          ),
                        ),
                        const SizedBox(height: 12),
                        KeyedSubtree(
                          key: sectionKeys['Галерея'],
                          child: _gameGallerySection(t, game, diary),
                        ),
                        const SizedBox(height: 12),
                        KeyedSubtree(
                          key: sectionKeys['Сессии'],
                          child: _gameSection(
                            t,
                            _realmTr('Последние игровые сессии', widget.language),
                            sessions.isEmpty
                                ? _realmTr('Игровые сессии пока не записаны.', widget.language)
                                : sessions
                                      .take(4)
                                      .map(
                                        (session) =>
                                            widget.language == 'en' ? '${session.playedAt.toLocal().toString().substring(0, 10)} · ${session.durationMinutes} min${session.note.isEmpty ? '' : ' · ${session.note}'}' : '${session.playedAt.toLocal().toString().substring(0, 10)} · ${session.durationMinutes} мин${session.note.isEmpty ? '' : ' · ${session.note}'}',
                                      )
                                      .join('  •  '),
                          ),
                        ),
                        const SizedBox(height: 26),
                        KeyedSubtree(
                          key: sectionKeys['Билды'],
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _realmTr('Сборки игры', widget.language),
                                  style: TextStyle(color: t.text, fontSize: 20),
                                ),
                              ),
                              if (builds.length >= 2)
                                IconButton(
                                  tooltip: '\u0421\u0440\u0430\u0432\u043d\u0438\u0442\u044c \u0431\u0438\u043b\u0434\u044b',
                                  onPressed: () => _compareBuilds(t, builds),
                                  icon: Icon(
                                    Icons.compare_arrows,
                                    color: t.accent,
                                  ),
                                ),
                              IconButton(
                                tooltip: '\u0418\u043c\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u0442\u044c \u0431\u0438\u043b\u0434',
                                onPressed: () async {
                                  await _importBuild(game);
                                  if (mounted) setState(() => refresh++);
                                },
                                icon: Icon(
                                  Icons.file_upload_outlined,
                                  color: t.accent,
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
                                icon: ThemeIcon(
                                  theme: t,
                                  name: 'add',
                                  size: 17,
                                ),
                                label: Text(_realmTr('Новый билд', widget.language)),
                              ),
                            ],
                          ),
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
                                    _realmTr('Пока нет сборок для этой игры', widget.language),
                                    style: TextStyle(color: t.text),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    _realmTr('Создай первую и сохрани характеристики, экипировку и тактику.', widget.language),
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
                                          tooltip: _realmTr('Редактировать билд', widget.language),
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
                                        PopupMenuButton<String>(
                                          onSelected: (action) async {
                                            if (action == 'copy')
                                              await GameStore.instance.addBuild(
                                                GameBuild(
                                                  gameId: build.gameId,
                                                  title:
                                                      '${build.title} (\u043a\u043e\u043f\u0438\u044f)',
                                                  schemaId: build.schemaId,
                                                  data: build.data,
                                                  updatedAt: DateTime.now(),
                                                ),
                                              );
                                            if (action == 'delete') {
                                              final confirmed = await showDialog<bool>(
                                                context: context,
                                                builder: (dialogContext) =>
                                                    AlertDialog(
                                                      backgroundColor:
                                                          t.surface,
                                                      title: Text(
                                                        '\u0423\u0434\u0430\u043b\u0438\u0442\u044c \u0431\u0438\u043b\u0434?',
                                                        style: TextStyle(
                                                          color: t.text,
                                                        ),
                                                      ),
                                                      content: Text(
                                                        '\u0411\u0438\u043b\u0434 \"${build.title}\" \u0431\u0443\u0434\u0435\u0442 \u0443\u0434\u0430\u043b\u0451\u043d \u0431\u0435\u0437 \u0432\u043e\u0437\u043c\u043e\u0436\\u043d\u043e\u0441\u0442\u0438 \u0432\u043e\u0441\u0441\u0442\u0430\u043d\u043e\u0432\u043b\u0435\u043d\u0438\u044f.',
                                                        style: TextStyle(
                                                          color: t.text,
                                                        ),
                                                      ),
                                                      actions: [
                                                        TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                dialogContext,
                                                                false,
                                                              ),
                                                          child: const Text(
                                                            '\u041e\u0442\u043c\u0435\u043d\u0430',
                                                          ),
                                                        ),
                                                        FilledButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                dialogContext,
                                                                true,
                                                              ),
                                                          child: const Text(
                                                            '\u0423\u0434\u0430\u043b\u0438\u0442\u044c',
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                              );
                                              if (confirmed == true &&
                                                  build.id != null) {
                                                final deleted = await GameStore
                                                    .instance
                                                    .deleteBuild(build.id!);
                                                if (mounted) {
                                                  setState(() => refresh++);
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            deleted > 0
                                                                ? '\u0411\u0438\u043b\u0434 \u0443\u0434\u0430\u043b\u0451\u043d'
                                                                : '\u0411\u0438\u043b\u0434 \u043d\u0435 \u043d\u0430\u0439\u0434\u0435\u043d',
                                                          ),
                                                        ),
                                                      );
                                                }
                                              }
                                            }
                                            if (action == 'export')
                                              await _exportBuild(build);
                                            if (action == 'copy' && mounted)
                                              setState(() => refresh++);
                                          },
                                          itemBuilder: (_) => [
                                            PopupMenuItem(
                                              value: 'copy',
                                              child: Text(
                                                '\u0421\u043e\u0437\u0434\u0430\u0442\u044c \u043a\u043e\u043f\u0438\u044e',
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: 'export',
                                              child: Text(
                                                '\u042d\u043a\u0441\u043f\u043e\u0440\u0442 JSON',
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: 'delete',
                                              child: Text(
                                                '\u0423\u0434\u0430\u043b\u0438\u0442\u044c',
                                              ),
                                            ),
                                          ],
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
                                      _realmTr('Сохранено ${build.updatedAt.toLocal().toString().substring(0, 16)}', widget.language),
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

  Widget _gameGallerySection(RealmTheme t, Game game, List<DiaryEntry> diary) {
    final images = <({String path, String title, DateTime date})>[];
    for (final entry in diary) {
      try {
        final attachments = jsonDecode(entry.attachments) as List;
        for (final item in attachments) {
          final attachment = Map<String, dynamic>.from(item as Map);
          if (attachment['kind'] != 'image') continue;
          final path = attachment['path'] as String? ?? '';
          if (path.isEmpty || !File(path).existsSync()) continue;
          images.add((path: path, title: entry.title, date: entry.createdAt));
        }
      } catch (_) {}
    }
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
                    _realmTr('Галерея', widget.language),
                    style: TextStyle(
                      color: t.text,
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${images.length}',
                  style: TextStyle(
                    color: t.accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    await _editDiaryEntry(
                      t,
                      DiaryEntry(
                        gameId: game.id!,
                        title: _realmTr('Скриншот', widget.language),
                        content: '',
                        attachments: '[]',
                        category: 'Скриншот',
                        createdAt: DateTime.now(),
                      ),
                    );
                    if (mounted) {
                      Navigator.pop(context);
                      _openGame(game, t);
                    }
                  },
                  icon: const Icon(
                    Icons.add_photo_alternate_outlined,
                    size: 17,
                  ),
                  label: Text(_realmTr('Добавить', widget.language)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (images.isEmpty)
              Text(
                _realmTr('Здесь будут скриншоты и памятные моменты из этой игры.', widget.language),
                style: TextStyle(color: t.muted, fontSize: 12),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth > 720
                      ? 4
                      : constraints.maxWidth > 440
                      ? 3
                      : 2;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: images.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 9,
                      mainAxisSpacing: 9,
                      childAspectRatio: 1.45,
                    ),
                    itemBuilder: (context, index) {
                      final image = images[index];
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (dialogContext) => Dialog(
                            backgroundColor: t.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.file(
                                      File(image.path),
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    image.title,
                                    style: TextStyle(color: t.text),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: Text(_realmTr('Закрыть', widget.language)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(
                                File(image.path),
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => ColoredBox(
                                  color: t.panel,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: t.muted,
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.bottomCenter,
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.fromLTRB(
                                    9,
                                    20,
                                    9,
                                    7,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: .72),
                                      ],
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        image.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        _diaryDate(image.date),
                                        style: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: .78,
                                          ),
                                          fontSize: 9,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
          ],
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
                    _realmTr('Персонажи', widget.language),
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
                  tooltip: _realmTr('Добавить персонажа', widget.language),
                  onPressed: () async {
                    await _editCharacter(t, null);
                  },
                  icon: Icon(Icons.person_add_alt_1, color: t.accent),
                ),
              ],
            ),
            if (characters.isEmpty)
              Text(
                _realmTr('В этой игре пока нет персонажей. Создай первого героя, чтобы вести его историю.', widget.language),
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
                                      _realmTr('Последнее: ${history.first.title} · ${history.first.createdAt.toLocal().toString().substring(0, 10)}', widget.language),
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
                                                ? _realmTr('Нет привязанных билдов', widget.language)
                                                : _realmTr('Билды: ${linked.map((b) => b.title).join(', ')}', widget.language),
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
    var selectedFilter = _gameAchievementFilter;
    var searchQuery = '';
    return StatefulBuilder(
      builder: (context, updateFilter) {
        final filtered = achievements.where((a) {
          final matchesFilter = switch (selectedFilter) {
            'Полученные' => a.achieved,
            'Не полученные' => !a.achieved && !a.hidden,
            'Скрытые' => a.hidden,
            'Свои' => a.source == 'custom',
            _ => true,
          };
          final query = searchQuery.trim().toLowerCase();
          final matchesQuery =
              query.isEmpty ||
              a.title.toLowerCase().contains(query) ||
              a.description.toLowerCase().contains(query);
          return matchesFilter && matchesQuery;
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
                        _realmTr('Достижения', widget.language),
                        style: TextStyle(
                          color: t.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: _realmTr('Добавить своё достижение', widget.language),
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
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.sync, size: 16),
                        label: Text(
                          _steamProfile == null
                              ? (widget.language == 'en' ? 'Connect Steam' : 'Подключи Steam')
                              : (_achievementSyncing
                                    ? (widget.language == 'en' ? 'Syncing…' : 'Синхронизация…')
                                    : (widget.language == 'en' ? 'Sync' : 'Синхронизировать')), 
                        ),
                      ),
                  ],
                ),
                Text(
                  '\u041f\u043e\u043b\u0443\u0447\u0435\u043d\u043e $unlocked \u0438\u0437 ${achievements.length}',
                  style: TextStyle(color: t.muted, fontSize: 12),
                ),
                if (achievements.isNotEmpty) ...[
                  const SizedBox(height: 9),
                  LinearProgressIndicator(
                    value: unlocked / achievements.length,
                    minHeight: 5,
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  onChanged: (value) => updateFilter(() {
                    searchQuery = value;
                  }),
                  style: TextStyle(color: t.text, fontSize: 12),
                  decoration: InputDecoration(
                    hintText: _realmTr('Найти достижение…', widget.language),
                    prefixIcon: Icon(Icons.search, color: t.muted, size: 19),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    filled: true,
                    fillColor: t.panel.withValues(alpha: .55),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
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
                              label: Text(_realmTr(f, widget.language)),
                              selected: selectedFilter == f,
                              onSelected: (_) =>
                                  updateFilter(() => selectedFilter = f),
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
                if (filtered.isNotEmpty)
                  SizedBox(
                    height: filtered.length > 8 ? 350 : filtered.length * 43.0,
                    child: Scrollbar(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        padding: EdgeInsets.zero,
                        itemBuilder: (context, index) {
                          final a = filtered[index];
                          return ListTile(
                            dense: true,
                            visualDensity: const VisualDensity(vertical: -3),
                            minTileHeight: 41,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 2,
                            ),
                            leading: a.iconUrl.isNotEmpty
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Image.network(
                                      a.iconUrl,
                                      width: 29,
                                      height: 29,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Icon(
                                        a.achieved
                                            ? Icons.emoji_events
                                            : Icons.lock_outline,
                                        color: t.muted,
                                        size: 18,
                                      ),
                                    ),
                                  )
                                : Icon(
                                    a.achieved
                                        ? Icons.emoji_events
                                        : Icons.lock_outline,
                                    color: a.achieved ? t.accent : t.muted,
                                    size: 18,
                                  ),
                            title: Text(
                              a.hidden && !a.achieved
                                  ? _realmTr('Скрытое достижение', widget.language)
                                  : a.title,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              a.hidden && !a.achieved
                                  ? _realmTr('Секретное достижение', widget.language)
                                  : (a.description.isEmpty
                                        ? (a.source == 'steam'
                                              ? 'Steam'
                                              : _realmTr('Собственное', widget.language))
                                        : a.description),
                              style: TextStyle(color: t.muted, fontSize: 9),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (a.achieved)
                                  Icon(
                                    Icons.check_circle,
                                    color: t.accent,
                                    size: 16,
                                  ),
                                if (a.source == 'custom')
                                  PopupMenuButton<String>(
                                    onSelected: (v) async {
                                      if (v == 'edit') {
                                        await _editCustomAchievement(
                                          t,
                                          game,
                                          a,
                                        );
                                      } else if (v == 'delete' &&
                                          a.id != null) {
                                        await GameStore.instance
                                            .deleteAchievement(a.id!);
                                        if (mounted) setState(() => refresh++);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text(_realmTr('Изменить', widget.language)),
                                      ),
                                      PopupMenuItem(
                                        value: 'delete',
                                        child: Text(_realmTr('Удалить', widget.language)),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                            onTap: () => _showAchievementDetails(t, a),
                          );
                        },
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: .5,
                          color: t.accent.withValues(alpha: .12),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAchievementDetails(RealmTheme t, RealmAchievement a) async {
    final characters = a.characterId == null
        ? <RealmCharacter>[]
        : await GameStore.instance.characters();
    final diaryEntries = a.diaryEntryId == null
        ? <DiaryEntry>[]
        : await GameStore.instance.diaryEntries(gameId: a.gameId);
    final character = characters
        .where((item) => item.id == a.characterId)
        .firstOrNull;
    final diaryEntry = diaryEntries
        .where((item) => item.id == a.diaryEntryId)
        .firstOrNull;
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          a.hidden && !a.achieved ? _realmTr('Скрытое достижение', widget.language) : a.title,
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
                    ? _realmTr('Описание скрыто до получения достижения.', widget.language)
                    : (a.description.isEmpty
                          ? _realmTr('Описание отсутствует.', widget.language)
                          : a.description),
                style: TextStyle(color: t.muted),
              ),
              const SizedBox(height: 10),
              Text(
                a.achieved ? _realmTr('Получено', widget.language) : _realmTr('Ещё не получено', widget.language),
                style: TextStyle(
                  color: a.achieved ? t.accent : t.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (a.unlockTime > 0)
                Text(
                  _realmTr('Дата получения: ${DateTime.fromMillisecondsSinceEpoch(a.unlockTime * 1000).toLocal().toString().substring(0, 16)}', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              if (a.rarity != null)
                Text(
                  _realmTr('Редкость: ${a.rarity!.toStringAsFixed(1)}%', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 11),
                ),
              Text(
                a.source == 'steam'
                    ? _realmTr('Источник: Steam', widget.language)
                    : _realmTr('Собственное достижение', widget.language),
                style: TextStyle(color: t.muted, fontSize: 11),
              ),
              if (character != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.person_outline, color: t.accent, size: 16),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _realmTr('Персонаж: ${character.name}', widget.language),
                        style: TextStyle(color: t.text, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
              if (diaryEntry != null) ...[
                const SizedBox(height: 7),
                Row(
                  children: [
                    Icon(Icons.menu_book_outlined, color: t.accent, size: 16),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _realmTr('Дневник: ${diaryEntry.title}', widget.language),
                        style: TextStyle(color: t.text, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(_realmTr('Закрыть', widget.language)),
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
      final shortDescription = _plainSteamDescription(details.shortDescription);
      final fullDescription = _plainSteamDescription(details.description);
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
            if (shortDescription.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                shortDescription,
                style: TextStyle(color: t.text, fontSize: 13, height: 1.55),
              ),
            ],
            if (fullDescription.isNotEmpty &&
                fullDescription != shortDescription) ...[
              const SizedBox(height: 8),
              Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsets.only(bottom: 12),
                  iconColor: t.accent,
                  collapsedIconColor: t.muted,
                  title: Text(
                    _realmTr('Полное описание', widget.language),
                    style: TextStyle(
                      color: t.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  children: [
                    SelectableText(
                      fullDescription,
                      style: TextStyle(
                        color: t.muted,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (details.genres.isNotEmpty) ...[
              Text(
                '\u0416\u0410\u041D\u0420\u042B',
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
            if (details.categories.isNotEmpty) ...[
              Text(
                '\u041E\u0421\u041E\u0411\u0415\u041D\u041D\u041E\u0421\u0422\u0418',
                style: TextStyle(color: t.muted, fontSize: 9, letterSpacing: 1),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: details.categories
                    .take(12)
                    .map((x) => _detailChip(t, x))
                    .toList(),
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
                supported.join(' · '),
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
          child: Text(_realmTr(label, widget.language), style: TextStyle(color: t.muted, fontSize: 11)),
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

  Future<void> _viewBuild(GameBuild build, Game? game, RealmTheme t) async {
    final schema = BuildEngine.byId(build.schemaId);
    final values = BuildEngine.decode(build.data);
    Widget section(
      String title,
      Widget child, {
      IconData icon = Icons.auto_awesome_mosaic_outlined,
    }) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.panel.withValues(alpha: .48),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.accent.withValues(alpha: .16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: t.accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: t.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
    Widget textValue(String value) => SelectableText(
      value.trim().isEmpty ? _realmTr('Пока не заполнено', widget.language) : value,
      style: TextStyle(
        color: value.trim().isEmpty ? t.muted : t.text,
        fontSize: 13,
        height: 1.5,
      ),
    );
    Widget progression(String raw) {
      List<dynamic> phases = [];
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) phases = decoded;
      } catch (_) {}
      if (phases.isEmpty) return textValue(raw);
      final completedCount = phases
          .where((phase) => phase is Map && phase['completed'] == true)
          .length;
      final progress = completedCount / phases.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: t.accent.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      _realmTr('Прогресс прокачки', widget.language),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _realmTr('$completedCount из ${phases.length}', widget.language),
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 7,
                    backgroundColor: t.muted.withValues(alpha: .18),
                    color: t.accent,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _realmTr('${(progress * 100).round()}% завершено', widget.language),
                  style: TextStyle(color: t.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          ...phases.asMap().entries.map((entry) {
            final phase = entry.value is Map
                ? entry.value as Map
                : <dynamic, dynamic>{};
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t.accent.withValues(alpha: .16),
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${entry.key + 1}',
                          style: TextStyle(
                            color: t.accent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (entry.key < phases.length - 1)
                        Container(
                          width: 2,
                          height: 24,
                          color: t.accent.withValues(alpha: .25),
                        ),
                    ],
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: t.surface.withValues(alpha: .65),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  phase['title']?.toString().isNotEmpty == true
                                      ? phase['title'].toString()
                                      : _realmTr('Этап ${entry.key + 1}', widget.language),
                                  style: TextStyle(
                                    color: phase['completed'] == true
                                        ? t.muted
                                        : t.text,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    decoration: phase['completed'] == true
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                              if (phase['completed'] == true)
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: t.accent,
                                  size: 17,
                                ),
                            ],
                          ),
                          if ((phase['details']?.toString() ?? '')
                              .trim()
                              .isNotEmpty) ...[
                            const SizedBox(height: 6),
                            SelectableText(
                              phase['details'].toString(),
                              style: TextStyle(
                                color: t.text,
                                fontSize: 12,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      );
    }

    Widget fieldContent(BuildField field) {
      final value = values[field.key] ?? '';
      if (field.key == 'progression') return progression(value);
      if (field.type == BuildFieldType.statList) {
        List<dynamic> rows = [];
        try {
          final decoded = jsonDecode(value);
          if (decoded is List) rows = decoded;
        } catch (_) {}
        if (rows.isEmpty) return textValue(value);
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: rows
              .whereType<Map>()
              .map(
                (row) => Container(
                  constraints: const BoxConstraints(minWidth: 130),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: t.surface.withValues(alpha: .7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row['name']?.toString() ?? '',
                        style: TextStyle(color: t.muted, fontSize: 10),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        row['value']?.toString() ?? '—',
                        style: TextStyle(
                          color: t.text,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              )
              .toList(),
        );
      }
      return textValue(value);
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
        titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
        contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: t.accent.withValues(alpha: .14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.menu_book_rounded, color: t.accent),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    build.title,
                    style: TextStyle(
                      color: t.text,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _realmTr('${game?.title ?? _realmTr('Игра', widget.language)} · ${_realmTr(schema.name, widget.language)}', widget.language),
                    style: TextStyle(color: t.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 720,
          height: MediaQuery.of(dialogContext).size.height * .68,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        t.accent.withValues(alpha: .17),
                        t.panel.withValues(alpha: .6),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.auto_awesome, color: t.accent, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _realmTr('ПРОФИЛЬ СБОРКИ', widget.language),
                              style: TextStyle(
                                color: t.accent,
                                fontSize: 10,
                                letterSpacing: 1.3,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _realmTr('Обновлено: ${build.updatedAt.toLocal().toString().substring(0, 16)}', widget.language),
                              style: TextStyle(color: t.muted, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ...schema.fields
                    .where((field) => field.key != 'name')
                    .map(
                      (field) => section(
                        _realmTr(field.label, widget.language),
                        fieldContent(field),
                        icon: field.key == 'progression'
                            ? Icons.route_rounded
                            : field.type == BuildFieldType.statList
                            ? Icons.tune_rounded
                            : Icons.notes_rounded,
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _showBuildVersions(build, t);
            },
            icon: const Icon(Icons.history_rounded, size: 16),
            label: Text(_realmTr('Версии', widget.language)),
          ),
          TextButton.icon(
            onPressed: () {
              Navigator.pop(dialogContext);
              _createBuildVersion(build, t);
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: Text(_realmTr('Создать версию', widget.language)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              _exportBuild(build);
            },
            child: Text(_realmTr('Экспорт', widget.language)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (game != null) _editBuild(game, t, build);
            },
            child: Text(_realmTr('Изменить', widget.language)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_realmTr('Закрыть', widget.language)),
          ),
        ],
      ),
    );
  }

  Future<void> _createBuildVersion(GameBuild source, RealmTheme t) async {
    final versions = await GameStore.instance.buildVersions(source);
    final controller = TextEditingController(
      text: '${source.title} · ${_realmTr('Версия', widget.language)} ${versions.length + 1}',
    );
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(_realmTr('Новая версия билда', widget.language), style: TextStyle(color: t.text)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: t.text),
          decoration: InputDecoration(labelText: _realmTr('Название версии', widget.language)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(_realmTr('Создать', widget.language)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (title == null || title.isEmpty || source.id == null) return;
    final rootId = source.parentBuildId ?? source.id!;
    final newBuildId = await GameStore.instance.addBuild(
      GameBuild(
        gameId: source.gameId,
        title: title,
        schemaId: source.schemaId,
        data: source.data,
        updatedAt: DateTime.now(),
        parentBuildId: rootId,
      ),
    );
    if (source.id != null) {
      final linkedCharacters = await GameStore.instance.characterIdsForBuild(
        source.id!,
      );
      for (final characterId in linkedCharacters) {
        await GameStore.instance.attachBuild(characterId, newBuildId);
      }
    }
    if (mounted) setState(() => refresh++);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_realmTr('Создана отдельная версия «$title»', widget.language))),
      );
    }
  }

  Future<void> _showBuildVersions(GameBuild source, RealmTheme t) async {
    final versions = await GameStore.instance.buildVersions(source);
    if (!mounted) return;
    final selected = await showDialog<GameBuild>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(_realmTr('Версии билда', widget.language), style: TextStyle(color: t.text)),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: versions
                .map(
                  (version) => ListTile(
                    leading: Icon(
                      version.id == source.id
                          ? Icons.radio_button_checked
                          : Icons.history_rounded,
                      color: t.accent,
                    ),
                    title: Text(version.title, style: TextStyle(color: t.text)),
                    subtitle: Text(
                      version.updatedAt.toLocal().toString().substring(0, 16),
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                    onTap: () => Navigator.pop(dialogContext, version),
                  ),
                )
                .toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_realmTr('Закрыть', widget.language)),
          ),
        ],
      ),
    );
    if (selected != null && selected.id != source.id) {
      final games = await GameStore.instance.games();
      Game? game;
      for (final item in games) {
        if (item.id == selected.gameId) {
          game = item;
          break;
        }
      }
      if (mounted) await _viewBuild(selected, game, t);
    }
  }

  Future<void> _exportBuild(GameBuild build) async {
    final directory = await FilePicker.getDirectoryPath(
      dialogTitle: '\u041f\u0430\u043f\u043a\u0430 \u0434\u043b\u044f \u044d\u043a\u0441\u043f\u043e\u0440\u0442\u0430 \u0431\u0438\u043b\u0434\u0430',
    );
    if (directory == null) return;
    final name = build.title
        .replaceAll(RegExp(r'[^a-zA-Z0-9\u0430-\u044f\u0410-\u042f _-]'), '_')
        .trim();
    final file = File(
      p.join(directory, '${name.isEmpty ? 'build' : name}.json'),
    );
    final payload = {
      'format': 'lunora-realms-build',
      'version': 1,
      'title': build.title,
      'schemaId': build.schemaId,
      'data': jsonDecode(build.data),
      'updatedAt': build.updatedAt.toIso8601String(),
    };
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
    );
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '\u0411\u0438\u043b\u0434 \u044d\u043a\u0441\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u043d: ${file.path}',
          ),
        ),
      );
  }

  Future<void> _importBuild(Game game) async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked.isEmpty || game.id == null) return;
    try {
      final path = picked.first.path;
      if (path == null)
        throw const FormatException(
          '\u041d\u0435 \u0443\u0434\u0430\u043b\u043e\u0441\u044c \u043f\u0440\u043e\u0447\u0438\u0442\u0430\u0442\u044c \u0444\u0430\u0439\u043b',
        );
      final payload = jsonDecode(await File(path).readAsString());
      if (payload is! Map ||
          payload['format'] != 'lunora-realms-build' ||
          payload['version'] != 1 ||
          payload['data'] is! Map)
        throw const FormatException(
          '\u041d\u0435\u043f\u043e\u0434\u0434\u0435\u0440\u0436\u0438\u0432\u0430\u0435\u043c\u044b\u0439 \u0444\u043e\u0440\u043c\u0430\u0442 \u0431\u0438\u043b\u0434\u0430',
        );
      final schema = BuildEngine.byId(payload['schemaId']?.toString() ?? '');
      final values = Map<String, String>.from(
        (payload['data'] as Map).map(
          (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
        ),
      );
      if (BuildEngine.validate(schema, values).isNotEmpty)
        throw const FormatException(
          '\u041e\u0442\u0441\u0443\u0442\u0441\u0442\u0432\u0443\u0435\u0442 \u043d\u0430\u0437\u0432\u0430\u043d\u0438\u0435 \u0431\u0438\u043b\u0434\u0430',
        );
      await GameStore.instance.addBuild(
        GameBuild(
          gameId: game.id!,
          title: payload['title']?.toString() ?? values['name'] ?? '\u0418\u043c\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u043d\u043d\u044b\u0439 \u0431\u0438\u043b\u0434',
          schemaId: schema.id,
          data: BuildEngine.encode(values),
          updatedAt: DateTime.now(),
        ),
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '\u0411\u0438\u043b\u0434 \u0438\u043c\u043f\u043e\u0440\u0442\u0438\u0440\u043e\u0432\u0430\u043d',
            ),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '\u041e\u0448\u0438\u0431\u043a\u0430 \u0438\u043c\u043f\u043e\u0440\u0442\u0430: $error',
            ),
          ),
        );
    }
  }

  Future<void> _compareBuilds(RealmTheme t, List<GameBuild> builds) async {
    if (builds.length < 2) return;
    var left = builds[0];
    var right = builds[1];
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final a = BuildEngine.decode(left.data);
          final b = BuildEngine.decode(right.data);
          final fields = BuildEngine.byId(left.schemaId).fields
              .where((f) => f.key != 'name')
              .toList();
          Widget selector(
            GameBuild selected,
            ValueChanged<GameBuild> changed,
          ) => DropdownButton<GameBuild>(
            value: selected,
            isExpanded: true,
            dropdownColor: t.surface,
            items: builds
                .map(
                  (x) => DropdownMenuItem(
                    value: x,
                    child: Text(
                      x.title,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.text),
                    ),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) changed(v);
            },
          );
          String showValue(Map<String, String> values, BuildField field) {
            final v = values[field.key] ?? '';
            if (field.type == BuildFieldType.statList) {
              try {
                return (jsonDecode(v) as List)
                    .map((x) => '${x['name']}: ${x['value']}')
                    .join('\n');
              } catch (_) {}
            }
            return v;
          }

          return AlertDialog(
            backgroundColor: t.surface,
            title: Text(
              '\u0421\u0440\u0430\u0432\u043d\u0435\u043d\u0438\u0435 \u0431\u0438\u043b\u0434\u043e\u0432',
              style: TextStyle(color: t.text),
            ),
            content: SizedBox(
              width: 650,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: selector(
                            left,
                            (v) => setDialogState(() => left = v),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: selector(
                            right,
                            (v) => setDialogState(() => right = v),
                          ),
                        ),
                      ],
                    ),
                    if (left.schemaId != right.schemaId)
                      Text(
                        '\u0414\u043b\u044f \u0441\u0440\u0430\u0432\u043d\u0435\u043d\u0438\u044f \u0432\u044b\u0431\u0435\u0440\u0438 \u0431\u0438\u043b\u0434\u044b \u043e\u0434\u043d\u043e\u0433\u043e \u0448\u0430\u0431\u043b\u043e\u043d\u0430.',
                        style: TextStyle(color: t.accent),
                      )
                    else
                      ...fields.map(
                        (f) => Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.label,
                                style: TextStyle(color: t.accent, fontSize: 11),
                              ),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      showValue(a, f).isEmpty
                                          ? '\u2014'
                                          : showValue(a, f),
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      showValue(b, f).isEmpty
                                          ? '\u2014'
                                          : showValue(b, f),
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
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
  }

  Future<bool> _configureBuildAi(RealmTheme t) async {
    final controller = TextEditingController();
    final configured = (await BuildAiService.readApiKey())?.isNotEmpty == true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: t.surface,
        title: Text(
          _realmTr('Groq для генерации билдов', widget.language),
          style: TextStyle(color: t.text),
        ),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                configured
                    ? _realmTr('Ключ уже сохранён. Введи новый, чтобы заменить его.', widget.language)
                    : _realmTr('Добавь свой API-ключ Groq. Он будет храниться в защищённом хранилище устройства.', widget.language),
                style: TextStyle(color: t.muted, fontSize: 12),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: _realmTr('Ключ API Groq', widget.language),
                  hintText: 'gsk_...',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _realmTr('Ключ хранится локально. Не отправляй через генератор личные данные. Для публичного релиза понадобится серверный прокси.', widget.language),
                style: TextStyle(color: t.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        actions: [
          if (configured)
            TextButton(
              onPressed: () async {
                await BuildAiService.clearApiKey();
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              },
              child: Text(_realmTr('Удалить ключ', widget.language)),
            ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton(
            onPressed: () async {
              if (controller.text.trim().length < 20) return;
              await BuildAiService.saveApiKey(controller.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext, true);
            },
            child: Text(_realmTr('Сохранить', widget.language)),
          ),
        ],
      ),
    );
    controller.dispose();
    return saved == true;
  }

  Future<void> _generateBuildWithAi({
    required Game game,
    required BuildSchema schema,
    required Map<String, TextEditingController> controllers,
    required Map<String, List<List<TextEditingController>>> statRows,
    required Map<String, List<List<TextEditingController>>> progressionRows,
    required Map<String, List<bool>> progressionCompleted,
    required void Function(void Function()) setDialogState,
    required RealmTheme theme,
  }) async {
    if (_buildAiBusy) return;
    var apiKey = await BuildAiService.readApiKey();
    if (apiKey == null || apiKey.isEmpty) {
      final configured = await _configureBuildAi(theme);
      if (!configured) return;
      apiKey = await BuildAiService.readApiKey();
    }
    if (apiKey == null || apiKey.isEmpty) return;

    setDialogState(() => _buildAiBusy = true);
    try {
      final currentValues = <String, String>{};
      for (final field in schema.fields) {
        if (field.type == BuildFieldType.statList) {
          currentValues[field.key] = jsonEncode(
            (statRows[field.key] ?? [])
                .map(
                  (row) => {
                    'name': row[0].text.trim(),
                    'value': row[1].text.trim(),
                  },
                )
                .where((row) => (row['name'] as String).isNotEmpty)
                .toList(),
          );
        } else if (field.key == 'progression') {
          currentValues[field.key] = jsonEncode(
            (progressionRows[field.key] ?? [])
                .map(
                  (row) => {
                    'title': row[0].text.trim(),
                    'details': row[1].text.trim(),
                  },
                )
                .toList(),
          );
        } else {
          currentValues[field.key] = controllers[field.key]?.text.trim() ?? '';
        }
      }

      final generated = await BuildAiService.generate(
        apiKey: apiKey,
        gameTitle: game.title,
        genre: game.genre,
        schema: schema,
        preferences: currentValues['notes'] ?? '',
        language: widget.language,
        currentValues: currentValues,
      );

      for (final field in schema.fields) {
        final value = generated[field.key]?.toString() ?? '';
        if (field.type == BuildFieldType.statList) {
          List<dynamic> rows = [];
          try {
            final decoded = jsonDecode(value);
            if (decoded is List) rows = decoded;
          } catch (_) {}
          final target = statRows[field.key]!;
          for (final row in target) {
            for (final controller in row) {
              controller.dispose();
            }
          }
          target
            ..clear()
            ..addAll(
              rows.whereType<Map>().map(
                (row) => <TextEditingController>[
                  TextEditingController(text: row['name']?.toString() ?? ''),
                  TextEditingController(text: row['value']?.toString() ?? ''),
                ],
              ),
            );
          if (target.isEmpty)
            target.add([TextEditingController(), TextEditingController()]);
        } else if (field.key == 'progression') {
          List<dynamic> phases = [];
          try {
            final decoded = jsonDecode(value);
            if (decoded is List) phases = decoded;
          } catch (_) {}
          final target = progressionRows[field.key];
          if (target != null) {
            final completion = progressionCompleted[field.key]!;
            final previous = <String, bool>{};
            for (var i = 0; i < target.length; i++) {
              previous[target[i][0].text.trim()] = completion[i];
            }
            for (final row in target) {
              for (final c in row) {
                c.dispose();
              }
            }
            target
              ..clear()
              ..addAll(
                phases.whereType<Map>().map(
                  (phase) => <TextEditingController>[
                    TextEditingController(
                      text: phase['title']?.toString() ?? '',
                    ),
                    TextEditingController(
                      text: phase['details']?.toString() ?? '',
                    ),
                  ],
                ),
              );
            completion
              ..clear()
              ..addAll(
                phases.whereType<Map>().map(
                  (phase) =>
                      phase['completed'] == true ||
                      previous[phase['title']?.toString().trim() ?? ''] == true,
                ),
              );
            if (target.isEmpty && value.trim().isNotEmpty) {
              target.add([
                TextEditingController(text: _realmTr('План от ИИ', widget.language)),
                TextEditingController(text: value),
              ]);
              completion.add(false);
            }
            if (target.isEmpty) {
              target.add([TextEditingController(), TextEditingController()]);
              completion.add(false);
            }
          }
          controllers[field.key]?.text = value;
        } else {
          controllers[field.key]?.text = value;
        }
      }
      setDialogState(() {});
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_realmTr('Билд составлен. Проверь детали и сохрани его.', widget.language)),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _realmTr('Не удалось составить билд: ', widget.language) + _realmTr(error.toString().replaceFirst('Exception: ', ''), widget.language),
            ),
          ),
        );
    } finally {
      setDialogState(() => _buildAiBusy = false);
    }
  }

  Future<void> _editBuild(Game game, RealmTheme t, GameBuild? existing) async {
    final initialSchema = BuildEngine.byId(
      existing?.schemaId ?? BuildEngine.universal.id,
    );
    final savedValues = existing == null
        ? <String, String>{}
        : BuildEngine.decode(existing.data);
    final controllers = <String, TextEditingController>{};
    final statRows = <String, List<List<TextEditingController>>>{};
    final progressionRows = <String, List<List<TextEditingController>>>{};
    final progressionCompleted = <String, List<bool>>{};
    final rawProgression = savedValues['progression'] ?? '';
    List<dynamic> savedPhases = [];
    try {
      final decoded = jsonDecode(rawProgression);
      if (decoded is List) savedPhases = decoded;
    } catch (_) {}
    progressionRows['progression'] = savedPhases
        .whereType<Map>()
        .map(
          (phase) => <TextEditingController>[
            TextEditingController(text: phase['title']?.toString() ?? ''),
            TextEditingController(text: phase['details']?.toString() ?? ''),
          ],
        )
        .toList();
    progressionCompleted['progression'] = savedPhases
        .whereType<Map>()
        .map((phase) => phase['completed'] == true)
        .toList();
    if (progressionRows['progression']!.isEmpty) {
      progressionRows['progression']!.add([
        TextEditingController(
          text: rawProgression.isNotEmpty ? _realmTr('Текущий план', widget.language) : _realmTr('Начальный этап', widget.language),
        ),
        TextEditingController(text: rawProgression),
      ]);
      progressionCompleted['progression']!.add(false);
    }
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
    final gameCharacters = game.id == null
        ? <RealmCharacter>[]
        : (await GameStore.instance.characters())
              .where((character) => character.gameId == game.id)
              .toList();
    final selectedCharacterIds = existing?.id == null
        ? <int>{}
        : await GameStore.instance.characterIdsForBuild(existing!.id!);
    var selectedSchema = initialSchema;
    final formKey = GlobalKey<FormState>();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: t.surface,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 22,
          ),
          titlePadding: const EdgeInsets.fromLTRB(24, 22, 24, 12),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: t.accent.withValues(alpha: .13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.auto_awesome_mosaic_outlined,
                  color: t.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? _realmTr('Новый билд', widget.language) : _realmTr('Редактирование билда', widget.language),
                      style: TextStyle(
                        color: t.text,
                        fontSize: 19,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      game.title,
                      style: TextStyle(color: t.muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 760,
            height: MediaQuery.of(dialogContext).size.height * .68,
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.panel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .18),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _realmTr('ОСНОВА СБОРКИ', widget.language),
                            style: TextStyle(
                              color: t.accent,
                              fontSize: 10,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: selectedSchema.id,
                            decoration: InputDecoration(
                              labelText: _realmTr('Шаблон билда', widget.language),
                            ),
                            dropdownColor: t.surface,
                            items: BuildEngine.all
                                .map(
                                  (schema) => DropdownMenuItem(
                                    value: schema.id,
                                    child: Text(_realmTr(schema.name, widget.language)), 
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
                          Text(
                            _realmTr(selectedSchema.description, widget.language),
                            style: TextStyle(color: t.muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.panel.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .14),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _realmTr('УМНЫЙ ПОМОЩНИК', widget.language),
                            style: TextStyle(
                              color: t.accent,
                              fontSize: 10,
                              letterSpacing: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: FilledButton.icon(
                              onPressed: _buildAiBusy
                                  ? null
                                  : () => _generateBuildWithAi(
                                      game: game,
                                      schema: selectedSchema,
                                      controllers: controllers,
                                      statRows: statRows,
                                      progressionRows: progressionRows,
                                      progressionCompleted:
                                          progressionCompleted,
                                      setDialogState: setDialogState,
                                      theme: t,
                                    ),
                              icon: _buildAiBusy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.auto_awesome, size: 17),
                              label: Text(
                                _buildAiBusy
                                    ? '\u0421\u043e\u0441\u0442\u0430\u0432\u043b\u044f\u0435\u043c \u043f\u043e\u043b\u043d\u044b\u0439 \u0431\u0438\u043b\u0434...'
                                    : '\u0421\u043e\u0441\u0442\u0430\u0432\u0438\u0442\u044c \u043f\u043e\u043b\u043d\u044b\u0439 \u0431\u0438\u043b\u0434 \u0441 \u0418\u0418',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: t.panel.withValues(alpha: .48),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: t.accent.withValues(alpha: .18),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.person_pin_circle_outlined,
                                color: t.accent,
                                size: 19,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _realmTr('ПЕРСОНАЖИ', widget.language),
                                style: TextStyle(
                                  color: t.accent,
                                  fontSize: 10,
                                  letterSpacing: 1.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _realmTr('${selectedCharacterIds.length} выбрано', widget.language),
                                style: TextStyle(color: t.muted, fontSize: 10),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _realmTr('Свяжи билд с персонажами этой игры. Один билд можно назначить нескольким персонажам.', widget.language),
                            style: TextStyle(color: t.muted, fontSize: 11),
                          ),
                          if (gameCharacters.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                _realmTr('Для этой игры пока нет персонажей.', widget.language),
                                style: TextStyle(color: t.muted, fontSize: 12),
                              ),
                            )
                          else
                            ...gameCharacters.map((character) {
                              final characterId = character.id!;
                              return CheckboxListTile(
                                value: selectedCharacterIds.contains(
                                  characterId,
                                ),
                                onChanged: (checked) => setDialogState(() {
                                  if (checked == true) {
                                    selectedCharacterIds.add(characterId);
                                  } else {
                                    selectedCharacterIds.remove(characterId);
                                  }
                                }),
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                activeColor: t.accent,
                                title: Text(
                                  character.name,
                                  style: TextStyle(
                                    color: t.text,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: character.role.isEmpty
                                    ? null
                                    : Text(
                                        character.role,
                                        style: TextStyle(
                                          color: t.muted,
                                          fontSize: 10,
                                        ),
                                      ),
                              );
                            }),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _realmTr('ПАРАМЕТРЫ БИЛДА', widget.language),
                      style: TextStyle(
                        color: t.accent,
                        fontSize: 10,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...selectedSchema.fields.map((field) {
                      if (field.key == 'progression') {
                        final phases = progressionRows[field.key]!;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: t.panel.withValues(alpha: .48),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: t.accent.withValues(alpha: .18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.route_rounded,
                                    color: t.accent,
                                    size: 19,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _realmTr(field.label, widget.language),
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _realmTr('${phases.length} этапа', widget.language),
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _realmTr('Разбей развитие билда на понятные шаги. Этапы можно переставлять и дополнять.', widget.language),
                                style: TextStyle(color: t.muted, fontSize: 11),
                              ),
                              const SizedBox(height: 12),
                              ...phases.asMap().entries.map(
                                (entry) => Container(
                                  key: ValueKey('phase-${entry.key}'),
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(11),
                                  decoration: BoxDecoration(
                                    color: t.surface.withValues(alpha: .68),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: t.accent.withValues(alpha: .13),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Container(
                                            width: 26,
                                            height: 26,
                                            alignment: Alignment.center,
                                            decoration: BoxDecoration(
                                              color: t.accent.withValues(
                                                alpha: .16,
                                              ),
                                              shape: BoxShape.circle,
                                            ),
                                            child: Text(
                                              '${entry.key + 1}',
                                              style: TextStyle(
                                                color: t.accent,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: TextFormField(
                                              controller: entry.value[0],
                                              style: TextStyle(
                                                color: t.text,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                              decoration: InputDecoration(
                                                hintText: _realmTr('Название этапа, например: Раннее развитие', widget.language),
                                                isDense: true,
                                                filled: true,
                                                fillColor: t.panel.withValues(
                                                  alpha: .55,
                                                ),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 10,
                                                    ),
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(9),
                                                  borderSide: BorderSide.none,
                                                ),
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: _realmTr('Удалить этап', widget.language),
                                            visualDensity:
                                                VisualDensity.compact,
                                            onPressed: phases.length <= 1
                                                ? null
                                                : () => setDialogState(() {
                                                    final removed = phases
                                                        .removeAt(entry.key);
                                                    progressionCompleted[field
                                                            .key]!
                                                        .removeAt(entry.key);
                                                    for (final c in removed) {
                                                      c.dispose();
                                                    }
                                                  }),
                                            icon: Icon(
                                              Icons.close_rounded,
                                              color: t.muted,
                                              size: 17,
                                            ),
                                          ),
                                        ],
                                      ),
                                      CheckboxListTile(
                                        value:
                                            progressionCompleted[field
                                                .key]![entry.key],
                                        onChanged: (value) => setDialogState(
                                          () =>
                                              progressionCompleted[field
                                                      .key]![entry.key] =
                                                  value ?? false,
                                        ),
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        controlAffinity:
                                            ListTileControlAffinity.leading,
                                        activeColor: t.accent,
                                        title: Text(
                                          _realmTr('Этап завершён', widget.language),
                                          style: TextStyle(
                                            color: t.muted,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      TextFormField(
                                        controller: entry.value[1],
                                        minLines: 2,
                                        maxLines: 5,
                                        style: TextStyle(
                                          color: t.text,
                                          fontSize: 12,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: _realmTr('Уровни, характеристики, навыки, предметы и цели этого этапа', widget.language),
                                          alignLabelWithHint: true,
                                          filled: true,
                                          fillColor: t.panel.withValues(
                                            alpha: .45,
                                          ),
                                          contentPadding: const EdgeInsets.all(
                                            11,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              9,
                                            ),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      if (entry.key > 0)
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: TextButton.icon(
                                            onPressed: () => setDialogState(() {
                                              final current = phases.removeAt(
                                                entry.key,
                                              );
                                              phases.insert(
                                                entry.key - 1,
                                                current,
                                              );
                                              final completed =
                                                  progressionCompleted[field
                                                          .key]!
                                                      .removeAt(entry.key);
                                              progressionCompleted[field.key]!
                                                  .insert(
                                                    entry.key - 1,
                                                    completed,
                                                  );
                                            }),
                                            icon: Icon(
                                              Icons.arrow_upward_rounded,
                                              size: 14,
                                              color: t.accent,
                                            ),
                                            label: Text(
                                              _realmTr('Выше', widget.language),
                                              style: TextStyle(
                                                color: t.accent,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => setDialogState(() {
                                  phases.add([
                                    TextEditingController(text: _realmTr('Новый этап', widget.language)),
                                    TextEditingController(),
                                  ]);
                                  progressionCompleted[field.key]!.add(false);
                                }),
                                icon: Icon(
                                  Icons.add_rounded,
                                  color: t.accent,
                                  size: 17,
                                ),
                                label: Text(
                                  _realmTr('Добавить этап', widget.language),
                                  style: TextStyle(
                                    color: t.accent,
                                    fontSize: 12,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: t.accent.withValues(alpha: .35),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      if (field.type == BuildFieldType.statList) {
                        final rows = statRows[field.key]!;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: t.panel.withValues(alpha: .48),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: t.accent.withValues(alpha: .18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.tune_rounded,
                                    color: t.accent,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _realmTr(field.label, widget.language),
                                      style: TextStyle(
                                        color: t.text,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: t.accent.withValues(alpha: .13),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _realmTr('${rows.length} шт.', widget.language),
                                      style: TextStyle(
                                        color: t.accent,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Text(
                                _realmTr('Добавляй только те параметры, которые действительно есть в этой игре.', widget.language),
                                style: TextStyle(color: t.muted, fontSize: 11),
                              ),
                              const SizedBox(height: 12),
                              ...rows.asMap().entries.map(
                                (entry) => Container(
                                  key: ValueKey('${field.key}-${entry.key}'),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.fromLTRB(
                                    9,
                                    8,
                                    4,
                                    8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: t.surface.withValues(alpha: .65),
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: t.accent.withValues(alpha: .10),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 25,
                                        height: 25,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: t.accent.withValues(
                                            alpha: .14,
                                          ),
                                          shape: BoxShape.circle,
                                        ),
                                        child: Text(
                                          '${entry.key + 1}',
                                          style: TextStyle(
                                            color: t.accent,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        flex: 3,
                                        child: TextFormField(
                                          controller: entry.value[0],
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: _realmTr('Характеристика', widget.language),
                                            isDense: true,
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
                                                  BorderRadius.circular(9),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        flex: 2,
                                        child: TextFormField(
                                          controller: entry.value[1],
                                          style: TextStyle(
                                            color: t.text,
                                            fontSize: 12,
                                          ),
                                          decoration: InputDecoration(
                                            hintText: _realmTr('Значение', widget.language),
                                            isDense: true,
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
                                                  BorderRadius.circular(9),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: _realmTr('Удалить характеристику', widget.language),
                                        visualDensity: VisualDensity.compact,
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
                                          Icons.close_rounded,
                                          color: t.muted,
                                          size: 17,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: () => setDialogState(
                                    () => rows.add([
                                      TextEditingController(),
                                      TextEditingController(),
                                    ]),
                                  ),
                                  icon: Icon(
                                    Icons.add_rounded,
                                    color: t.accent,
                                    size: 17,
                                  ),
                                  label: Text(
                                    _realmTr('Добавить параметр', widget.language),
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 12,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                      color: t.accent.withValues(alpha: .35),
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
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
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.panel.withValues(alpha: .38),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: t.accent.withValues(alpha: .12),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _realmTr(field.label, widget.language),
                                    style: TextStyle(
                                      color: t.text,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (field.required)
                                  Text(
                                    _realmTr('ОБЯЗАТЕЛЬНО', widget.language),
                                    style: TextStyle(
                                      color: t.accent,
                                      fontSize: 9,
                                      letterSpacing: .8,
                                    ),
                                  ),
                                if (field.type == BuildFieldType.tags)
                                  Icon(
                                    Icons.sell_outlined,
                                    color: t.muted,
                                    size: 15,
                                  ),
                                if (multiline)
                                  Icon(
                                    Icons.notes_rounded,
                                    color: t.muted,
                                    size: 15,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: controllers[field.key],
                              keyboardType: field.type == BuildFieldType.number
                                  ? TextInputType.number
                                  : TextInputType.text,
                              maxLines: multiline ? 4 : 1,
                              minLines: multiline ? 2 : 1,
                              style: TextStyle(color: t.text, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: _realmTr(field.hint, widget.language),
                                alignLabelWithHint: multiline,
                                filled: true,
                                fillColor: t.surface.withValues(alpha: .58),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: t.accent.withValues(alpha: .16),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: t.accent.withValues(alpha: .12),
                                  ),
                                ),
                              ),
                              validator: field.required
                                  ? (value) =>
                                        (value == null || value.trim().isEmpty)
                                        ? _realmTr('Обязательное поле', widget.language)
                                        : null
                                  : null,
                            ),
                          ],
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
              child: Text(_realmTr('Отмена', widget.language)),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: Text(
                existing == null ? _realmTr('Сохранить билд', widget.language) : _realmTr('Сохранить изменения', widget.language),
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
        } else if (field.key == 'progression') {
          values[field.key] = jsonEncode(
            (progressionRows[field.key] ?? [])
                .asMap()
                .entries
                .where(
                  (entry) =>
                      entry.value[0].text.trim().isNotEmpty ||
                      entry.value[1].text.trim().isNotEmpty,
                )
                .map(
                  (entry) => {
                    'title': entry.value[0].text.trim(),
                    'details': entry.value[1].text.trim(),
                    'completed': progressionCompleted[field.key]![entry.key],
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
          title: values['name']!.isEmpty ? (widget.language == 'en' ? 'Untitled' : 'Без названия') : values['name']!,
          schemaId: selectedSchema.id,
          data: BuildEngine.encode(values),
          updatedAt: DateTime.now(),
          parentBuildId: existing?.parentBuildId,
        );
        final int buildId;
        if (existing == null) {
          buildId = await GameStore.instance.addBuild(build);
        } else {
          await GameStore.instance.updateBuild(build);
          buildId = existing.id!;
        }
        final previousCharacterIds = await GameStore.instance
            .characterIdsForBuild(buildId);
        for (final characterId in previousCharacterIds.difference(
          selectedCharacterIds,
        )) {
          await GameStore.instance.detachBuild(characterId, buildId);
        }
        for (final characterId in selectedCharacterIds.difference(
          previousCharacterIds,
        )) {
          await GameStore.instance.attachBuild(characterId, buildId);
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
    for (final rows in progressionRows.values) {
      for (final row in rows) {
        for (final controller in row) {
          controller.dispose();
        }
      }
    }
  }

  Widget _buildAiSettingsCard(RealmTheme t) => FutureBuilder<String?>(
    future: BuildAiService.readApiKey(),
    builder: (context, snapshot) {
      final configured = (snapshot.data ?? '').isNotEmpty;
      return _card(
        t,
        Row(
          children: [
            Icon(Icons.auto_awesome, color: t.accent, size: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.language == 'en' ? 'AI build generator' : 'ИИ-генератор билдов',
                    style: TextStyle(
                      color: t.text,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    configured
                        ? _realmTr('Groq подключён · ${BuildAiService.model}', widget.language)
                        : _realmTr('Подключи Groq API для автоматической сборки персонажей', widget.language),
                    style: TextStyle(color: t.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () async {
                await _configureBuildAi(t);
                if (mounted) setState(() {});
              },
              child: Text(
                configured
                    ? _realmTr('Настроить', widget.language)
                    : _realmTr('Подключить', widget.language),
              ),
            ),
          ],
        ),
      );
    },
  );

  Future<void> _createFullBackup() async {
    try {
      final support = await getApplicationSupportDirectory();
      final database = GameStore.instance.db;
      if (database == null) throw StateError('База данных не открыта');
      await database.rawQuery('PRAGMA wal_checkpoint(FULL)');
      final archive = Archive();
      Future<void> addFile(File file, String name) async {
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          archive.addFile(ArchiveFile(name, bytes.length, bytes));
        }
      }

      await addFile(
        File(p.join(support.path, 'lunora_realms.db')),
        'database/lunora_realms.db',
      );
      for (final folderName in ['diary_attachments', 'character_images']) {
        final folder = Directory(p.join(support.path, folderName));
        if (await folder.exists()) {
          await for (final entity in folder.list(
            recursive: true,
            followLinks: false,
          )) {
            if (entity is File) {
              final relative = p
                  .relative(entity.path, from: support.path)
                  .replaceAll('\\\\', '/');
              await addFile(entity, 'files/$relative');
            }
          }
        }
      }
      await addFile(
        File(p.join(support.path, 'shared_preferences.json')),
        'settings/shared_preferences.json',
      );
      final manifest = {
        'format': 'lunora-realms-full-backup',
        'version': 1,
        'createdAt': DateTime.now().toIso8601String(),
        'databaseVersion': 15,
        'includes': [
          'database',
          'diary_attachments',
          'character_images',
          'shared_preferences',
        ],
        'steamAuthentication': 'excluded',
      };
      final manifestBytes = utf8.encode(
        const JsonEncoder.withIndent('  ').convert(manifest),
      );
      archive.addFile(
        ArchiveFile('manifest.json', manifestBytes.length, manifestBytes),
      );
      final encoded = Uint8List.fromList(ZipEncoder().encode(archive));
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      final path = await FilePicker.saveFile(
        dialogTitle: _realmTr('Сохранить резервную копию Lunora Realms', widget.language),
        fileName: 'Lunora_Realms_Backup_$stamp.zip',
        bytes: encoded,
      );
      if (!mounted || path == null) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(widget.language == 'en' ? 'Backup created: $path' : 'Резервная копия создана: $path')));
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.language == 'en' ? 'Backup creation failed: $error' : 'Ошибка создания копии: $error')),
        );
    }
  }

  Future<void> _restoreFullBackup() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
      dialogTitle: _realmTr('Выбрать резервную копию Lunora Realms', widget.language),
    );
    if (picked.isEmpty || picked.first.path == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_realmTr('Восстановить Lunora Realms?', widget.language)),
        content: Text(
          _realmTr('Текущие данные будут заменены содержимым копии. Перед восстановлением будет создана страховочная копия текущей базы. После восстановления приложение нужно перезапустить.', widget.language),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_realmTr('Отмена', widget.language)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(_realmTr('Восстановить', widget.language)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final bytes = await File(picked.first.path!).readAsBytes();
      final decoded = ZipDecoder().decodeBytes(bytes);
      final entries = <String, List<int>>{};
      for (final item in decoded.files) {
        if (!item.isFile) continue;
        final name = item.name.replaceAll('\\\\', '/');
        if (name.startsWith('/') || name.split('/').contains('..')) {
          throw const FormatException('Архив содержит недопустимый путь');
        }
        entries[name] = item.content as List<int>;
      }
      final manifestBytes = entries['manifest.json'];
      final dbBytes = entries['database/lunora_realms.db'];
      if (manifestBytes == null || dbBytes == null) {
        throw const FormatException(
          'Это не полная резервная копия Lunora Realms',
        );
      }
      final manifest = jsonDecode(utf8.decode(manifestBytes));
      if (manifest is! Map ||
          manifest['format'] != 'lunora-realms-full-backup' ||
          manifest['version'] != 1) {
        throw const FormatException('Версия резервной копии не поддерживается');
      }
      final support = await getApplicationSupportDirectory();
      final temp = Directory(p.join(support.path, 'restore_staging'));
      if (await temp.exists()) await temp.delete(recursive: true);
      await temp.create(recursive: true);
      final stagedDb = File(p.join(temp.path, 'lunora_realms.db'));
      await stagedDb.writeAsBytes(dbBytes, flush: true);
      final checkDb = await databaseFactory.openDatabase(stagedDb.path);
      final integrity = await checkDb.rawQuery('PRAGMA integrity_check');
      await checkDb.close();
      if (integrity.isEmpty || integrity.first.values.first != 'ok') {
        throw const FormatException(
          'Резервная копия содержит повреждённую базу данных',
        );
      }
      for (final entry in entries.entries) {
        if (!entry.key.startsWith('files/')) continue;
        final relative = entry.key.substring('files/'.length);
        if (!relative.startsWith('diary_attachments/') &&
            !relative.startsWith('character_images/'))
          continue;
        final target = File(p.join(temp.path, relative));
        await target.parent.create(recursive: true);
        await target.writeAsBytes(entry.value, flush: true);
      }
      final currentDb = GameStore.instance.db;
      if (currentDb == null) throw StateError('База данных не открыта');
      await currentDb.rawQuery('PRAGMA wal_checkpoint(FULL)');
      final safetyDir = Directory(p.join(support.path, 'backups'));
      await safetyDir.create(recursive: true);
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .replaceAll('.', '-');
      await File(p.join(support.path, 'lunora_realms.db'))
          .copy(p.join(safetyDir.path, 'before_restore_$stamp.db'));
      await currentDb.close();
      GameStore.instance.db = null;
      await stagedDb.copy(p.join(support.path, 'lunora_realms.db'));
      for (final folderName in ['diary_attachments', 'character_images']) {
        final source = Directory(p.join(temp.path, folderName));
        final target = Directory(p.join(support.path, folderName));
        if (await target.exists()) await target.delete(recursive: true);
        if (await source.exists()) {
          await target.create(recursive: true);
          await for (final entity in source.list(
            recursive: true,
            followLinks: false,
          )) {
            if (entity is File) {
              final relative = p.relative(entity.path, from: source.path);
              final destination = File(p.join(target.path, relative));
              await destination.parent.create(recursive: true);
              await entity.copy(destination.path);
            }
          }
        }
      }
      final prefsBytes = entries['settings/shared_preferences.json'];
      if (prefsBytes != null) {
        await File(p.join(support.path, 'shared_preferences.json'))
            .writeAsBytes(prefsBytes, flush: true);
      }
      await GameStore.instance.init();
      if (await temp.exists()) await temp.delete(recursive: true);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _realmTr('Данные восстановлены. Перезапустите Lunora Realms, чтобы обновить все разделы.', widget.language),
            ),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.language == 'en' ? 'Failed to restore backup: $error' : 'Не удалось восстановить копию: $error')),
        );
    }
  }

  Widget _fullBackupCard(RealmTheme t) => _card(
    t,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.shield_outlined, color: t.accent),
            const SizedBox(width: 10),
            Text(
              _realmTr('Резервные копии', widget.language),
              style: TextStyle(
                color: t.text,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _realmTr('Полная копия библиотеки, персонажей, билдов, дневника, достижений, вложений и настроек. Данные Steam для входа не включаются.', widget.language),
          style: TextStyle(color: t.muted, fontSize: 12),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _createFullBackup,
              icon: const Icon(Icons.archive_outlined),
              label: Text(_realmTr('Создать копию', widget.language)),
            ),
            OutlinedButton.icon(
              onPressed: _restoreFullBackup,
              icon: const Icon(Icons.restore),
              label: Text(_realmTr('Восстановить', widget.language)),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _settings(RealmTheme t) => SingleChildScrollView(
    padding: const EdgeInsets.all(30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _card(
          t,
          Row(
            children: [
              Icon(Icons.language, color: t.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.language == 'en' ? 'App language' : 'Язык приложения',
                  style: TextStyle(color: t.text, fontWeight: FontWeight.w600),
                ),
              ),
              DropdownButton<String>(
                value: widget.language,
                dropdownColor: t.surface,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: 'ru', child: Text(_realmTr('Русский', widget.language))),
                  DropdownMenuItem(value: 'en', child: Text('English')),
                ],
                onChanged: (value) {
                  if (value != null) widget.onLanguage(value);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          widget.language == 'en' ? 'PERSONALIZATION' : 'ПЕРСОНАЛИЗАЦИЯ',
          style: TextStyle(color: t.accent, fontSize: 10, letterSpacing: 2),
        ),
        const SizedBox(height: 8),
        Text(widget.language == 'en' ? 'Appearance themes' : 'Темы оформления', style: TextStyle(color: t.text, fontSize: 27)),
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
        _fullBackupCard(t),
        const SizedBox(height: 12),
        _buildAiSettingsCard(t),
        const SizedBox(height: 12),
        _steamCard(t),
        const SizedBox(height: 12),
        _card(
          t,
          Text(
            widget.language == 'en'
                ? 'Game data is stored locally on this PC. Cloud sync is not available.'
                : 'Данные игр хранятся локально на этом ПК. Облачной синхронизации нет.',
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
        ),
      ],
    ),
  );
  Widget _card(RealmTheme t, Widget child) => _paperSurface(
    t,
    padding: const EdgeInsets.all(16),
    radius: 16,
    child: child,
  );

  Widget _paperSurface(
    RealmTheme t, {
    required Widget child,
    EdgeInsetsGeometry? padding,
    double radius = 18,
  }) => ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: t.surface,
        border: Border.all(color: t.accent.withValues(alpha: .17)),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: t.dark ? .035 : .075,
                child: Image.asset(
                  _themeTextureAsset(t),
                  fit: BoxFit.cover,
                  color: t.dark ? const Color(0xFF77717B) : null,
                  colorBlendMode: t.dark ? BlendMode.softLight : null,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: t.dark ? .035 : .055,
                child: SvgPicture.asset(
                  _themeFrameAsset(t),
                  fit: BoxFit.fill,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          if (padding == null)
            child
          else
            Padding(padding: padding, child: child),
        ],
      ),
    ),
  );
}
