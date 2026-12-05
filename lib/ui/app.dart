import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoIcons, CupertinoTabBar;
import 'package:material_ui/material_ui.dart';

import '../app/recommend.dart';
import '../app/wishlist.dart';
import '../data/card_catalog.dart';
import '../data/collection_store.dart';
import 'add_page.dart';
import 'card_page.dart';
import 'collection_page.dart';
import 'cover_dialog.dart';
import 'decks_page.dart';
import 'recommend_page.dart';
import 'setup_page.dart';
import 'theme.dart';
import 'wishlist_page.dart';

typedef FindVersions = Future<List<CardVersion>> Function(String code);

typedef SearchCards = Future<List<CardMatch>> Function(
  SearchBy by,
  String query,
);

/// Reads the text of a photographed card; null when cancelled.
typedef ScanText = Future<String?> Function(BuildContext context);

/// Base designs of one expansion.
typedef SetCards = Future<List<CardMatch>> Function(int setId);

/// Cards matching several fields.
typedef FilterCards = Future<List<CardMatch>> Function(
  Map<String, String> fields,
);

Future<List<MetaList>> _noLists() async => const [];
Future<CardDetails?> _noDetails(String code) async => null;
Future<List<CardMatch>> _noSetCards(int setId) async => const [];
Future<List<CardMatch>> _noMatches(Map<String, String> fields) async =>
    const [];

/// Saves a change and then shows it; a failed save leaves the screen as it was.
typedef Apply = Future<void> Function(CollectionData data);

class DigimonApp extends StatefulWidget {
  const DigimonApp({
    super.key,
    required this.store,
    required this.findVersions,
    required this.searchCards,
    required this.scanText,
    required this.coverSource,
    required this.arsPerUsd,
    this.setCards = _noSetCards,
    this.cardDetails = _noDetails,
    this.metaLists = _noLists,
    this.shop,
    this.filterCards = _noMatches,
  });

  final CollectionStore store;
  final FindVersions findVersions;
  final SearchCards searchCards;
  final ScanText scanText;
  final CoverSource coverSource;
  final SetCards setCards;
  final MetaLists metaLists;

  /// Null hides the wishlist.
  final Shop? shop;
  final Future<CardDetails?> Function(String code) cardDetails;
  final FilterCards filterCards;
  final Future<double> Function() arsPerUsd;

  @override
  State<DigimonApp> createState() => _DigimonAppState();
}

class _DigimonAppState extends State<DigimonApp> {
  CollectionData? _data;
  String? _loadError;
  double? _rate;
  var _tab = 0;

  /// Tells pages pushed over the tabs that the data changed.
  final _changes = ValueNotifier(0);

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.store.load();
      setState(() => _data = data);
    } on Exception catch (error) {
      setState(() => _loadError = '$error');
      return;
    }
    try {
      final rate = await widget.arsPerUsd();
      if (mounted) setState(() => _rate = rate);
    } on Exception {
      // Prices stay in USD without a rate.
    }
  }

  Future<void> _apply(CollectionData data) async {
    await widget.store.save(data);
    setState(() => _data = data);
    _changes.value++;
  }

  Future<void> _pending = Future.value();

  /// Applies changes one after another, each on the result of the last, so
  /// quick taps are not lost while a save is running.
  Future<void> _change(CollectionData Function(CollectionData) change) {
    final next = _pending.then((_) => _apply(change(_data!)));
    // A failed save is reported to its caller and does not block the rest.
    _pending = next.catchError((Object _) {});
    return next;
  }

  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'Digimon Cards', theme: appTheme(), home: _home());

  CardLookup get _lookup => CardLookup(
    versions: widget.findVersions,
    details: widget.cardDetails,
    arsPerUsd: _rate,
    wish: widget.shop == null
        ? null
        : (wish) => _change((data) => addWish(data, wish)),
  );

  Widget _home() {
    final data = _data;
    if (data == null) {
      return Scaffold(
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Your collection could not be read. Nothing was changed.'
                    '\n\n$_loadError',
                  ),
                ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          const ['Add card', 'Collection', 'Decks', 'Setup', 'Wishlist'][_tab],
        ),
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          AddPage(
            data: data,
            apply: _apply,
            findVersions: widget.findVersions,
            searchCards: widget.searchCards,
            scanText: widget.scanText,
            sets: widget.coverSource.sets,
            setCards: widget.setCards,
            filterCards: widget.filterCards,
            arsPerUsd: _rate,
            lookup: _lookup,
          ),
          CollectionPage(
            lookup: _lookup,
            data: data,
            apply: _apply,
            findVersions: widget.findVersions,
            arsPerUsd: _rate,
          ),
          DecksPage(
            data: data,
            apply: _apply,
            lookup: _lookup,
            current: () => _data!,
            metaLists: widget.metaLists,
            changes: _changes,
          ),
          SetupPage(
            lookup: _lookup,
            data: data,
            apply: _apply,
            coverSource: widget.coverSource,
          ),
          if (widget.shop case final shop?)
            WishlistPage(data: data, change: _change, shop: shop),
        ],
      ),
      bottomNavigationBar: CupertinoTabBar(
        currentIndex: _tab,
        onTap: (tab) => setState(() => _tab = tab),
        items: [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.plus_circle),
            activeIcon: Icon(CupertinoIcons.plus_circle_fill),
            label: 'Add',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.square_stack),
            activeIcon: Icon(CupertinoIcons.square_stack_fill),
            label: 'Collection',
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.rectangle_stack),
            activeIcon: Icon(CupertinoIcons.rectangle_stack_fill),
            label: 'Decks',
          ),
          const BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.gear),
            activeIcon: Icon(CupertinoIcons.gear_solid),
            label: 'Setup',
          ),
          if (widget.shop != null)
            const BottomNavigationBarItem(
              icon: Icon(CupertinoIcons.heart),
              activeIcon: Icon(CupertinoIcons.heart_fill),
              label: 'Wishlist',
            ),
        ],
      ),
    );
  }
}

String priceText(double? usd, double? arsPerUsd) {
  if (usd == null) return '-';
  final dollars = 'US\$${usd.toStringAsFixed(2)}';
  if (arsPerUsd == null) return dollars;
  return '$dollars / ARS ${(usd * arsPerUsd).toStringAsFixed(0)}';
}
