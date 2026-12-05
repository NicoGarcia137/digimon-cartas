import 'dart:async';
import 'dart:io';

import 'package:digimon_cartas/app/recommend.dart';
import 'package:digimon_cartas/data/card_catalog.dart';
import 'package:digimon_cartas/data/collection_store.dart';
import 'package:digimon_cartas/domain/container.dart';
import 'package:digimon_cartas/domain/routing.dart';
import 'package:digimon_cartas/ui/app.dart';
import 'package:digimon_cartas/ui/cover_dialog.dart';
import 'package:digimon_cartas/ui/wishlist_page.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoSearchTextField;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Keeps data in memory, since widget tests cannot wait on real files.
/// Holds every save until [release] is completed.
class SlowStore extends MemoryStore {
  SlowStore(super.data);

  final release = Completer<void>();

  @override
  Future<void> save(CollectionData next) async {
    await release.future;
    await super.save(next);
  }
}

class MemoryStore extends CollectionStore {
  MemoryStore(this.data) : super(File('unused'));

  CollectionData data;

  @override
  Future<CollectionData> load() async => data;

  @override
  Future<void> save(CollectionData next) async => data = next;
}

final noCovers = CoverSource(
  sets: (_) async => const [CardSet(id: 1, name: 'Romance Dawn')],
  covers: (_, _) async => const [
    Cover(name: 'Booster Box', imageUrl: 'https://img/box.jpg'),
  ],
);

