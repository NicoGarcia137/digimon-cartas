import '../data/card_catalog.dart';
import '../data/collection_store.dart';
import '../domain/container.dart';
import '../domain/folder.dart';
import '../domain/routing.dart';
import '../domain/sale.dart';
import 'decks.dart';

/// A request that cannot be done, with a message for the user.
class LibraryError implements Exception {
  const LibraryError(this.message);

  final String message;

  @override
  String toString() => message;
}

class Added {
  const Added({
    required this.data,
    required this.containerId,
    required this.advice,
    this.slot,
  });

  final CollectionData data;
  final String containerId;
  final int? slot;
  final SaleAdvice advice;
}

const _saleGroup = 'sale';

/// Adds one copy of [version] and says where to put it.
///
/// [destination] and [decision] are the user's choices and are remembered.
Added addCopy(
  CollectionData data,
  CardVersion version, {
  String? destination,
  SaleDecision? decision,
}) {
  final price = version.prices.firstOrNull;
  final card = version.card;
  data = data.copyWith(
    cards: {
      ...data.cards,
      version.id: StoredCard(
        card: card,
        label: version.label,
        imageUrl: version.imageUrl,
        marketUsd: price?.market,
        medianUsd: price?.median,
        setName: version.setName,
        type: version.type,
        copyLimit: version.copyLimit,
      ),
    },
    overrides: destination == null
        ? null
        : {...data.overrides, card.code: destination},
    saleDecisions: decision == null
        ? null
        : {...data.saleDecisions, version.id: decision},
  );

  final remembered = data.saleDecisions[version.id];
  var advice = SaleAdvisor(priceThresholdUsd: data.saleThresholdUsd)
      .advise(marketPriceUsd: price?.market, decision: remembered);

  if (!(remembered?.sell ?? false)) {
    final router = CardRouter(
      rules: data.rules,
      overrides: data.overrides,
      fallbackContainerId: data.fallbackContainerId ?? '',
    );
    final group =
        data.rules.where((r) => r.matches(card)).firstOrNull?.value ?? '';
    final stored = _store(
      data,
      version.id,
      router.route(card),
      group.trim().toLowerCase(),
    );
    if (stored != null) {
      return Added(
        data: stored.data,
        containerId: stored.containerId,
        slot: stored.slot,
        advice: advice,
      );
    }
    advice = const SaleAdvice(sell: true, reason: SaleReason.excess);
  }

  final sold = _store(
    data,
    version.id,
    data.saleContainerId ?? '',
    _saleGroup,
    sale: true,
  )!;
  return Added(
    data: sold.data,
    containerId: sold.containerId,
    slot: sold.slot,
    advice: advice,
  );
}

/// Returns null when the card's folder pocket already holds the maximum.
({CollectionData data, String containerId, int? slot})? _store(
  CollectionData data,
  String cardId,
  String containerId,
  String group, {
  bool sale = false,
}) {
  final container = data.containers
      .where((c) => c.id == containerId)
      .firstOrNull;
  if (container == null) {
    throw LibraryError(
      sale
          ? 'Choose a sale folder in Setup first.'
          : 'Choose a folder or box for unsorted cards in Setup first.',
    );
  }
  final held = data.entries.where((e) => e.containerId == containerId);

  int? slot;
  if (container.pocketsPerPage != null) {
    final folder = Folder(container, splitFullPockets: sale);
    for (final e in held) {
      folder.pockets[e.slot!] = Pocket(
        cardId: e.cardId,
        group: e.group,
        count: e.count,
      );
    }
    switch (folder.add(cardId, group: group)) {
      case Stored(slot: final found):
        slot = found;
      case Excess():
        return null;
      case NoRoom():
        throw LibraryError('${container.name} has no room left.');
    }
  } else if (held.fold(0, (sum, e) => sum + e.count) >= container.capacity) {
    throw LibraryError('${container.name} is full.');
  }

  final entries = [...data.entries];
  final index = entries.indexWhere(
    (e) => e.containerId == containerId && e.cardId == cardId && e.slot == slot,
  );
  if (index < 0) {
    entries.add(
      Entry(
        cardId: cardId,
        containerId: containerId,
        count: 1,
        group: group,
        slot: slot,
      ),
    );
  } else {
    entries[index] = _withCount(entries[index], entries[index].count + 1);
  }
  return (
    data: data.copyWith(entries: entries),
    containerId: containerId,
    slot: slot,
  );
}

Entry _withCount(Entry e, int count) => Entry(
  cardId: e.cardId,
  containerId: e.containerId,
  slot: e.slot,
  group: e.group,
  count: count,
);

CollectionData removeCopy(CollectionData data, Entry entry) => trimDecks(
  data.copyWith(
    entries: [
      for (final e in data.entries)
        if (!identical(e, entry))
          e
        else if (e.count > 1)
          _withCount(e, e.count - 1),
    ],
  ),
  entry.cardId,
);

/// Moves every copy of a card version to the sale folder.
CollectionData moveToSale(CollectionData data, String cardId, String note) {
  final moving = data.entries.where(
    (e) => e.cardId == cardId && e.containerId != data.saleContainerId,
  );
  final count = moving.fold(0, (sum, e) => sum + e.count);
  final gone = moving.toSet();
  var result = data.copyWith(
    entries: [
      for (final e in data.entries)
        if (!gone.contains(e)) e,
    ],
    saleDecisions: {...data.saleDecisions, cardId: SaleDecision.sell(note)},
  );
  for (var i = 0; i < count; i++) {
    result = _store(
      result,
      cardId,
      data.saleContainerId ?? '',
      _saleGroup,
      sale: true,
    )!.data;
  }
  return result;
}

/// Replaces a card's labels from a comma separated [text].
CollectionData setTags(CollectionData data, String cardId, String text) {
  final seen = <String>{};
  final tags = [
    for (final tag in text.split(',').map((t) => t.trim()))
      if (tag.isNotEmpty && seen.add(tag.toLowerCase())) tag,
  ];
  final all = {...data.tags}..remove(cardId);
  if (tags.isNotEmpty) all[cardId] = tags;
  return data.copyWith(tags: all);
}

CollectionData updatePrices(CollectionData data, List<CardVersion> versions) {
  final cards = {...data.cards};
  for (final version in versions) {
    final old = cards[version.id];
    final price = version.prices.firstOrNull;
    if (old == null || price == null) continue;
    cards[version.id] = StoredCard(
      card: old.card,
      label: old.label,
      imageUrl: old.imageUrl,
      marketUsd: price.market,
      medianUsd: price.median,
      setName: version.setName,
      type: version.type,
      copyLimit: version.copyLimit,
    );
  }
  return data.copyWith(cards: cards);
}

/// Human description of a place, such as "RK, page 2, pocket 5".
String describePlace(CollectionData data, String containerId, int? slot) {
  final StorageContainer? container = data.containers
      .where((c) => c.id == containerId)
      .firstOrNull;
  if (container == null) return 'Unknown place';
  final at = slot == null ? null : container.locate(slot);
  return at == null ? container.name : '${container.name}, $at';
}
