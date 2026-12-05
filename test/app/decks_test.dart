import 'package:digimon_cartas/app/decks.dart';
import 'package:digimon_cartas/app/library.dart';
import 'package:digimon_cartas/data/collection_store.dart';
import 'package:digimon_cartas/domain/routing.dart';
import 'package:flutter_test/flutter_test.dart';

const owned = CollectionData(
  entries: [
    Entry(cardId: '1', containerId: 'x', count: 2, group: ''),
    Entry(cardId: '1', containerId: 's', count: 1, group: ''),
  ],
  cards: {
    '1': StoredCard(
      card: CardInfo(code: 'BT10-087', name: 'Taiki Kudo'),
      label: 'Taiki Kudo',
    ),
  },
);

void main() {
  test('creates a deck with a clean name', () {
    final data = createDeck(owned, ' Xros ');
    expect(data.decks.single.name, 'Xros');
    expect(() => createDeck(data, '  '), throwsA(isA<LibraryError>()));
  });

  test('a deck takes only copies that no other deck uses', () {
    var data = createDeck(createDeck(owned, 'A'), 'B');
    final [a, b] = [for (final d in data.decks) d.id];
    expect(a, isNot(b));
    data = setDeckCount(data, a, '1', 2);
    expect(freeCopies(data, '1'), 1);
    expect(() => setDeckCount(data, b, '1', 2), throwsA(isA<LibraryError>()));
    data = setDeckCount(data, b, '1', 1);
    expect(decksUsing(data, '1'), ['A (2)', 'B (1)']);
  });

  test('zero removes the card and its cover', () {
    var data = createDeck(owned, 'A');
    final id = data.decks.single.id;
    data = setCover(setDeckCount(data, id, '1', 1), id, '1');
    expect(data.decks.single.coverCardId, '1');
    data = setDeckCount(data, id, '1', 0);
    expect(data.decks.single.cards, isEmpty);
    expect(data.decks.single.coverCardId, isNull);
  });

  test('removing an owned copy shrinks the decks that no longer fit', () {
    var data = createDeck(owned, 'A');
    data = setDeckCount(data, data.decks.single.id, '1', 3);
    data = removeCopy(data, data.entries.first);
    expect(data.decks.single.cards, {'1': 2});
  });

  test('deletes a deck and frees its copies', () {
    var data = createDeck(owned, 'A');
    data = setDeckCount(data, data.decks.single.id, '1', 3);
    data = deleteDeck(data, data.decks.single.id);
    expect(freeCopies(data, '1'), 3);
  });
}
