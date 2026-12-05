import 'dart:convert';
import 'dart:io';

import '../domain/container.dart';
import '../domain/routing.dart';
import '../domain/sale.dart';

/// Copies of one card version held in one container.
class Entry {
  const Entry({
    required this.cardId,
    required this.containerId,
    required this.count,
    required this.group,
    this.slot,
  });

  final String cardId;
  final String containerId;
  final int count;
  final String group;

  /// Folder slot; null in boxes.
  final int? slot;
}

/// Card details kept with the collection, so it can be read offline.
class StoredCard {
  const StoredCard({
    required this.card,
    required this.label,
    this.imageUrl,
    this.marketUsd,
    this.medianUsd,
    this.setName = '',
    this.type = '',
    this.copyLimit = 4,
  });

  final CardInfo card;
  final String label;
  final String? imageUrl;
  final double? marketUsd;
  final double? medianUsd;

  /// Expansion this version was printed in.
  final String setName;

  /// Printed card type, such as Digimon or Digi-Egg.
  final String type;

  /// Copies of this card number a deck may hold.
  final int copyLimit;
}

/// A deck built from owned copies.
class Deck {
  const Deck({
    required this.id,
    required this.name,
    this.cards = const {},
    this.coverCardId,
    this.side = const {},
  });

  final String id;
  final String name;

  /// Copies per card version id, Digi-Eggs included.
  final Map<String, int> cards;

  /// Extra copies kept apart from the deck.
  final Map<String, int> side;

  /// The card version shown as the deck's face.
  final String? coverCardId;
}

/// A card the user wants to buy.
class Wish {
  const Wish({
    required this.cardId,
    required this.code,
    required this.label,
    this.imageUrl,
    this.quantity = 1,
    this.blueprintId,
    this.link = '',
    this.priceCents,
    this.currency,
  });

  final String cardId;
  final String code;
  final String label;
  final String? imageUrl;
  final int quantity;

  /// CardTrader product number and the link it came from.
  final int? blueprintId;
  final String link;

  /// Last CardTrader Near Mint unit price.
  final int? priceCents;
  final String? currency;

  Wish copyWith({
    int? quantity,
    int? blueprintId,
    String? link,
    (int?, String?) Function()? price,
  }) {
    final (cents, money) = price == null ? (priceCents, currency) : price();
    return Wish(
      cardId: cardId,
      code: code,
      label: label,
      imageUrl: imageUrl,
      quantity: quantity ?? this.quantity,
      blueprintId: blueprintId ?? this.blueprintId,
      link: link ?? this.link,
      priceCents: cents,
      currency: money,
    );
  }
}

/// Everything the user owns and has configured.
class CollectionData {
  const CollectionData({
    this.containers = const [],
    this.rules = const [],
    this.overrides = const {},
    this.saleDecisions = const {},
    this.entries = const [],
    this.cards = const {},
    this.tags = const {},
    this.decks = const [],
    this.wishlist = const [],
    this.fallbackContainerId,
    this.saleContainerId,
    this.saleThresholdUsd,
  });

  final List<StorageContainer> containers;
  final List<RoutingRule> rules;

  /// Manual destinations, keyed by card code.
  final Map<String, String> overrides;

  /// Keyed by card version id.
  final Map<String, SaleDecision> saleDecisions;

  final List<Entry> entries;

  /// Keyed by card version id.
  final Map<String, StoredCard> cards;

  final List<Deck> decks;
  final List<Wish> wishlist;

  /// The user's own labels, keyed by card version id.
  final Map<String, List<String>> tags;

  /// Where cards without a matching rule go.
  final String? fallbackContainerId;
  final String? saleContainerId;
  final double? saleThresholdUsd;

  CollectionData copyWith({
    List<StorageContainer>? containers,
    List<RoutingRule>? rules,
    Map<String, String>? overrides,
    Map<String, SaleDecision>? saleDecisions,
    List<Entry>? entries,
    Map<String, StoredCard>? cards,
    Map<String, List<String>>? tags,
    List<Deck>? decks,
    List<Wish>? wishlist,
    String? fallbackContainerId,
    String? saleContainerId,
    double? Function()? saleThresholdUsd,
  }) => CollectionData(
    containers: containers ?? this.containers,
    rules: rules ?? this.rules,
    overrides: overrides ?? this.overrides,
    saleDecisions: saleDecisions ?? this.saleDecisions,
    entries: entries ?? this.entries,
    cards: cards ?? this.cards,
    tags: tags ?? this.tags,
    decks: decks ?? this.decks,
    wishlist: wishlist ?? this.wishlist,
    fallbackContainerId: fallbackContainerId ?? this.fallbackContainerId,
    saleContainerId: saleContainerId ?? this.saleContainerId,
    saleThresholdUsd: saleThresholdUsd == null
        ? this.saleThresholdUsd
        : saleThresholdUsd(),
  );
}

/// Keeps the collection in one JSON file on the phone.
class CollectionStore {
  CollectionStore(this.file);

  final File file;

  /// Throws [FormatException] on damaged content, so it is never overwritten
  /// with an empty collection by mistake.
  Future<CollectionData> load() async {
    if (!await file.exists()) return const CollectionData();
    final text = await file.readAsString();
    try {
      return _decode(jsonDecode(text) as Map<String, dynamic>);
    } on TypeError catch (error) {
      throw FormatException('Unexpected collection data: $error');
    } on ArgumentError catch (error) {
      throw FormatException('Unexpected collection data: $error');
    }
  }

  /// Writes a temporary file first, so an interrupted save keeps the old one.
  Future<void> save(CollectionData data) async {
    final temporary = File('${file.path}.tmp');
    await temporary.writeAsString(jsonEncode(_encode(data)), flush: true);
    await temporary.rename(file.path);
  }

