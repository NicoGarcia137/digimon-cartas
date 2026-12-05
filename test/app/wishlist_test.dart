import 'package:digimon_cartas/app/library.dart';
import 'package:digimon_cartas/app/wishlist.dart';
import 'package:digimon_cartas/data/collection_store.dart';
import 'package:flutter_test/flutter_test.dart';

const wish = Wish(cardId: '1', code: 'BT22-043', label: 'Terriermon, "BT"');

void main() {
  test('adding again raises the quantity; zero removes', () {
    var data = addWish(const CollectionData(), wish);
    data = addWish(data, wish);
    expect(data.wishlist.single.quantity, 2);
    data = setWishQuantity(data, '1', 5);
    expect(data.wishlist.single.quantity, 5);
    expect(setWishQuantity(data, '1', 0).wishlist, isEmpty);
  });

  test('takes the product number from a CardTrader card link', () {
    expect(
      blueprintFromLink(
        'https://www.cardtrader.com/es-ES/cards/343117-terriermon-box-topper',
      ),
      343117,
    );
    expect(blueprintFromLink('https://cardtrader.com/cards/99'), 99);
    expect(blueprintFromLink('https://example.com/cards/99'), isNull);
    expect(blueprintFromLink('hello'), isNull);
  });

  test('links a wish and records its price', () {
    var data = addWish(const CollectionData(), wish);
    data = linkWish(data, '1', 'https://cardtrader.com/cards/343117-x');
    expect(data.wishlist.single.blueprintId, 343117);
    expect(() => linkWish(data, '1', 'nope'), throwsA(isA<LibraryError>()));
    data = priceWish(data, '1', 90, 'EUR');
    expect(data.wishlist.single.priceCents, 90);
  });

  test('exports a spreadsheet with quantities, prices and pesos', () {
    var data = addWish(const CollectionData(), wish);
    data = setWishQuantity(data, '1', 3);
    data = priceWish(data, '1', 90, 'EUR');
    data = addWish(
      data,
      const Wish(cardId: '2', code: 'BT1-001', label: '=SUM(A1)'),
    );
    expect(wishlistCsv(data, {'EUR': 1785}).split('\r\n'), [
      '\uFEFFCode;Card;Quantity;Unit price;Currency;Total;Total ARS;Link',
      'BT22-043;"Terriermon, ""BT""";3;0,90;EUR;2,70;4820;',
      "BT1-001;'=SUM(A1);1;;;;;",
    ]);
  });
}
