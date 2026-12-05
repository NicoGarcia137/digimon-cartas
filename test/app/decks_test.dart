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

  test('limits the main deck to 50 and Digi-Eggs to 5, apart', () {
    const data = CollectionData(
      entries: [
        Entry(cardId: 'm', containerId: 'x', count: 60, group: ''),
        Entry(cardId: 'e', containerId: 'x', count: 9, group: ''),
      ],
      cards: {
        'm': StoredCard(
          card: CardInfo(code: 'BT1-010', name: 'Agumon'),
          label: 'Agumon',
          type: 'Digimon',
        ),
        'e': StoredCard(
          card: CardInfo(code: 'BT1-001', name: 'Yokomon'),
          label: 'Yokomon',
          type: 'Digi-Egg',
        ),
      },
    );
    var deck = createDeck(data, 'A');
    final id = deck.decks.single.id;
    deck = setDeckCount(deck, id, 'm', 50);
    expect(() => setDeckCount(deck, id, 'm', 51), throwsA(isA<LibraryError>()));
    deck = setDeckCount(deck, id, 'e', 5);
    expect(() => setDeckCount(deck, id, 'e', 6), throwsA(isA<LibraryError>()));
    expect(mainCount(deck, deck.decks.single), 50);
    expect(eggCount(deck, deck.decks.single), 5);
    expect(copyWarnings(deck, deck.decks.single), [
      'BT1-010: 50 copies (limit 4)',
      'BT1-001: 5 copies (limit 4)',
    ]);
  });

  test('a card rule raises the copy limit before warning', () {
    const data = CollectionData(
      entries: [Entry(cardId: 'm', containerId: 'x', count: 40, group: '')],
      cards: {
        'm': StoredCard(
          card: CardInfo(code: 'EX11-027', name: 'Maquinamon'),
          label: 'Maquinamon',
          copyLimit: 50,
        ),
      },
    );
    var deck = createDeck(data, 'A');
    deck = setDeckCount(deck, deck.decks.single.id, 'm', 40);
    expect(copyWarnings(deck, deck.decks.single), isEmpty);
  });

  test('warns about banned, restricted and paired cards', () {
    StoredCard card(String code) => StoredCard(
      card: CardInfo(code: code, name: code),
      label: code,
      copyLimit: 50,
    );
    final data = CollectionData(
      cards: {
        for (final code in ['BT2-090', 'BT10-009', 'EX2-007', 'EX7-064'])
          code: card(code),
      },
      decks: const [
        Deck(
          id: 'd',
          name: 'A',
          cards: {'BT2-090': 1, 'BT10-009': 2, 'EX2-007': 1},
          side: {'EX7-064': 1},
        ),
      ],
    );
    expect(copyWarnings(data, data.decks.single), [
      'BT2-090 is banned',
      'BT10-009: 2 copies (restricted to 1)',
      'EX2-007 cannot be played with EX7-064',
    ]);
  });

  test('the side deck uses owned copies but not the 50', () {
    var data = createDeck(owned, 'A');
    final id = data.decks.single.id;
    data = setDeckCount(data, id, '1', 2);
    data = setDeckCount(data, id, '1', 1, side: true);
    expect(freeCopies(data, '1'), 0);
    expect(mainCount(data, data.decks.single), 2);
    expect(decksUsing(data, '1'), ['A (3)']);
    expect(
      () => setDeckCount(data, id, '1', 2, side: true),
      throwsA(isA<LibraryError>()),
    );
    data = removeCopy(data, data.entries.first);
    expect(data.decks.single.side, isEmpty);
    expect(data.decks.single.cards, {'1': 2});
  });

  test('deletes a deck and frees its copies', () {
    var data = createDeck(owned, 'A');
    data = setDeckCount(data, data.decks.single.id, '1', 3);
    data = deleteDeck(data, data.decks.single.id);
    expect(freeCopies(data, '1'), 3);
  });
}
