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
