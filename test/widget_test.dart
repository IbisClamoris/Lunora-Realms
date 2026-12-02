import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lunora_realms/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Lunora Realms exposes all six Lunora themes', () {
    expect(RealmTheme.all.map((theme) => theme.id).toSet().length, 6);
  });

  test('each Lunora theme has a matching Windows icon asset', () async {
    for (final theme in RealmTheme.all) {
      final icon = await rootBundle.load('assets/icons/themes/${theme.id}.ico');
      expect(icon.lengthInBytes, greaterThan(0), reason: theme.name);
    }
  });
}
