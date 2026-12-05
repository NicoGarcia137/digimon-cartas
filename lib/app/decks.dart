import '../data/collection_store.dart';
import 'library.dart';

CollectionData createDeck(CollectionData data, String name) {
  final clean = name.trim();
  if (clean.isEmpty) throw const LibraryError('Give the deck a name.');
  var number = data.decks.length + 1;
  while (data.decks.any((d) => d.id == 'deck$number')) {
    number++;
  }
  return data.copyWith(
    decks: [
      ...data.decks,
      Deck(id: 'deck$number', name: clean),
    ],
  );
}

CollectionData deleteDeck(CollectionData data, String deckId) => data.copyWith(
  decks: [
    for (final d in data.decks)
      if (d.id != deckId) d,
  ],
);

int ownedCopies(CollectionData data, String cardId) => data.entries
    .where((e) => e.cardId == cardId)
    .fold(0, (sum, e) => sum + e.count);

/// Owned copies that no deck is using.
int freeCopies(CollectionData data, String cardId) =>
    ownedCopies(data, cardId) -
    data.decks.fold(0, (sum, d) => sum + (d.cards[cardId] ?? 0));

/// Deck names holding a card, with how many copies each.
List<String> decksUsing(CollectionData data, String cardId) => [
  for (final d in data.decks)
    if (d.cards[cardId] case final count?) '${d.name} ($count)',
];

CollectionData setDeckCount(
  CollectionData data,
  String deckId,
  String cardId,
  int count,
) {
  final deck = data.decks.firstWhere((d) => d.id == deckId);
  final available = freeCopies(data, cardId) + (deck.cards[cardId] ?? 0);
  if (count > available) {
    throw const LibraryError('No free copy: you own no more of this card.');
  }
  final cards = {...deck.cards};
  if (count > 0) {
    cards[cardId] = count;
  } else {
    cards.remove(cardId);
  }
  final cover = cards.containsKey(deck.coverCardId) ? deck.coverCardId : null;
  return _replace(
    data,
    Deck(id: deck.id, name: deck.name, cards: cards, coverCardId: cover),
  );
}

CollectionData setCover(CollectionData data, String deckId, String cardId) {
  final deck = data.decks.firstWhere((d) => d.id == deckId);
  return _replace(
    data,
    Deck(id: deck.id, name: deck.name, cards: deck.cards, coverCardId: cardId),
  );
}

/// Takes cards out of the last decks until none holds more than is owned.
CollectionData trimDecks(CollectionData data, String cardId) {
  var result = data;
  for (final deck in data.decks.reversed) {
    final short = -freeCopies(result, cardId);
    final held = deck.cards[cardId] ?? 0;
    if (short <= 0 || held == 0) continue;
    final keep = held > short ? held - short : 0;
    final cards = {...deck.cards};
    if (keep > 0) {
      cards[cardId] = keep;
    } else {
      cards.remove(cardId);
    }
    result = _replace(
      result,
      Deck(
        id: deck.id,
        name: deck.name,
        cards: cards,
        coverCardId: cards.containsKey(deck.coverCardId)
            ? deck.coverCardId
            : null,
      ),
    );
  }
  return result;
}

CollectionData _replace(CollectionData data, Deck deck) => data.copyWith(
  decks: [
    for (final d in data.decks)
      if (d.id == deck.id) deck else d,
  ],
);
