import 'dart:convert';
import 'dart:io';

import '../domain/routing.dart';

/// TCGplayer reference prices in USD for one printing of a card version.
class Price {
  const Price({required this.printing, this.market, this.median});

  final String printing;
  final double? market;
  final double? median;
}

/// One sellable version of a card, such as the regular or the alternate art.
class CardVersion {
  const CardVersion({
    required this.id,
    required this.card,
    required this.label,
    this.imageUrl,
    this.prices = const [],
    this.setName = '',
    this.type = '',
    this.copyLimit = 4,
  });

  final String id;
  final CardInfo card;

  /// Product name, which tells versions apart.
  final String label;
  final String? imageUrl;
  final List<Price> prices;
  final String setName;
  final String type;

  /// Copies of this card number a deck may hold.
  final int copyLimit;
}

enum SearchBy { name, trait }

/// A card found by name or trait, before choosing a version.
class CardMatch {
  const CardMatch({
    required this.code,
    required this.name,
    required this.type,
    this.imageUrl,
  });

  final String code;
  final String name;
  final String type;
  final String? imageUrl;
}

/// Games whose sealed products can label a container.
enum Game {
  digimon(63, 'Digimon'),
  onePiece(68, 'One Piece');

  const Game(this.category, this.label);

  final int category;
  final String label;
}

class CardSet {
  const CardSet({required this.id, required this.name});

  final int id;
  final String name;
}

/// Picture of a sealed product.
class Cover {
  const Cover({required this.name, required this.imageUrl});

  final String name;
  final String imageUrl;
}

/// Everything printed on a card, for its detail sheet.
class CardDetails {
  const CardDetails({
    required this.code,
    required this.name,
    this.type = '',
    this.color = '',
    this.rarity = '',
    this.stats = const {},
    this.traits = const [],
    this.effects = const {},
  });

  final String code;
  final String name;
  final String type;
  final String color;
  final String rarity;

  /// Label to printed number, only the ones the card has.
  final Map<String, String> stats;
  final List<String> traits;

  /// Label to rules text.
  final Map<String, String> effects;
}

typedef Fetch = Future<String> Function(Uri uri);

Future<String> httpFetch(Uri uri) async {
  final client = HttpClient()..userAgent = 'digimon-cartas/1.0';
  try {
    final response = await (await client.getUrl(uri)).close();
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close();
  }
}

/// Looks cards up in the tcgcsv.com daily copy of the TCGplayer catalog.
///
/// Only the sets named like the card code are searched. Searching by name or
/// trait, and the traits tcgcsv leaves out, come from digimoncard.io.
class CardCatalog {
  CardCatalog({
    required this.cache,
    this.fetch = httpFetch,
    this.now = DateTime.now,
  });

  static const _base = 'https://tcgcsv.com/tcgplayer/63';
  static const _search = 'https://digimoncard.io/api-public/search';
  static const _maxAge = Duration(days: 1);

  /// Folder for downloaded responses.
  final Directory cache;
  final Fetch fetch;
  final DateTime Function() now;

  Future<List<CardVersion>> versions(String code) async {
    final wanted = code.trim().toUpperCase();
    final groups = await _results('$_base/groups', 'groups');
    final searched = <int>{};
    final found = <CardVersion>[];

    Future<void> search(bool Function(Map<String, dynamic> group) pick) async {
      for (final group in groups.where(pick)) {
        final id = group['groupId'] as int;
        if (!searched.add(id)) continue;
        final products = await _results('$_base/$id/products', 'products-$id');
        final matches = [
          for (final p in products)
            if (_data(p)['Number']?.split(' ').first.toUpperCase() == wanted) p,
        ];
        if (matches.isEmpty) continue;
        final prices = await _results('$_base/$id/prices', 'prices-$id');
        final setName = group['name'] as String? ?? '';
        found.addAll([
          for (final p in matches) _version(wanted, p, prices, setName),
        ]);
      }
    }

    await search((g) => _holds(g['abbreviation'] as String? ?? '', wanted));
    final extra = await _cardData(wanted);
    // Reprints live in sets named after something else, such as AD-01.
    await search((g) => _listed(g, extra.sets));
    return [
      for (final v in found)
        CardVersion(
          id: v.id,
          card: CardInfo(
            code: v.card.code,
            name: v.card.name,
            traits: {...v.card.traits, ...extra.traits}.toList(),
          ),
          label: v.label,
          imageUrl: v.imageUrl,
          prices: v.prices,
          setName: v.setName,
          type: v.type,
          copyLimit: extra.copyLimit,
        ),
    ];
  }