  Map<String, dynamic> _encode(CollectionData data) => {
    'version': 1,
    'containers': [
      for (final c in data.containers)
        {
          'id': c.id,
          'name': c.name,
          'capacity': c.capacity,
          'pocketsPerPage': c.pocketsPerPage,
          'coverUrl': c.coverUrl,
        },
    ],
    'rules': [
      for (final r in data.rules)
        {'field': r.field.name, 'value': r.value, 'containerId': r.containerId},
    ],
    'overrides': data.overrides,
    'tags': data.tags,
    'wishlist': [
      for (final w in data.wishlist)
        {
          'cardId': w.cardId,
          'code': w.code,
          'label': w.label,
          'imageUrl': w.imageUrl,
          'quantity': w.quantity,
          'blueprintId': w.blueprintId,
          'link': w.link,
          'priceCents': w.priceCents,
          'currency': w.currency,
        },
    ],
    'decks': [
      for (final d in data.decks)
        {
          'id': d.id,
          'name': d.name,
          'cards': d.cards,
          'coverCardId': d.coverCardId,
          'side': d.side,
        },
    ],
    'fallbackContainerId': data.fallbackContainerId,
    'saleContainerId': data.saleContainerId,
    'saleThresholdUsd': data.saleThresholdUsd,
    'cards': {
      for (final MapEntry(:key, :value) in data.cards.entries)
        key: {
          'code': value.card.code,
          'name': value.card.name,
          'traits': value.card.traits,
          'label': value.label,
          'imageUrl': value.imageUrl,
          'marketUsd': value.marketUsd,
          'medianUsd': value.medianUsd,
          'setName': value.setName,
          'type': value.type,
          'copyLimit': value.copyLimit,
        },
    },
    'saleDecisions': {
      for (final MapEntry(:key, :value) in data.saleDecisions.entries)
        key: {'sell': value.sell, 'note': value.note},
    },
    'entries': [
      for (final e in data.entries)
        {
          'cardId': e.cardId,
          'containerId': e.containerId,
          'slot': e.slot,
          'count': e.count,
          'group': e.group,
        },
    ],
  };

  CollectionData _decode(Map<String, dynamic> json) => CollectionData(
    containers: [
      for (final c in json['containers'] as List)
        c['pocketsPerPage'] == null
            ? StorageContainer.box(
                id: c['id'] as String,
                name: c['name'] as String,
                capacity: c['capacity'] as int,
                coverUrl: c['coverUrl'] as String?,
              )
            : StorageContainer.folder(
                id: c['id'] as String,
                name: c['name'] as String,
                capacity: c['capacity'] as int,
                pocketsPerPage: c['pocketsPerPage'] as int,
                coverUrl: c['coverUrl'] as String?,
              ),
    ],
    rules: [
      for (final r in json['rules'] as List)
        RoutingRule(
          field: RuleField.values.byName(r['field'] as String),
          value: r['value'] as String,
          containerId: r['containerId'] as String,
        ),
    ],
    overrides: Map<String, String>.from(json['overrides'] as Map),
    wishlist: [
      for (final w in json['wishlist'] as List? ?? const [])
        Wish(
          cardId: w['cardId'] as String,
          code: w['code'] as String,
          label: w['label'] as String,
          imageUrl: w['imageUrl'] as String?,
          quantity: w['quantity'] as int,
          blueprintId: w['blueprintId'] as int?,
          link: w['link'] as String? ?? '',
          priceCents: w['priceCents'] as int?,
          currency: w['currency'] as String?,
        ),
    ],
    decks: [
      for (final d in json['decks'] as List? ?? const [])
        Deck(
          id: d['id'] as String,
          name: d['name'] as String,
          cards: Map<String, int>.from(d['cards'] as Map),
          coverCardId: d['coverCardId'] as String?,
          side: Map<String, int>.from(d['side'] as Map? ?? const {}),
        ),
    ],
    tags: {
      for (final MapEntry(:key, :value)
          in (json['tags'] as Map<String, dynamic>? ?? const {}).entries)
        key: List<String>.from(value as List),
    },
    fallbackContainerId: json['fallbackContainerId'] as String?,
    saleContainerId: json['saleContainerId'] as String?,
    saleThresholdUsd: (json['saleThresholdUsd'] as num?)?.toDouble(),
    cards: {
      for (final MapEntry(:key, :value)
          in (json['cards'] as Map<String, dynamic>? ?? const {}).entries)
        key: StoredCard(
          card: CardInfo(
            code: value['code'] as String,
            name: value['name'] as String,
            traits: List<String>.from(value['traits'] as List),
          ),
          label: value['label'] as String,
          imageUrl: value['imageUrl'] as String?,
          marketUsd: (value['marketUsd'] as num?)?.toDouble(),
          medianUsd: (value['medianUsd'] as num?)?.toDouble(),
          setName: value['setName'] as String? ?? '',
          type: value['type'] as String? ?? '',
          copyLimit: value['copyLimit'] as int? ?? 4,
        ),
    },
    saleDecisions: {
      for (final MapEntry(:key, :value)
          in (json['saleDecisions'] as Map<String, dynamic>).entries)
        key: value['sell'] as bool
            ? SaleDecision.sell(value['note'] as String)
            : SaleDecision.keep(value['note'] as String),
    },
    entries: [
      for (final e in json['entries'] as List)
        Entry(
          cardId: e['cardId'] as String,
          containerId: e['containerId'] as String,
          slot: e['slot'] as int?,
          count: e['count'] as int,
          group: e['group'] as String,
        ),
    ],
  );
}
