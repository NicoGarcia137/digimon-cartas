import '../data/collection_store.dart';
import '../domain/ban_list.dart';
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
    .fold<int>(0, (sum, e) => sum + e.count);

const mainDeckSize = 50;
const eggDeckSize = 5;

int _held(Deck deck, String cardId) =>
    (deck.cards[cardId] ?? 0) + (deck.side[cardId] ?? 0);

bool isEgg(CollectionData data, String cardId) =>
    data.cards[cardId]?.type == 'Digi-Egg';

int mainCount(CollectionData data, Deck deck) => deck.cards.entries
    .where((e) => !isEgg(data, e.key))
    .fold<int>(0, (sum, e) => sum + e.value);

int eggCount(CollectionData data, Deck deck) => deck.cards.entries
    .where((e) => isEgg(data, e.key))
    .fold<int>(0, (sum, e) => sum + e.value);

/// Copy limits and ban list problems across deck and side.
List<String> copyWarnings(CollectionData data, Deck deck) {
  final byCode = <String, int>{};
  final limits = <String, int>{};
  for (final MapEntry<String, int>(:key, :value) in [
    ...deck.cards.entries,
    ...deck.side.entries,
  ]) {
    final code = data.cards[key]?.card.code ?? key;
    byCode[code] = (byCode[code] ?? 0) + value;
    limits[code] = data.cards[key]?.copyLimit ?? 4;
  }
  return [
    for (final MapEntry(:key, :value) in byCode.entries)
      if (bannedCards.contains(key))
        '$key is banned'
      else if (restrictedCards.contains(key)) ...[
        if (value > 1) '$key: $value copies (restricted to 1)',
      ] else if (value > limits[key]!)
        '$key: $value copies (limit ${limits[key]})',
    for (final MapEntry(:key, :value) in bannedPairs.entries)
      if (byCode.containsKey(key))
        for (final other in value)
          if (byCode.containsKey(other)) '$key cannot be played with $other',
  ];
}

/// Owned copies that no deck is using.
int freeCopies(CollectionData data, String cardId) =>
    ownedCopies(data, cardId) -
    data.decks.fold<int>(0, (sum, d) => sum + _held(d, cardId));

/// Deck names holding a card, with how many copies each.
List<String> decksUsing(CollectionData data, String cardId) => [
  for (final d in data.decks)
    if (_held(d, cardId) > 0) '${d.name} (${_held(d, cardId)})',
];

/// Sets how many copies a deck, or its [side], holds.
CollectionData setDeckCount(
  CollectionData data,
  String deckId,
  String cardId,
  int count, {
  bool side = false,
}) {
  final deck = data.decks.firstWhere((d) => d.id == deckId);
  final now = (side ? deck.side : deck.cards)[cardId] ?? 0;
  final added = count - now;
  if (added > freeCopies(data, cardId)) {
    throw const LibraryError('No free copy: you own no more of this card.');
  }
  if (!side && added > 0) {
    final egg = isEgg(data, cardId);
    final total = egg ? eggCount(data, deck) : mainCount(data, deck);
    final limit = egg ? eggDeckSize : mainDeckSize;
    if (total + added > limit) {
      throw LibraryError(
        egg
            ? 'The Digi-Egg deck holds $limit cards.'
            : 'The deck holds $limit cards. Use the side deck.',
      );
    }
  }
  return _replace(data, _with(deck, cardId, count, side: side));
}

CollectionData setCover(CollectionData data, String deckId, String cardId) {
  final deck = data.decks.firstWhere((d) => d.id == deckId);
  return _replace(
    data,
    Deck(
      id: deck.id,
      name: deck.name,
      cards: deck.cards,
      side: deck.side,
      coverCardId: cardId,
    ),
  );
}

/// Takes cards out of the last decks, side first, until none holds more than
/// is owned.
CollectionData trimDecks(CollectionData data, String cardId) {
  var result = data;
  for (final id in [for (final d in data.decks.reversed) d.id]) {
    for (final side in [true, false]) {
      final short = -freeCopies(result, cardId);
      final deck = result.decks.firstWhere((d) => d.id == id);
      final held = (side ? deck.side : deck.cards)[cardId] ?? 0;
      if (short <= 0 || held == 0) continue;
      final keep = held > short ? held - short : 0;
      result = _replace(result, _with(deck, cardId, keep, side: side));
    }
  }
  return result;
}

Deck _with(Deck deck, String cardId, int count, {required bool side}) {
  Map<String, int> changed(Map<String, int> from) {
    final map = {...from};
    if (count > 0) {
      map[cardId] = count;
    } else {
      map.remove(cardId);
    }
    return map;
  }

  final cards = side ? deck.cards : changed(deck.cards);
  return Deck(
    id: deck.id,
    name: deck.name,
    cards: cards,
    side: side ? changed(deck.side) : deck.side,
    coverCardId: cards.containsKey(deck.coverCardId) ? deck.coverCardId : null,
  );
}

CollectionData _replace(CollectionData data, Deck deck) => data.copyWith(
  decks: [
    for (final d in data.decks)
      if (d.id == deck.id) deck else d,
  ],
);
