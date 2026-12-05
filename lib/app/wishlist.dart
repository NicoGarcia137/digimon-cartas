import '../data/collection_store.dart';
import 'library.dart';

CollectionData addWish(CollectionData data, Wish wish) {
  final held = data.wishlist.where((w) => w.cardId == wish.cardId).firstOrNull;
  if (held != null) {
    return setWishQuantity(data, wish.cardId, held.quantity + 1);
  }
  return data.copyWith(wishlist: [...data.wishlist, wish]);
}

CollectionData setWishQuantity(CollectionData data, String cardId, int n) =>
    data.copyWith(
      wishlist: [
        for (final w in data.wishlist)
          if (w.cardId != cardId) w else if (n > 0) w.copyWith(quantity: n),
      ],
    );

/// The product number in a CardTrader card address, or null.
int? blueprintFromLink(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null) return null;
  final host = uri.host.replaceFirst('www.', '');
  final at = uri.pathSegments.indexOf('cards');
  if (host != 'cardtrader.com' || at < 0) return null;
  if (at + 1 >= uri.pathSegments.length) return null;
  return int.tryParse(uri.pathSegments[at + 1].split('-').first);
}

CollectionData linkWish(CollectionData data, String cardId, String link) {
  final id = blueprintFromLink(link);
  if (id == null) {
    throw const LibraryError('Paste a CardTrader card link.');
  }
  return _change(
    data,
    cardId,
    (w) => w.copyWith(blueprintId: id, link: link.trim()),
  );
}

CollectionData priceWish(
  CollectionData data,
  String cardId,
  int? cents,
  String? currency,
) => _change(data, cardId, (w) => w.copyWith(price: () => (cents, currency)));

CollectionData _change(
  CollectionData data,
  String cardId,
  Wish Function(Wish) change,
) => data.copyWith(
  wishlist: [
    for (final w in data.wishlist)
      if (w.cardId == cardId) change(w) else w,
  ],
);

/// Spreadsheet text for Excel in Spanish locales: semicolons, decimal commas
/// and a byte order mark. [arsPer] gives pesos per unit of each currency.
String wishlistCsv(CollectionData data, Map<String, double> arsPer) {
  String cell(String text) {
    // A leading sign would make Excel run the cell as a formula.
    final safe = text.startsWith(RegExp(r'[=+\-@]')) ? "'$text" : text;
    return safe.contains(RegExp('[;"\r\n]'))
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }

  String money(int cents) =>
      (cents / 100).toStringAsFixed(2).replaceAll('.', ',');

  final rows = [
    'Code;Card;Quantity;Unit price;Currency;Total;Total ARS;Link',
    for (final w in data.wishlist)
      [
        cell(w.code),
        cell(w.label),
        '${w.quantity}',
        if (w.priceCents case final cents?) ...[
          money(cents),
          w.currency ?? '',
          money(cents * w.quantity),
          if (arsPer[w.currency] case final rate?)
            (cents * w.quantity * rate / 100).toStringAsFixed(0)
          else
            '',
        ] else ...[
          '',
          '',
          '',
          '',
        ],
        cell(w.link),
      ].join(';'),
  ];
  return '\uFEFF${rows.join('\r\n')}';
}
