import 'dart:convert';

import 'package:digimon_cartas/data/cardtrader.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object> product(
  int cents, {
  String condition = 'Near Mint',
  bool graded = false,
  bool zero = true,
  int bundle = 1,
}) => {
  'price': {'cents': cents, 'currency': 'EUR'},
  'properties_hash': {'condition': condition},
  'graded': graded,
  'bundle_size': bundle,
  'user': {'can_sell_via_hub': zero},
};

void main() {
  test('takes the cheapest ungraded Near Mint single of Zero', () async {
    Uri? asked;
    Map<String, String>? sent;
    final price = await lowestNearMint(
      343117,
      'abc',
      get: (uri, headers) async {
        asked = uri;
        sent = headers;
        return jsonEncode({
          '343117': [
            product(10, condition: 'Slightly Played'),
            product(20, graded: true),
            product(30, zero: false),
            product(40, bundle: 4),
            product(120),
            product(90),
          ],
        });
      },
    );
    expect((price!.cents, price.currency), (90, 'EUR'));
    expect(asked!.path, '/api/v2/marketplace/products');
    expect(asked!.queryParameters, {
      'blueprint_id': '343117',
      'language': 'en',
    });
    expect(sent, {'Authorization': 'Bearer abc'});
  });

  test('is null when nothing qualifies', () async {
    final price = await lowestNearMint(
      1,
      'abc',
      get: (_, _) async => jsonEncode({'1': <Object>[]}),
    );
    expect(price, isNull);
  });
}
