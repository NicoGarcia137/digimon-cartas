import 'dart:convert';
import 'dart:io';

/// A price as CardTrader returns it, in the account's currency.
class ShopPrice {
  const ShopPrice(this.cents, this.currency);

  final int cents;
  final String currency;
}

typedef Get = Future<String> Function(Uri uri, Map<String, String> headers);

Future<String> httpGet(Uri uri, Map<String, String> headers) async {
  final client = HttpClient()..userAgent = 'digimon-cartas/1.0';
  try {
    final request = await client.getUrl(uri);
    // The token must not follow a redirect to another address.
    request.followRedirects = false;
    headers.forEach(request.headers.set);
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException('HTTP ${response.statusCode}', uri: uri);
    }
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close();
  }
}

/// Cheapest English, ungraded, Near Mint single sold through CardTrader Zero.
///
/// Only reads the marketplace. Shipping is not included.
Future<ShopPrice?> lowestNearMint(
  int blueprintId,
  String token, {
  Get get = httpGet,
}) async {
  final body = await get(
    Uri.https('api.cardtrader.com', '/api/v2/marketplace/products', {
      'blueprint_id': '$blueprintId',
      'language': 'en',
    }),
    {'Authorization': 'Bearer $token'},
  );
  final json = jsonDecode(body) as Map<String, dynamic>;
  ShopPrice? best;
  for (final product in json['$blueprintId'] as List? ?? const []) {
    if (product['properties_hash']?['condition'] != 'Near Mint') continue;
    if (product['graded'] == true) continue;
    if ((product['bundle_size'] ?? 1) != 1) continue;
    if (product['user']?['can_sell_via_hub'] != true) continue;
    final cents = product['price']['cents'] as int;
    if (best == null || cents < best.cents) {
      best = ShopPrice(cents, product['price']['currency'] as String);
    }
  }
  return best;
}
