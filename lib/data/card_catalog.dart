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
  });

  final String id;
  final CardInfo card;

  /// Product name, which tells versions apart.
  final String label;
  final String? imageUrl;
  final List<Price> prices;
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
/// Only the sets named like the card code are searched.
class CardCatalog {
  CardCatalog({
    required this.cache,
    this.fetch = httpFetch,
    this.now = DateTime.now,
  });

  static const _base = 'https://tcgcsv.com/tcgplayer/63';
  static const _maxAge = Duration(days: 1);

  /// Folder for downloaded responses.
  final Directory cache;
  final Fetch fetch;
  final DateTime Function() now;

  Future<List<CardVersion>> versions(String code) async {
    final wanted = code.trim().toUpperCase();
    final found = <CardVersion>[];
    for (final group in await _results('$_base/groups', 'groups')) {
      if (!_holds(group['abbreviation'] as String? ?? '', wanted)) continue;
      final id = group['groupId'] as int;
      final products = await _results('$_base/$id/products', 'products-$id');
      final matches = [
        for (final p in products)
          if (_data(p)['Number']?.split(' ').first.toUpperCase() == wanted) p,
      ];
      if (matches.isEmpty) continue;
      final prices = await _results('$_base/$id/prices', 'prices-$id');
      found.addAll([for (final p in matches) _version(wanted, p, prices)]);
    }
    return found;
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
  Future<Map<String, dynamic>> _json(String url, String key) async {
    final file = File('${cache.path}/$key.json');
    final cached = await file.exists();
    if (cached && now().difference(await file.lastModified()) < _maxAge) {
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    }
    try {
      final body = await fetch(Uri.parse(url));
      final json = jsonDecode(body) as Map<String, dynamic>;
      await file.writeAsString(body);
      return json;
    } on Exception {
      if (!cached) rethrow;
      return jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    }
  }
}