  /// Whether [group] is one of the [sets], or its pre-release.
  bool _listed(Map<String, dynamic> group, Set<String> sets) {
    String plain(String text) =>
        text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    final abbreviation = plain(
      (group['abbreviation'] as String? ?? '').split('_').first,
    );
    final name = plain(group['name'] as String? ?? '');
    return sets.any((set) {
      final id = plain(set.split(':').first);
      return id.isNotEmpty && (id == abbreviation || id == name);
    });
  }

  Future<List<CardSet>> sets(Game game) async => [
    for (final group in await _results(
      'https://tcgcsv.com/tcgplayer/${game.category}/groups',
      'groups-${game.category}',
    ))
      CardSet(id: group['groupId'] as int, name: group['name'] as String),
  ];

  /// Sealed products of a set: the ones without a card number.
  Future<List<Cover>> covers(Game game, int setId) async => [
    for (final p in await _results(
      'https://tcgcsv.com/tcgplayer/${game.category}/$setId/products',
      'sealed-${game.category}-$setId',
    ))
      if (!_data(p).containsKey('Number'))
        if (p['imageUrl'] case final String url)
          Cover(name: p['name'] as String, imageUrl: url),
  ];

  /// The base design of every card of a Digimon set, ordered by code.
  ///
  /// Alternate editions carry a note in parentheses, so a name without one
  /// is preferred.
  Future<List<CardMatch>> setCards(int setId) async {
    final base = <String, Map<String, dynamic>>{};
    for (final p in await _results(
      '$_base/$setId/products',
      'products-$setId',
    )) {
      final code = _data(p)['Number']?.split(' ').first.toUpperCase();
      if (code == null) continue;
      final held = base[code];
      if (held == null ||
          ((held['name'] as String).contains('(') &&
              !(p['name'] as String).contains('('))) {
        base[code] = p;
      }
    }
    return [
      for (final code in base.keys.toList()..sort())
        CardMatch(
          code: code,
          name: base[code]!['name'] as String,
          type: _data(base[code]!)['CardType'] ?? '',
          imageUrl: base[code]!['imageUrl'] as String?,
        ),
    ];
  }

  /// Null when digimoncard.io does not know the code.
  Future<CardDetails?> details(String code) async {
    final wanted = code.trim().toUpperCase();
    final List<dynamic> items;
    try {
      items = await _cards({'card': wanted});
    } on HttpException catch (error) {
      if (error.message == 'HTTP 400') return null;
      rethrow;
    }
    final card = items.where((i) => i['id'] == wanted).firstOrNull;
    if (card == null) return null;
    String text(String key) => card[key]?.toString().trim() ?? '';
    Map<String, String> present(Map<String, String> keys) => {
      for (final MapEntry(key: label, value: key) in keys.entries)
        if (text(key).isNotEmpty) label: text(key),
    };
    return CardDetails(
      code: wanted,
      name: text('name'),
      type: text('type'),
      color: [
        text('color'),
        text('color2'),
      ].where((c) => c.isNotEmpty).join(' / '),
      rarity: text('rarity').toUpperCase(),
      stats: present({
        'Level': 'level',
        'Play cost': 'play_cost',
        'Digivolve': 'evolution_cost',
        'DP': 'dp',
      }),
      traits: present({
        for (final key in [
          'form',
          'attribute',
          'digi_type',
          'digi_type2',
          'digi_type3',
          'digi_type4',
          'digi_type5',
        ])
          key: key,
      }).values.toList(),
      effects: present({
        'Effect': 'main_effect',
        'Inherited or security': 'source_effect',
        'Alternative': 'alt_effect',
      }),
    );
  }

  /// Cards whose name or trait matches [query].
  Future<List<CardMatch>> search(SearchBy by, String query) =>
      filter({by == SearchBy.name ? 'n' : 'digitype': query});

  /// Cards matching every non-empty field, named as digimoncard.io does:
  /// n, desc, color, type, level, playcost, evocost, evocolor, dp,
  /// attribute, stage, digitype.
  Future<List<CardMatch>> filter(Map<String, String> fields) async {
    final wanted = {
      for (final MapEntry(:key, :value) in fields.entries)
        if (value.trim().isNotEmpty) key: value.trim(),
    };
    if (wanted.isEmpty) return const [];
    final List<dynamic> items;
    try {
      items = await _cards(wanted);
    } on HttpException catch (error) {
      // The service answers 400 when nothing matches.
      if (error.message == 'HTTP 400') return const [];
      rethrow;
    }
    final byCode = {
      for (final item in items)
        item['id'] as String: CardMatch(
          code: item['id'] as String,
          name: item['name'] as String? ?? '',
          type: item['type'] as String? ?? '',
        ),
    };
    return byCode.values.toList();
  }

