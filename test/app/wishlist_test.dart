import 'package:digimon_cartas/app/wishlist.dart';
import 'package:digimon_cartas/data/collection_store.dart';
import 'package:flutter_test/flutter_test.dart';

const wish = Wish(cardId: '1', code: 'BT22-043', label: 'Terriermon; "BT"');

void main() {
  test('adding again raises the quantity; zero removes', () {
    var data = addWish(const CollectionData(), wish);
    data = addWish(data, wish);
    expect(data.wishlist.single.quantity, 2);
    data = setWishQuantity(data, '1', 5);
    expect(data.wishlist.single.quantity, 5);
    expect(setWishQuantity(data, '1', 0).wishlist, isEmpty);
  });

  test('exports a spreadsheet with codes, names and quantities', () {
    var data = addWish(const CollectionData(), wish);
    data = setWishQuantity(data, '1', 3);
    data = addWish(
      data,
      const Wish(cardId: '2', code: 'BT1-001', label: '=SUM(A1)'),
    );
    expect(wishlistCsv(data).split('\r\n'), [
      '\uFEFFCode;Card;Quantity',
      'BT22-043;"Terriermon; ""BT""";3',
      "BT1-001;'=SUM(A1);1",
    ]);
  });
}
