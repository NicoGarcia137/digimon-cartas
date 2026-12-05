import 'dart:convert';
import 'dart:io';

import 'package:digimon_cartas/data/card_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

String results(List<Object> items) => jsonEncode({'results': items});

Map<String, Object> product(int id, String name, String number) => {
  'productId': id,
  'name': name,
  'imageUrl': 'https://img/$id.jpg',
  'extendedData': [
    {'name': 'Number', 'value': '$number U'},
    {'name': 'Rarity', 'value': 'Uncommon'},
    {'name': 'DigimonType', 'value': 'Mini Dragon/Xros Heart'},
    {'name': 'DigimonForm', 'value': 'Rookie'},
  ],
};

void main() {
  late Directory cache;
  late List<String> requests;
  var online = true;
  var reprintSets = <String>[];
  var mainEffect = 'Draw 1.';
  var lastQuery = <String, String>{};
  var now = DateTime.utc(2026, 12, 5);

  final pages = <String, String>{
    '/tcgplayer/63/groups': results([
      {'groupId': 1, 'abbreviation': 'BT-10'},
      {'groupId': 2, 'abbreviation': 'BT-10_PR'},
      {'groupId': 3, 'abbreviation': 'BT-1'},
      {'groupId': 4, 'abbreviation': 'BT01-03A'},
      {'groupId': 5, 'abbreviation': 'D-PR'},
    ]),
    '/tcgplayer/63/1/products': results([
      product(100, 'Shoutmon', 'BT10-008'),
      product(101, 'Shoutmon (Alternate Art)', 'BT10-008'),
      product(102, 'Dorulumon', 'BT10-009'),
      {'productId': 103, 'name': 'Booster Box', 'extendedData': <Object>[]},
    ]),
    '/tcgplayer/63/1/prices': results([
      {
        'productId': 100,
        'subTypeName': 'Normal',
        'marketPrice': 0.16,
        'midPrice': 0.2,
      },
      {
        'productId': 101,
        'subTypeName': 'Foil',
        'marketPrice': 12,
        'midPrice': null,
      },
    ]),
    '/tcgplayer/63/2/products': results([]),
    '/tcgplayer/63/2/prices': results([]),
  };

  CardCatalog catalog() => CardCatalog(
    cache: cache,
    now: () => now,
    fetch: (uri) async {
      if (!online) throw const SocketException('offline');
      requests.add(uri.path);
      if (uri.host == 'api.bluelytics.com.ar') {
        return jsonEncode({
          'blue': {'value_sell': 1660.0},
        });
      }
      if (uri.host == 'digimoncard.io') {
        final query = uri.queryParameters;
        lastQuery = query;
        if (query['card'] == 'BT10-008') {
          return jsonEncode([
            {
              'id': 'BT10-008',
              'digi_type': 'General',
              'digi_type2': 'Xros Heart',
              'set_name': reprintSets,
              'name': 'Shoutmon',
              'level': 3,
              'play_cost': 3,
              'dp': 3000,
              'evolution_cost': null,
              'main_effect': mainEffect,
              'source_effect': '',
            },
          ]);
        }
        if (query['n'] == 'taiki' || query['digitype'] == 'Xros Heart') {
          return jsonEncode([
            {'id': 'BT10-087', 'name': 'Taiki Kudo', 'type': 'Tamer'},
            {'id': 'BT10-087', 'name': 'Taiki Kudo', 'type': 'Tamer'},
            {'id': 'BT12-087', 'name': 'Taiki Kudo', 'type': 'Tamer'},
          ]);
        }
        throw HttpException('HTTP 400', uri: uri);
      }
      return pages[uri.path] ?? results([]);
    },
  );

  setUp(() {
    cache = Directory.systemTemp.createTempSync('catalog');
    requests = [];
    online = true;
    reprintSets = [];
    mainEffect = 'Draw 1.';
    now = DateTime.now();
  });
  tearDown(() => cache.deleteSync(recursive: true));

  test('finds every version of a code with traits and prices', () async {
    final versions = await catalog().versions('bt10-008');
    expect(versions.map((v) => v.id), ['100', '101']);
    expect(versions.first.card.code, 'BT10-008');
    expect(versions.first.card.name, 'Shoutmon');
    expect(versions.first.card.traits, [
      'Mini Dragon',
      'Xros Heart',
      'Rookie',
      'General',
    ]);
    expect(versions.first.imageUrl, 'https://img/100.jpg');
    expect(versions.first.prices.single.market, 0.16);
    expect(versions.first.prices.single.median, 0.2);
    expect(versions.last.prices.single.printing, 'Foil');
    expect(versions.last.prices.single.median, isNull);
  });

  test('asks only for the sets that match the code', () async {
    await catalog().versions('BT10-008');
    expect(requests, isNot(contains('/tcgplayer/63/3/products')));
    expect(requests, isNot(contains('/tcgplayer/63/4/products')));
  });

  test('matches release ranges and promo codes', () async {
    await catalog().versions('BT2-001');
    expect(requests, contains('/tcgplayer/63/4/products'));
    await catalog().versions('P-035');
    expect(requests, contains('/tcgplayer/63/5/products'));
  });

  test('uses the cache for a day, then asks again', () async {
    await catalog().versions('BT10-008');
    requests.clear();
    await catalog().versions('BT10-008');
    expect(requests, isEmpty);
    now = now.add(const Duration(days: 2));
    await catalog().versions('BT10-008');
    expect(requests, contains('/tcgplayer/63/1/prices'));
  });

  test('keeps working offline with old data, and fails without any', () async {
    await catalog().versions('BT10-008');
    online = false;
    now = now.add(const Duration(days: 30));
    expect(await catalog().versions('BT10-008'), hasLength(2));
    await expectLater(
      catalog().versions('P-035'),
      throwsA(isA<SocketException>()),
    );
  });

  test('drops the code and the edition from the card name', () async {
    pages['/tcgplayer/63/5/products'] = results([
      product(200, 'Red Memory Boost! - P-035 (Box Promotion)', 'P-035'),
    ]);
    final version = (await catalog().versions('P-035')).single;
    expect(version.card.name, 'Red Memory Boost!');
    expect(version.label, 'Red Memory Boost! - P-035 (Box Promotion)');
  });

  test('searches by name or trait, one result per code', () async {
    final byName = await catalog().search(SearchBy.name, 'taiki');
    expect(byName.map((m) => (m.code, m.name)), [
      ('BT10-087', 'Taiki Kudo'),
      ('BT12-087', 'Taiki Kudo'),
    ]);
    final byTrait = await catalog().search(SearchBy.trait, ' Xros Heart ');
    expect(byTrait, hasLength(2));
    expect(await catalog().search(SearchBy.name, 'zzzz'), isEmpty);
    online = false;
    await expectLater(
      catalog().search(SearchBy.name, 'agumon'),
      throwsA(isA<SocketException>()),
    );
  });

  test('lists the sets and sealed boxes of a game', () async {
    pages['/tcgplayer/68/groups'] = results([
      {'groupId': 9, 'abbreviation': 'OP01', 'name': 'Romance Dawn'},
    ]);
    pages['/tcgplayer/68/9/products'] = results([
      product(300, 'Luffy', 'OP01-001'),
      {
        'productId': 301,
        'name': 'Romance Dawn - Booster Box',
        'imageUrl': 'https://img/301.jpg',
        'extendedData': <Object>[],
      },
    ]);
    final sets = await catalog().sets(Game.onePiece);
    expect(sets.single.name, 'Romance Dawn');
    final covers = await catalog().covers(Game.onePiece, sets.single.id);
    expect(covers.map((c) => c.imageUrl), ['https://img/301.jpg']);
  });

  test('includes reprints from other sets and names each set', () async {
    pages['/tcgplayer/63/groups'] = results([
      {'groupId': 1, 'abbreviation': 'BT-10', 'name': 'Xros Encounter'},
      {'groupId': 6, 'abbreviation': 'AD-01', 'name': 'Advanced Booster'},
      {'groupId': 7, 'abbreviation': 'PD-01', 'name': 'Premium Deck Set'},
    ]);
    pages['/tcgplayer/63/6/products'] = results([
      product(600, 'Shoutmon (Reprint)', 'BT10-008'),
    ]);
    pages['/tcgplayer/63/7/products'] = results([
      product(700, 'Shoutmon', 'BT10-008'),
    ]);
    reprintSets = ['AD-01: ADVANCED BOOSTER', 'Premium Deck Set'];
    final versions = await catalog().versions('BT10-008');
    expect(versions.map((v) => (v.id, v.setName)), [
      ('100', 'Xros Encounter'),
      ('101', 'Xros Encounter'),
      ('600', 'Advanced Booster'),
      ('700', 'Premium Deck Set'),
    ]);
  });

  test('lists one base design per card of a set, by code', () async {
    pages['/tcgplayer/63/1/products'] = results([
      product(101, 'Dorulumon', 'BT10-009'),
      product(102, 'Shoutmon (Alternate Art)', 'BT10-008'),
      product(100, 'Shoutmon', 'BT10-008'),
      {'productId': 103, 'name': 'Booster Box', 'extendedData': <Object>[]},
    ]);
    final cards = await catalog().setCards(1);
    expect(cards.map((c) => (c.code, c.name, c.imageUrl)), [
      ('BT10-008', 'Shoutmon', 'https://img/100.jpg'),
      ('BT10-009', 'Dorulumon', 'https://img/101.jpg'),
    ]);
  });

  test('filters by several card fields at once, skipping empty ones', () async {
    final found = await catalog().filter({
      'n': 'taiki',
      'color': 'red',
      'level': ' ',
    });
    expect(found.map((m) => m.code), ['BT10-087', 'BT12-087']);
    expect(lastQuery, {'n': 'taiki', 'color': 'red'});
    expect(await catalog().filter({'level': ''}), isEmpty);
  });

  test('reads the full details printed on a card', () async {
    final details = (await catalog().details('bt10-008'))!;
    expect(details.name, 'Shoutmon');
    expect(details.stats, {'Level': '3', 'Play cost': '3', 'DP': '3000'});
    expect(details.traits, ['General', 'Xros Heart']);
    expect(details.effects, {'Effect': 'Draw 1.'});
    expect(await catalog().details('P-035'), isNull);
  });

  test('reads the copy limit from the card rule, else four', () async {
    expect((await catalog().versions('BT10-008')).first.copyLimit, 4);
    cache.deleteSync(recursive: true);
    cache.createSync();
    mainEffect =
        "(Rule) You can include up to 50 copies of cards with this card's "
        'card number in your deck';
    expect((await catalog().versions('BT10-008')).first.copyLimit, 50);
  });

  test('reads the blue dollar sell rate', () async {
    expect(await catalog().arsPerUsd(), 1660);
  });
}
