import 'package:flutter_test/flutter_test.dart';
import 'package:lunora_realms/main.dart';

void main() {
  test('Lunora Realms exposes all six Lunora themes', () {
    expect(RealmTheme.all.map((theme) => theme.id).toSet().length, 6);
  });
}
