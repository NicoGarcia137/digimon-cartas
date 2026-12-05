import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'data/card_catalog.dart';
import 'data/card_scanner.dart';
import 'data/cardtrader.dart';
import 'data/collection_store.dart';
import 'data/meta_source.dart';
import 'ui/app.dart';
import 'ui/cover_dialog.dart';
import 'ui/wishlist_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await getApplicationDocumentsDirectory();
  final cache = Directory('${(await getTemporaryDirectory()).path}/catalog');
  await cache.create(recursive: true);
  final catalog = CardCatalog(cache: cache);
  // Kept apart from the collection so it never travels with an export.
  final tokenFile = File('${documents.path}/cardtrader_token');
  final shop = Shop(
    price: lowestNearMint,
    readToken: () async =>
        await tokenFile.exists() ? tokenFile.readAsString() : '',
    saveToken: (token) async => tokenFile.writeAsString(token),
    arsRates: catalog.arsRates,
    share: (csv) async {
      final file = File('${cache.path}/wishlist.csv');
      await file.writeAsString(csv);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    },
  );
  runApp(
    DigimonApp(
      store: CollectionStore(File('${documents.path}/collection.json')),
      findVersions: catalog.versions,
      searchCards: catalog.search,
      shop: shop,
      metaLists: MetaSource(cache: cache).recentLists,
      cardDetails: catalog.details,
      setCards: catalog.setCards,
      filterCards: catalog.filter,
      scanText: scanCardText,
      coverSource: CoverSource(sets: catalog.sets, covers: catalog.covers),
      arsPerUsd: catalog.arsPerUsd,
    ),
  );
}
