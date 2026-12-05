import 'dart:io';

import 'package:digimon_cartas/data/old_token.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('token'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('removes the token file an earlier version left', () async {
    final file = File('${dir.path}/cardtrader_token')..writeAsStringSync('x');
    await removeOldToken(dir);
    expect(file.existsSync(), isFalse);
    await removeOldToken(dir);
  });

  test('never stops the app when it cannot be removed', () async {
    // A folder with that name makes deleting it as a file impossible.
    File('${dir.path}/cardtrader_token/keep').createSync(recursive: true);
    await expectLater(removeOldToken(dir), completes);
  });
}
