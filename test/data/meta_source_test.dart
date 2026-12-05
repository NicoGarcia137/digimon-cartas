import 'dart:convert';
import 'dart:io';

import 'package:digimon_cartas/data/meta_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads deck lists of recent tournaments and skips the rest', () async {
    final cache = Directory.systemTemp.createTempSync('meta');
    addTearDown(() => cache.deleteSync(recursive: true));
    final asked = <String>[];
    final source = MetaSource(
      cache: cache,
      now: DateTime.now,
      fetch: (uri) async {
        asked.add(uri.path);
        if (uri.path == '/api/tournaments') {
          return jsonEncode([
            {
              'id': 'new',
              'name': 'Locals',
              'players': 20,
              'date': DateTime.now().toIso8601String(),
            },
            {
              'id': 'old',
              'name': 'Old',
              'players': 90,
              'date': '2020-01-01T00:00:00Z',
            },
          ]);
        }
        return jsonEncode([
          {
            'deck': {'name': 'Eosmon'},
            'decklist': {
              'digimon': [
                {'count': 40, 'name': 'Eosmon', 'set': 'BT6', 'number': '085'},
              ],
              'egg': [
                {'count': 4, 'name': 'Yokomon', 'set': 'BT1', 'number': '001'},
              ],
            },
          },
          {'deck': null, 'decklist': null},
        ]);
      },
    );
    final lists = await source.recentLists();
    expect(asked, ['/api/tournaments', '/api/tournaments/new/standings']);
    expect(lists.single.archetype, 'Eosmon');
    expect(lists.single.event, 'Locals');
    expect(lists.single.cards, {'BT6-085': 40, 'BT1-001': 4});
    expect(lists.single.names['BT6-085'], 'Eosmon');
  });
}
