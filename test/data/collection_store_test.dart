import 'dart:io';

import 'package:digimon_cartas/data/collection_store.dart';
import 'package:digimon_cartas/domain/container.dart';
import 'package:digimon_cartas/domain/routing.dart';
import 'package:digimon_cartas/domain/sale.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late CollectionStore store;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('collection_store');
    store = CollectionStore(File('${dir.path}/collection.json'));
  });
  tearDown(() => dir.deleteSync(recursive: true));

  test('a missing file loads as an empty collection', () async {
    final data = await store.load();
    expect(data.containers, isEmpty);
    expect(data.entries, isEmpty);
  });

  test('everything saved is loaded back', () async {
    await store.save(
      const CollectionData(
        containers: [
          StorageContainer.folder(
            id: 'p',
            name: 'Premium',
            capacity: 480,
            pocketsPerPage: 12,
          ),
          StorageContainer.box(id: 'x', name: 'Xros Heart', coverUrl: 'u'),
        ],
        rules: [
          RoutingRule(
            field: RuleField.trait,
            value: 'Xros Heart',
            containerId: 'x',
          ),
        ],
        overrides: {'BT10-008': 'p'},
        wishlist: [Wish(cardId: 'w', code: 'BT1-001', label: 'W', quantity: 2)],
        decks: [
          Deck(
            id: 'd',
            name: 'Xros',
            cards: {'BT1-010': 4},
            coverCardId: 'BT1-010',
            side: {'BT1-010': 1},
          ),
        ],
        tags: {
          'BT1-010': ['trade', 'deck'],
        },
        fallbackContainerId: 'x',
        saleContainerId: 'p',
        saleThresholdUsd: 5,
        cards: {
          'BT1-010': StoredCard(
            card: CardInfo(
              code: 'BT1-010',
              name: 'Agumon',
              traits: ['Reptile'],
            ),
            label: 'Agumon',
            marketUsd: 0.25,
            copyLimit: 50,
          ),
        },
        saleDecisions: {
          'BT1-010': SaleDecision.sell('price'),
          'BT1-011': SaleDecision.keep(),
        },
        entries: [
          Entry(
            cardId: 'BT1-010',
            containerId: 'p',
            slot: 3,
            count: 7,
            group: 'rk',
          ),
          Entry(cardId: 'BT10-008', containerId: 'x', count: 20, group: 'x'),
        ],
      ),
    );

    final data = await store.load();
    expect(data.containers.map((c) => (c.id, c.capacity, c.pocketsPerPage)), [
      ('p', 480, 12),
      ('x', 400, null),
    ]);
    expect(data.containers.first.name, 'Premium');
    expect(data.rules.single.field, RuleField.trait);
    expect(data.rules.single.containerId, 'x');
    expect(data.overrides, {'BT10-008': 'p'});
    expect(data.tags['BT1-010'], ['trade', 'deck']);
    expect(data.decks.single.cards, {'BT1-010': 4});
    expect(data.wishlist.single.quantity, 2);
    expect(data.decks.single.coverCardId, 'BT1-010');
    expect(data.decks.single.side, {'BT1-010': 1});
    expect(data.containers.last.coverUrl, 'u');
    expect(data.fallbackContainerId, 'x');
    expect(data.saleContainerId, 'p');
    expect(data.saleThresholdUsd, 5);
    expect(data.cards['BT1-010']!.card.traits, ['Reptile']);
    expect(data.cards['BT1-010']!.marketUsd, 0.25);
    expect(data.cards['BT1-010']!.copyLimit, 50);
    expect(data.saleDecisions['BT1-010']!.sell, isTrue);
    expect(data.saleDecisions['BT1-010']!.note, 'price');
    expect(data.saleDecisions['BT1-011']!.sell, isFalse);
    expect(data.entries.map((e) => (e.cardId, e.slot, e.count, e.group)), [
      ('BT1-010', 3, 7, 'rk'),
      ('BT10-008', null, 20, 'x'),
    ]);
  });

  test('data saved before decks and wishlist existed still loads', () async {
    store.file.writeAsStringSync(
      '{"version":1,"containers":[],"rules":[],"overrides":{},'
      '"saleDecisions":{},"entries":[]}',
    );
    final data = await store.load();
    expect(data.wishlist, isEmpty);
    expect(data.decks, isEmpty);
    expect(data.cards, isEmpty);
  });

  test('a damaged file fails to load and is left untouched', () async {
    store.file.writeAsStringSync('{broken');
    await expectLater(store.load(), throwsFormatException);
    expect(store.file.readAsStringSync(), '{broken');
  });
}