  /// Extra traits and the sets that print a code; empty when unreachable.
  Future<({Set<String> traits, Set<String> sets, int copyLimit})> _cardData(
    String code,
  ) async {
    try {
      final items = [
        for (final item in await _cards({'card': code}))
          if (item['id'] == code) item,
      ];
      // Some cards carry a rule such as "include up to 50 copies".
      final rule = RegExp(r'include up to (\d+) copies', caseSensitive: false);
      var copyLimit = 4;
      for (final item in items) {
        for (final key in ['main_effect', 'source_effect', 'alt_effect']) {
          final found = rule.firstMatch(item[key]?.toString() ?? '');
          if (found != null) copyLimit = int.parse(found[1]!);
        }
      }
      return (
        copyLimit: copyLimit,
        traits: {
          for (final item in items)
            for (final key in [
              'digi_type',
              'digi_type2',
              'digi_type3',
              'digi_type4',
              'digi_type5',
              'form',
              'attribute',
            ])
              if (item[key] case final String trait when trait.isNotEmpty)
                trait,
        },
        sets: {
          for (final item in items)
            for (final set in item['set_name'] as List? ?? const [])
              set.toString(),
        },
      );
    } on Exception {
      return (traits: const <String>{}, sets: const <String>{}, copyLimit: 4);
    }
  }

  Future<List<dynamic>> _cards(Map<String, String> fields) async {
    final url = Uri.parse(_search).replace(queryParameters: fields);
    final key = base64Url.encode(utf8.encode(url.query));
    return await _json('$url', 'cards-$key') as List<dynamic>;
  }

  /// Argentine pesos per unit of each currency, blue market sell side.
  Future<Map<String, double>> arsRates() async {
    final json = await _json(
      'https://api.bluelytics.com.ar/v2/latest',
      'dollar',
    );
    return {
      'ARS': 1,
      'USD': (json['blue']['value_sell'] as num).toDouble(),
      if (json['blue_euro']?['value_sell'] case final num euro)
        'EUR': euro.toDouble(),
    };
  }

  /// Argentine pesos per US dollar (blue market, sell side).
  Future<double> arsPerUsd() async {
    final json = await _json(
      'https://api.bluelytics.com.ar/v2/latest',
      'dollar',
    );
    return (json['blue']['value_sell'] as num).toDouble();
  }

  /// Whether the set [abbreviation] can contain [code].
  bool _holds(String abbreviation, String code) {
    final parts = RegExp(r'^([A-Z]+)(\d*)-').firstMatch(code);
    if (parts == null) return false;
    final letters = parts[1]!;
    final number = int.tryParse(parts[2]!);
    if (letters == 'P') return abbreviation == 'D-PR';
    final set = RegExp(r'^([A-Z]+)-?(\d+)(?:-(\d+))?').firstMatch(abbreviation);
    if (set == null || set[1] != letters) return false;
    if (number == null) return true;
    final low = int.parse(set[2]!);
    final high = int.parse(set[3] ?? set[2]!);
    return number >= low && number <= high;
  }

  Map<String, String> _data(Map<String, dynamic> product) => {
    for (final item in product['extendedData'] as List? ?? const [])
      item['name'] as String: item['value'].toString(),
  };

  CardVersion _version(
    String code,
    Map<String, dynamic> product,
    List<Map<String, dynamic>> prices,
    String setName,
  ) {
    final data = _data(product);
    final label = product['name'] as String;
    return CardVersion(
      id: '${product['productId']}',
      card: CardInfo(
        code: code,
        name: label
            .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
            .replaceAll(' - $code', '')
            .trim(),
        traits: [
          for (final key in ['DigimonType', 'DigimonForm', 'DigimonAttribute'])
            ...?data[key]?.split('/').map((t) => t.trim()),
        ],
      ),
      label: label,
      imageUrl: product['imageUrl'] as String?,
      setName: setName,
      type: data['CardType'] ?? '',
      prices: [
        for (final price in prices)
          if (price['productId'] == product['productId'])
            Price(
              printing: price['subTypeName'] as String,
              market: (price['marketPrice'] as num?)?.toDouble(),
              median: (price['midPrice'] as num?)?.toDouble(),
            ),
      ],
    );
  }

  Future<List<Map<String, dynamic>>> _results(String url, String key) async =>
      ((await _json(url, key))['results'] as List).cast();

  /// Returns a fresh cached copy, else downloads; offline keeps the old copy.
  Future<dynamic> _json(String url, String key) async {
    final file = File('${cache.path}/$key.json');
    final cached = await file.exists();
    if (cached && now().difference(await file.lastModified()) < _maxAge) {
      return jsonDecode(await file.readAsString());
    }
    try {
      final body = await fetch(Uri.parse(url));
      final json = jsonDecode(body);
      await file.writeAsString(body);
      return json;
    } on Exception {
      if (!cached) rethrow;
      return jsonDecode(await file.readAsString());
    }
  }
}
