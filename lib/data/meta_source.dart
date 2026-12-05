import 'dart:convert';
import 'dart:io';

import '../app/recommend.dart';
import 'card_catalog.dart';

/// Deck lists from community tournaments published on Limitless.
class MetaSource {
  MetaSource({
    required this.cache,
    this.fetch = httpFetch,
    this.now = DateTime.now,
  });

  static const _base = 'https://play.limitlesstcg.com/api';
  static const _recent = Duration(days: 60);
  static const _events = 20;

  final Directory cache;
  final Fetch fetch;
  final DateTime Function() now;

  /// Lists from the largest tournaments of the last two months.
  Future<List<MetaList>> recentLists() async {
    final all = await _json(
      '$_base/tournaments?game=DCG&limit=100',
      'meta-tournaments',
    );
    final since = now().subtract(_recent);
    final recent = [
      for (final t in all)
        if (DateTime.parse(t['date'] as String).isAfter(since)) t,
    ]..sort((a, b) => (b['players'] as int).compareTo(a['players'] as int));

    final lists = <MetaList>[];
    for (final tournament in recent.take(_events)) {
      final id = tournament['id'] as String;
      final standings = await _json(
        '$_base/tournaments/$id/standings',
        'meta-$id',
      );
      for (final player in standings) {
        final decklist = player['decklist'];
        if (decklist is! Map) continue;
        final cards = <String, int>{};
        final names = <String, String>{};
        for (final section in decklist.values) {
          if (section is! List) continue;
          for (final card in section) {
            final code = '${card['set']}-${card['number']}';
            cards[code] = (cards[code] ?? 0) + (card['count'] as int);
            names[code] = card['name'] as String? ?? code;
          }
        }
        if (cards.isEmpty) continue;
        lists.add(
          MetaList(
            archetype: player['deck']?['name'] as String? ?? 'Other',
            event: tournament['name'] as String,
            cards: cards,
            names: names,
          ),
        );
      }
    }
    return lists;
  }

  /// A day-old copy is reused; offline keeps whatever was downloaded.
  Future<List<dynamic>> _json(String url, String key) async {
    final file = File('${cache.path}/$key.json');
    final cached = await file.exists();
    if (cached &&
        now().difference(await file.lastModified()) < const Duration(days: 1)) {
      return jsonDecode(await file.readAsString()) as List<dynamic>;
    }
    try {
      final body = await fetch(Uri.parse(url));
      final json = jsonDecode(body) as List<dynamic>;
      await file.writeAsString(body);
      return json;
    } on Exception {
      if (!cached) rethrow;
      return jsonDecode(await file.readAsString()) as List<dynamic>;
    }
  }
}
