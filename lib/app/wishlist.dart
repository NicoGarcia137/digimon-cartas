import '../data/collection_store.dart';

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
          if (w.cardId != cardId) w else if (n > 0) w.withQuantity(n),
      ],
    );

/// Spreadsheet text for Excel in Spanish locales: semicolons and a byte order
/// mark.
String wishlistCsv(CollectionData data) {
  String cell(String text) {
    // A leading sign would make Excel run the cell as a formula.
    final safe = text.startsWith(RegExp(r'[=+\-@]')) ? "'$text" : text;
    return safe.contains(RegExp('[;"\r\n]'))
        ? '"${safe.replaceAll('"', '""')}"'
        : safe;
  }

  final rows = [
    'Code;Card;Quantity',
    for (final w in data.wishlist)
      '${cell(w.code)};${cell(w.label)};${w.quantity}',
  ];
  return '\uFEFF${rows.join('\r\n')}';
}