void main() {
  testWidgets('adding a card shows where to put it and lists it', (
    tester,
  ) async {
    final store = MemoryStore(
      const CollectionData(
        containers: [
          StorageContainer.folder(
            id: 'rk',
            name: 'Royal Knights',
            capacity: 480,
            pocketsPerPage: 12,
          ),
        ],
        fallbackContainerId: 'rk',
      ),
    );
    await tester.pumpWidget(
      DigimonApp(
        store: store,
        findVersions: (_) async => const [
          CardVersion(
            id: '1',
            card: CardInfo(code: 'EX13-060', name: 'Alphamon'),
            label: 'Alphamon',
            prices: [Price(printing: 'Foil', market: 5, median: 6)],
          ),
        ],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => 'Taiki Kudo BT10-087 R',
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'EX13-060');
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ARS 5000'), findsOneWidget);

    await tester.tap(find.text('Alphamon'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();
    expect(
      find.text('Put it in: Royal Knights, page 1, pocket 1'),
      findsOneWidget,
    );
    expect(store.data.entries.single.count, 1);

    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    expect(find.text('1 x Alphamon'), findsOneWidget);

    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit tags'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'trade, deck');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.data.tags['1'], ['trade', 'deck']);
    expect(find.textContaining('Tags: trade, deck'), findsOneWidget);
  });

  testWidgets('finds by name and puts the card in a new destination', (
    tester,
  ) async {
    final store = MemoryStore(const CollectionData());
    await tester.pumpWidget(
      DigimonApp(
        store: store,
        findVersions: (code) async => [
          CardVersion(
            id: '1',
            card: CardInfo(code: code, name: 'Taiki Kudo'),
            label: 'Taiki Kudo foil',
          ),
        ],
        searchCards: (by, query) async => [
          if (by == SearchBy.name && query == 'taiki')
            const CardMatch(
              code: 'BT10-087',
              name: 'Taiki Kudo',
              type: 'Tamer',
            ),
        ],
        coverSource: noCovers,
        scanText: (_) async => 'Taiki Kudo BT10-087 R',
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'taiki');
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BT10-087 - Tamer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taiki Kudo foil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New folder or box'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'My deck box');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Put it in: My deck box'), findsOneWidget);
    expect(
      store.data.entries.single.containerId,
      store.data.containers.single.id,
    );
  });

  testWidgets('scanning a card shows the versions of its code', (tester) async {
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(const CollectionData()),
        findVersions: (code) async => [
          CardVersion(
            id: '1',
            card: CardInfo(code: code, name: 'Taiki Kudo'),
            label: 'Found $code',
          ),
        ],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => 'Taiki Kudo BT10-087 R',
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan card'));
    await tester.pumpAndSettle();
    expect(find.text('Found BT10-087'), findsOneWidget);
  });

  testWidgets('the collection can be searched by container', (tester) async {
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(
          const CollectionData(
            containers: [
              StorageContainer.box(id: 'x', name: 'Xros Heart'),
              StorageContainer.box(id: 'r', name: 'Royal Knights'),
            ],
            entries: [
              Entry(cardId: '1', containerId: 'x', count: 3, group: ''),
            ],
            cards: {
              '1': StoredCard(
                card: CardInfo(code: 'BT10-087', name: 'Taiki Kudo'),
                label: 'Taiki Kudo',
              ),
            },
          ),
        ),
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Containers'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(CupertinoSearchTextField), 'xros');
    await tester.pumpAndSettle();
    expect(find.text('Royal Knights'), findsNothing);
    expect(find.text('3 cards'), findsOneWidget);
    await tester.tap(find.text('Xros Heart'));
    await tester.pumpAndSettle();
    expect(find.text('3 x Taiki Kudo'), findsOneWidget);
  });

  testWidgets('browses an expansion and searches by fields', (tester) async {
    Map<String, String>? asked;
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(const CollectionData()),
        findVersions: (code) async => [
          CardVersion(
            id: '1',
            card: CardInfo(code: code, name: 'Shoutmon'),
            label: 'Version of $code',
          ),
        ],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
        setCards: (_) async => const [
          CardMatch(code: 'BT10-008', name: 'Shoutmon', type: 'Digimon'),
        ],
        filterCards: (fields) async {
          asked = Map.of(fields);
          return const [
            CardMatch(code: 'BT21-021', name: 'OmniShoutmon', type: 'Digimon'),
          ];
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Romance Dawn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BT10-008'));
    await tester.pumpAndSettle();
    expect(find.text('Version of BT10-008'), findsOneWidget);

    await tester.tap(find.byTooltip('Card details'));
    await tester.pumpAndSettle();
    expect(find.text('In your collection'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Advanced search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'shout');
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -600));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Show cards'));
    await tester.pumpAndSettle();
    expect(asked, {'n': 'shout'});
    expect(find.text('OmniShoutmon'), findsOneWidget);
    expect(find.byTooltip('Card details BT21-021'), findsOneWidget);
  });

  testWidgets('tapping an owned card opens its sheet', (tester) async {
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(
          const CollectionData(
            containers: [StorageContainer.box(id: 'x', name: 'Xros Heart')],
            entries: [
              Entry(cardId: '1', containerId: 'x', count: 2, group: ''),
            ],
            cards: {
              '1': StoredCard(
                card: CardInfo(code: 'BT10-087', name: 'Taiki Kudo'),
                label: 'Taiki Kudo',
              ),
            },
          ),
        ),
        findVersions: (code) async => [
          CardVersion(
            id: '1',
            card: CardInfo(code: code, name: 'Taiki Kudo'),
            label: 'Taiki Kudo',
          ),
        ],
        cardDetails: (code) async => CardDetails(
          code: code,
          name: 'Taiki Kudo',
          stats: const {'Play cost': '3'},
        ),
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Collection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 x Taiki Kudo'));
    await tester.pumpAndSettle();
    expect(find.text('Play cost'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Xros Heart'), findsWidgets);
  });

  testWidgets('builds a deck from owned cards and picks its cover', (
    tester,
  ) async {
    final store = MemoryStore(
      const CollectionData(
        containers: [StorageContainer.box(id: 'x', name: 'Xros Heart')],
        entries: [Entry(cardId: '1', containerId: 'x', count: 2, group: '')],
        cards: {
          '1': StoredCard(
            card: CardInfo(code: 'BT10-087', name: 'Taiki Kudo'),
            label: 'Taiki Kudo',
          ),
        },
      ),
    );
    await tester.pumpWidget(
      DigimonApp(
        store: store,
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New deck'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, 'Xros deck');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xros deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add card'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taiki Kudo'));
    await tester.pumpAndSettle();
    expect(find.text('1 x Taiki Kudo'), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use as cover'));
    await tester.pumpAndSettle();
    expect(store.data.decks.single.cards, {'1': 1});
    expect(store.data.decks.single.coverCardId, '1');

    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to side deck'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taiki Kudo').last);
    await tester.pumpAndSettle();
    expect(store.data.decks.single.side, {'1': 1});
  });

  testWidgets('suggests decks and lists what is missing', (tester) async {
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(const CollectionData()),
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
        metaLists: () async => const [
          MetaList(
            archetype: 'Eosmon',
            event: 'Locals',
            cards: {'BT6-085': 50},
            names: {'BT6-085': 'Eosmon card'},
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Decks'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suggest a deck'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You have 0 of 50'), findsOneWidget);
    await tester.tap(find.text('Eosmon'));
    await tester.pumpAndSettle();
    expect(find.text('50 x Eosmon card'), findsOneWidget);
  });

  testWidgets('the wishlist counts and exports', (tester) async {
    String? shared;
    await tester.pumpWidget(
      DigimonApp(
        store: MemoryStore(
          const CollectionData(
            wishlist: [
              Wish(cardId: '1', code: 'BT22-043', label: 'Terriermon'),
            ],
          ),
        ),
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
        shop: Shop(share: (csv) async => shared = csv),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wishlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('One more BT22-043'));
    await tester.pumpAndSettle();
    expect(find.text('2 x Terriermon'), findsOneWidget);

    await tester.tap(find.text('Export to Excel'));
    await tester.pumpAndSettle();
    expect(shared, contains('BT22-043;Terriermon;2'));
  });

  testWidgets('quick taps on the wishlist quantity are all counted', (
    tester,
  ) async {
    final store = SlowStore(
      const CollectionData(
        wishlist: [Wish(cardId: '1', code: 'BT22-043', label: 'Terriermon')],
      ),
    );
    await tester.pumpWidget(
      DigimonApp(
        store: store,
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => null,
        arsPerUsd: () async => 1000,
        shop: Shop(share: (_) async {}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wishlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('One more BT22-043'));
    await tester.pump();
    await tester.tap(find.byTooltip('One more BT22-043'));
    await tester.pump();
    store.release.complete();
    await tester.pumpAndSettle();
    expect(store.data.wishlist.single.quantity, 3);
    expect(find.text('3 x Terriermon'), findsOneWidget);
  });

  testWidgets('a card sheet adds to the wishlist, hidden without a shop', (
    tester,
  ) async {
    Future<MemoryStore> open(Shop? shop) async {
      final store = MemoryStore(const CollectionData());
      await tester.pumpWidget(
        DigimonApp(
          key: UniqueKey(),
          store: store,
          findVersions: (code) async => [
            CardVersion(
              id: '1',
              card: CardInfo(code: code, name: 'Terriermon'),
              label: 'Terriermon',
            ),
          ],
          searchCards: (_, _) async => const [],
          coverSource: noCovers,
          scanText: (_) async => null,
          arsPerUsd: () async => 1000,
          shop: shop,
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'BT22-043');
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Card details'));
      await tester.pumpAndSettle();
      return store;
    }

    final store = await open(Shop(share: (_) async {}));
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to wishlist'));
    await tester.pumpAndSettle();
    expect(store.data.wishlist.single.code, 'BT22-043');

    await open(null);
    expect(find.text('Add to wishlist'), findsNothing);
    expect(find.text('Wishlist'), findsNothing);
  });

  testWidgets('a new box can be created in Setup', (tester) async {
    final store = MemoryStore(const CollectionData());
    await tester.pumpWidget(
      DigimonApp(
        store: store,
        findVersions: (_) async => const [],
        searchCards: (_, _) async => const [],
        coverSource: noCovers,
        scanText: (_) async => 'Taiki Kudo BT10-087 R',
        arsPerUsd: () async => 1000,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add folder or box'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Xros Heart');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(store.data.containers.single.name, 'Xros Heart');

    await tester.tap(find.byTooltip('Box picture'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('One Piece'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Romance Dawn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Booster Box'));
    await tester.pumpAndSettle();
    expect(store.data.containers.single.coverUrl, 'https://img/box.jpg');
  });
}
