import 'package:digimon_cartas/app/library.dart';
import 'package:digimon_cartas/data/card_catalog.dart';
import 'package:digimon_cartas/data/collection_store.dart';
import 'package:digimon_cartas/domain/container.dart';
import 'package:digimon_cartas/domain/routing.dart';
import 'package:digimon_cartas/domain/sale.dart';
import 'package:flutter_test/flutter_test.dart';

const shoutmon = CardVersion(
  id: '100',
  card: CardInfo(code: 'BT10-008', name: 'Shoutmon', traits: ['Xros Heart']),
  label: 'Shoutmon',
  prices: [Price(printing: 'Normal', market: 6, median: 7)],
);

const setup = CollectionData(
  containers: [
    StorageContainer.folder(
      id: 'rk',
      name: 'RK',
      capacity: 24,
      pocketsPerPage: 12,
    ),
    StorageContainer.box(id: 'x', name: 'Xros', capacity: 3),
    StorageContainer.box(id: 'u', name: 'To classify'),
    StorageContainer.folder(
      id: 's',
      name: 'Sale',
      capacity: 18,
      pocketsPerPage: 9,
    ),
  ],
  rules: [
    RoutingRule(field: RuleField.trait, value: 'Xros Heart', containerId: 'rk'),
  ],
  fallbackContainerId: 'u',
  saleContainerId: 's',
);

CollectionData addTimes(CollectionData data, int times) {
  for (var i = 0; i < times; i++) {
    data = addCopy(data, shoutmon).data;
  }
  return data;
}

void main() {
  test('adds by rule, keeping card details and prices', () {
    final added = addCopy(setup, shoutmon);
    expect(added.containerId, 'rk');
    expect(added.slot, 0);
    expect(added.data.entries.single.group, 'xros heart');
    expect(added.data.cards['100']!.marketUsd, 6);
    expect(added.data.cards['100']!.medianUsd, 7);
  });

  test('stacks copies and sends the 8th to the sale folder', () {
    final data = addTimes(setup, 7);
    expect(data.entries.single.count, 7);
    final eighth = addCopy(data, shoutmon);
    expect(eighth.containerId, 's');
    expect(eighth.advice.reason, SaleReason.excess);
  });

  test('the sale folder opens another pocket after 7 copies', () {
    final data = addTimes(setup, 15);
    final sale = data.entries.where((e) => e.containerId == 's');
    expect(sale.map((e) => (e.slot, e.count)), [(0, 7), (1, 1)]);
  });

  test('a price recommendation does not move the card by itself', () {
    final added = addCopy(setup.copyWith(saleThresholdUsd: () => 5), shoutmon);
    expect(added.containerId, 'rk');
    expect(added.advice.reason, SaleReason.price);
  });

  test('a chosen sale or destination is remembered', () {
    final sold = addCopy(
      setup,
      shoutmon,
      decision: const SaleDecision.sell('not interested'),
    );
    expect(sold.containerId, 's');
    expect(addCopy(sold.data, shoutmon).containerId, 's');

    final moved = addCopy(setup, shoutmon, destination: 'x');
    expect(moved.containerId, 'x');
    expect(addCopy(moved.data, shoutmon).containerId, 'x');
    expect(moved.data.entries.single.slot, isNull);
  });

  test('refuses when the destination is missing or full', () {
    expect(
      () => addCopy(const CollectionData(), shoutmon),
      throwsA(isA<LibraryError>()),
    );
    var data = setup;
    for (var i = 0; i < 3; i++) {
      data = addCopy(data, shoutmon, destination: 'x').data;
    }
    expect(() => addCopy(data, shoutmon), throwsA(isA<LibraryError>()));
  });

  test('removes one copy, then the pocket', () {
    var data = addTimes(setup, 2);
    data = removeCopy(data, data.entries.single);
    expect(data.entries.single.count, 1);
    expect(removeCopy(data, data.entries.single).entries, isEmpty);
  });

  test('moves owned copies to sale and remembers the reason', () {
    final data = moveToSale(addTimes(setup, 3), '100', 'good price');
    expect(data.entries.single.containerId, 's');
    expect(data.entries.single.count, 3);
    expect(data.saleDecisions['100']!.note, 'good price');
  });

  test('keeps several clean tags per card', () {
    var data = setTags(setup, '100', ' Deck , trade,deck,, ');
    expect(data.tags['100'], ['Deck', 'trade']);
    data = setTags(data, '100', '  ');
    expect(data.tags.containsKey('100'), isFalse);
  });

  test('refreshes the saved prices of an owned card', () {
    final data = updatePrices(addTimes(setup, 1), const [
      CardVersion(
        id: '100',
        card: CardInfo(code: 'BT10-008', name: 'Shoutmon'),
        label: 'Shoutmon',
        prices: [Price(printing: 'Normal', market: 9, median: 10)],
      ),
    ]);
    expect(data.cards['100']!.marketUsd, 9);
    expect(data.cards['100']!.card.traits, ['Xros Heart']);
  });
}
