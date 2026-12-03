import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunora_realms/main.dart';
import 'package:lunora_realms/integrations/steam_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Lunora Realms exposes all six Lunora themes', () {
    expect(RealmTheme.all.map((theme) => theme.id).toSet().length, 6);
  });

  test('each theme has its own background ornaments and brand mark', () async {
    for (final theme in RealmTheme.all) {
      for (final asset in [
        theme.decor,
        theme.decorSecondary,
        theme.decorThird,
        theme.brandMark,
      ]) {
        final svg = await rootBundle.loadString(asset);
        expect(svg, contains('<svg'), reason: '${theme.name}: $asset');
      }
    }
  });

  test('each theme uses a distinct third ornament asset', () {
    final assets = RealmTheme.all.map((theme) => theme.decorThird).toSet();
    expect(assets.length, 6);
  });

  test('Moonlight uses the cool slate-blue reference palette', () {
    final moonlight = RealmTheme.all.firstWhere(
      (theme) => theme.id == 'moonlight',
    );
    expect(moonlight.bg, const Color(0xFF202B34));
    expect(moonlight.surface, const Color(0xFF2A3741));
    expect(moonlight.panel, const Color(0xFF34434D));
    expect(moonlight.accent, const Color(0xFFA8C9DD));
    expect(moonlight.text, const Color(0xFFF1F5F7));
  });

  test('all six themes have the complete Lunora visual resource kit', () async {
    const resources = {
      'botanical': {
        'backgroundDetails': ['vetochka-olivy.svg', 'puchok-trav.svg'],
        'texture': 'belaya-hlopkovaya-bumaga.png',
        'artwork': 'gerbarnaya-kompoziciya.svg',
        'divider': 's-vetochkami.svg',
        'extra': 'pechat-gerbariya.svg',
      },
      'lavender': {
        'backgroundDetails': ['vetochka-lavandy.svg', 'zasushennye-cvety.svg'],
        'texture': 'svetlaya-lavandovaya-bumaga.png',
        'artwork': 'buket-lavandy.svg',
        'divider': 's-malenkimi-cvetami.svg',
        'extra': 'cvetochnaya-pechat.svg',
      },
      'midnight': {
        'backgroundDetails': [
          'temnaya-botanicheskaya-vetv.svg',
          'poluprozrachnye-simvoly.svg',
        ],
        'texture': 'temno-sinyaya-bumaga.png',
        'artwork': 'alhimicheskiy-ornament.svg',
        'divider': 'temnye-cvety-i-listya.svg',
        'extra': 'misticheskaya-pechat.svg',
      },
      'moonlight': {
        'backgroundDetails': ['serebristye-listya.svg', 'nebolshie-zvezdy.svg'],
        'texture': 'lunno-kremovaya-bumaga.png',
        'artwork': 'sozvezdie.svg',
        'divider': 'lunnye-fazy.svg',
        'extra': 'nebesnaya-pechat.svg',
      },
      'rose_garden': {
        'backgroundDetails': ['vetochka-s-listyami.svg', 'lepestki.svg'],
        'texture': 'rozovataya-bumaga.png',
        'artwork': 'venok.svg',
        'divider': 's-butonami-i-listyami.svg',
        'extra': 'rozetka.svg',
      },
      'vintage_library': {
        'backgroundDetails': [
          'raskrytaya-kniga.svg',
          'starinnaya-zakladka.svg',
        ],
        'texture': 'starinnaya-bumaga-s-voloknami.png',
        'artwork': 'bibliotechnaya-kompoziciya.svg',
        'divider': 's-perom.svg',
        'extra': 'surguchnaya-pechat.svg',
      },
    };
    for (final theme in RealmTheme.all) {
      final kit = resources[theme.id]!;
      final texture = await rootBundle.load(
        'assets/themes/${theme.id}/textures/${kit['texture']}',
      );
      expect(texture.lengthInBytes, greaterThan(0), reason: theme.name);
      for (final path in [
        'frames/prostaya-kartochka.svg',
        'frames/dialogovoe-okno.svg',
        'decor/${kit['artwork']}',
        'dividers/${kit['divider']}',
        'extras/${kit['extra']}',
      ]) {
        final svg = await rootBundle.loadString(
          'assets/themes/${theme.id}/$path',
        );
        expect(svg, contains('<svg'), reason: '${theme.name}: $path');
      }
      for (final detail in kit['backgroundDetails'] as List<String>) {
        final svg = await rootBundle.loadString(
          'assets/themes/${theme.id}/decor/$detail',
        );
        expect(svg, contains('<svg'), reason: '${theme.name}: $detail');
      }
    }
  });

  test('each Lunora theme has a matching Windows icon asset', () async {
    for (final theme in RealmTheme.all) {
      final icon = await rootBundle.load('assets/icons/themes/${theme.id}.ico');
      expect(icon.lengthInBytes, greaterThan(0), reason: theme.name);
    }
  });

  test('all interface glyphs exist in every theme icon family', () async {
    const glyphs = [
      'reminder',
      'warning',
      'menu',
      'check',
      'view',
      'expand',
      'filter',
      'wishes',
      'add',
      'games',
      'tasks',
      'calendar',
      'diary',
      'books',
      'success',
      'study',
      'settings',
      'planner',
    ];
    for (final theme in RealmTheme.all) {
      for (final glyph in glyphs) {
        final asset = await rootBundle.loadString(
          'assets/themes/${theme.id}/icons/24/$glyph.svg',
        );
        expect(asset, contains('<svg'), reason: '${theme.name}: $glyph');
      }
    }
  });

  test('Steam game payload keeps AppID and playtime metadata', () {
    final game = SteamGame.fromJson({
      'appId': 570,
      'name': 'Dota 2',
      'playtimeMinutes': 1250,
      'playtimeTwoWeeksMinutes': 180,
      'headerUrl': 'https://example.test/header.jpg',
    });
    expect(game.appId, 570);
    expect(game.playtimeMinutes, 1250);
    expect(game.playtimeTwoWeeksMinutes, 180);
    expect(game.name, 'Dota 2');
  });

  test('Steam game details payload preserves store metadata', () {
    final details = SteamGameDetails.fromJson({
      'appId': 292030,
      'name': 'The Witcher 3',
      'type': 'game',
      'shortDescription': 'An open-world RPG.',
      'description': '<p>Long description</p>',
      'headerImage': 'https://example.test/header.jpg',
      'developers': ['CD PROJEKT RED'],
      'publishers': ['CD PROJEKT RED'],
      'releaseDate': '18 May, 2015',
      'genres': ['RPG'],
      'categories': ['Single-player'],
      'platforms': {'windows': true, 'mac': false, 'linux': true},
      'storeUrl': 'https://store.steampowered.com/app/292030/',
      'price': '19,99 в‚¬',
    });
    expect(details.appId, 292030);
    expect(details.developers, contains('CD PROJEKT RED'));
    expect(details.genres, contains('RPG'));
    expect(details.platforms['windows'], isTrue);
    expect(details.releaseDate, '18 May, 2015');
    expect(details.storeUrl, contains('/app/292030/'));
  });
  test('Steam achievement payload preserves unlock state and rarity', () {
    final set = SteamAchievementSet.fromJson({
      'appId': 292030,
      'gameName': 'The Witcher 3',
      'source': {'player': true, 'schema': true, 'global': true},
      'achievements': [
        {
          'apiName': 'ACH_TEST',
          'name': 'A Test',
          'description': 'A test achievement',
          'icon': 'https://example.test/unlocked.jpg',
          'iconGray': 'https://example.test/locked.jpg',
          'hidden': false,
          'achieved': true,
          'unlockTime': 1700000000,
          'rarity': 12.5,
        },
      ],
    });
    expect(set.appId, 292030);
    expect(set.schemaAvailable, isTrue);
    expect(set.rarityAvailable, isTrue);
    expect(set.achievements.single.name, 'A Test');
    expect(set.achievements.single.achieved, isTrue);
    expect(set.achievements.single.rarity, 12.5);
    expect(set.achievements.single.unlockTime, 1700000000);
  });

  test('Steam profile payload reads the linked account', () {
    final profile = SteamProfile.fromJson({
      'steamId': '76561198000000000',
      'personaName': 'Lunora Player',
    });
    expect(profile.steamId, '76561198000000000');
    expect(profile.personaName, 'Lunora Player');
  });
}
